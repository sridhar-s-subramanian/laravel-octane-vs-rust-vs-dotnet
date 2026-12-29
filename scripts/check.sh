#!/usr/bin/env bash
# Checks that all three apps give the same answers before anything is timed.
set -uo pipefail
cd "$(dirname "$0")/.."
B=http://127.0.0.1:18000; fails=0
code() { curl -s -o /dev/null -w '%{http_code}' -H 'Host: app:8000' -H 'Accept: application/json' "$@"; }
expect() { local want=$1 got; shift; got=$(code "$@"); if [ "$got" = "$want" ]; then echo "  ok   $want  ${*: -1}"; else echo "  FAIL want $want got $got  ${*: -1}"; fails=$((fails+1)); fi; }
docker compose up -d postgres redis >/dev/null 2>&1
for app in ${*:-octane rust dotnet}; do
  echo "== $app"
  scripts/reset-db.sh
  docker compose exec -T postgres psql -U postgres -d bench -qc "update slots set booked = capacity where id = 500" >/dev/null
  docker compose up -d "$app" >/dev/null 2>&1
  until curl -fs -o /dev/null $B/up; do sleep 0.2; done
  A=(-H 'Authorization: Bearer token-1'); P=(-X POST -H 'Content-Type: application/json')
  expect 200 $B/api/v1/venues/7
  expect 200 $B/api/v1/venues/7
  expect 404 $B/api/v1/venues/9999
  expect 200 "$B/api/v1/venues/7/slots?date=2027-01-15"
  n=$(curl -s -H 'Host: app:8000' -H 'Accept: application/json' "$B/api/v1/venues/7/slots?date=2027-01-15" | python3 -c 'import json,sys; print(len(json.load(sys.stdin)))')
  [ "$n" = 8 ] && echo "  ok   8 slots for one day" || { echo "  FAIL got $n slots"; fails=$((fails+1)); }
  expect 401 $B/api/v1/me/bookings
  expect 401 -H 'Authorization: Bearer nope' $B/api/v1/me/bookings
  expect 200 "${A[@]}" $B/api/v1/me/bookings
  expect 201 "${A[@]}" "${P[@]}" -d '{"slot_id":10,"guests":2}' $B/api/v1/bookings
  expect 409 "${A[@]}" "${P[@]}" -d '{"slot_id":500,"guests":1}' $B/api/v1/bookings
  expect 422 "${A[@]}" "${P[@]}" -d '{"slot_id":10,"guests":9}' $B/api/v1/bookings
  expect 422 "${A[@]}" "${P[@]}" -d '{"guests":1}' $B/api/v1/bookings
  expect 404 "${A[@]}" "${P[@]}" -d '{"slot_id":99999,"guests":1}' $B/api/v1/bookings
  b=$(docker compose exec -T postgres psql -U postgres -d bench -tAc "select booked from slots where id = 10")
  [ "$b" = "$(docker compose exec -T postgres psql -U postgres -d bench_template -tAc "select booked + 2 from slots where id = 10")" ] && echo "  ok   seat count went up by 2" || { echo "  FAIL seat count $b"; fails=$((fails+1)); }
  docker compose rm -sf "$app" >/dev/null 2>&1
done
echo "$fails failure(s)"; exit $fails
