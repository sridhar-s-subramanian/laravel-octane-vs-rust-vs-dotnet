// One traffic mix, sent identically to every app.
//   40% GET  /api/v1/venues/{id}/slots?date=YYYY-MM-DD   (public, DB read)
//   25% GET  /api/v1/venues/{id}                          (public, Redis cached)
//   20% GET  /api/v1/me/bookings                          (token auth, paginated, eager loaded)
//   15% POST /api/v1/bookings                             (token auth, validation, transaction + row lock)
//
// MODE=throughput: closed loop, VUS virtual users with no think time (finds max requests per second).
// MODE=latency:    open loop, a fixed RATE requests per second (compares latency and CPU at equal load).
import http from 'k6/http';
import { check } from 'k6';

const BASE = __ENV.BASE_URL || 'http://app:8000';
const MODE = __ENV.MODE || 'throughput';
const WARMUP = __ENV.WARMUP || '20s';
const DURATION = __ENV.DURATION || '60s';
const VUS = parseInt(__ENV.VUS || '64', 10);
const RATE = parseInt(__ENV.RATE || '50', 10);

const measure = MODE === 'latency'
  ? { executor: 'constant-arrival-rate', rate: RATE, timeUnit: '1s', duration: DURATION, preAllocatedVUs: 200, maxVUs: 1000, startTime: WARMUP }
  : { executor: 'constant-vus', vus: VUS, duration: DURATION, startTime: WARMUP };
const warmup = MODE === 'latency'
  ? { executor: 'constant-arrival-rate', rate: RATE, timeUnit: '1s', duration: WARMUP, preAllocatedVUs: 200, maxVUs: 1000 }
  : { executor: 'constant-vus', vus: VUS, duration: WARMUP };

const names = ['slots', 'venue', 'my_bookings', 'create_booking'];
const thresholds = {
  'http_reqs{scenario:measure}': ['count>=0'],
  'http_req_failed{scenario:measure}': ['rate>=0'],
  'http_req_duration{scenario:measure}': ['p(99)>=0'],
  'checks{scenario:measure}': ['rate>=0'],
  'http_reqs{scenario:warmup}': ['count>=0'],
};
for (const n of names) thresholds[`http_req_duration{scenario:measure,name:${n}}`] = ['p(99)>=0'];

export const options = {
  discardResponseBodies: true,
  scenarios: { warmup, measure },
  thresholds,
  summaryTrendStats: ['avg', 'min', 'med', 'p(90)', 'p(95)', 'p(99)', 'max'],
};

// A full slot (409) is a correct answer, not a failure.
http.setResponseCallback(http.expectedStatuses(200, 201, 409));

const rnd = (lo, hi) => lo + Math.floor(Math.random() * (hi - lo + 1));
const json = { 'Accept': 'application/json' };

export default function () {
  const roll = Math.random();
  const user = rnd(1, 1000);
  const auth = { ...json, 'Authorization': `Bearer token-${user}` };
  let res;
  if (roll < 0.40) {
    const day = String(rnd(1, 30)).padStart(2, '0');
    res = http.get(`${BASE}/api/v1/venues/${rnd(1, 50)}/slots?date=2027-01-${day}`, { headers: json, tags: { name: 'slots' } });
    check(res, { 'slots 200': (r) => r.status === 200 });
  } else if (roll < 0.65) {
    res = http.get(`${BASE}/api/v1/venues/${rnd(1, 50)}`, { headers: json, tags: { name: 'venue' } });
    check(res, { 'venue 200': (r) => r.status === 200 });
  } else if (roll < 0.85) {
    res = http.get(`${BASE}/api/v1/me/bookings`, { headers: auth, tags: { name: 'my_bookings' } });
    check(res, { 'my bookings 200': (r) => r.status === 200 });
  } else {
    const body = JSON.stringify({ slot_id: rnd(1, 12000), guests: rnd(1, 4) });
    res = http.post(`${BASE}/api/v1/bookings`, body, { headers: { ...auth, 'Content-Type': 'application/json' }, tags: { name: 'create_booking' } });
    check(res, { 'booking 201 or 409': (r) => r.status === 201 || r.status === 409 });
  }
}

export function handleSummary(data) {
  const out = __ENV.OUT || '/results/summary.json';
  return { [out]: JSON.stringify(data, null, 2) };
}
