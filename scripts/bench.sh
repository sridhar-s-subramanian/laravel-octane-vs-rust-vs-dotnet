#!/usr/bin/env bash
# Runs the whole benchmark: for each app and each repetition,
# a fresh database, a cold start, a max-throughput run and a fixed-rate latency run.
# Usage: scripts/bench.sh [reps] [apps...]     e.g. scripts/bench.sh 3 octane rust dotnet
set -euo pipefail
cd "$(dirname "$0")/.."
REPS=${1:-3}; shift || true
APPS=${*:-octane rust dotnet}
VUS=${VUS:-64}; RATE=${RATE:-100}; WARMUP=${WARMUP:-20s}; DURATION=${DURATION:-60s}
export VUS RATE WARMUP DURATION
OUT=results/raw; mkdir -p "$OUT"; chmod 777 "$OUT"
compose() { docker compose "$@"; }

compose up -d postgres redis >/dev/null
until compose exec -T postgres pg_isready -U postgres -q; do sleep 1; done

k6run() { # app rep mode
  local f="/results/raw/$1-$3-$2.json" stop; stop=$(mktemp -u)
  scripts/sample.sh "app-$1" "$stop" > "$OUT/$1-$3-$2.res" &
  local sp=$!
  compose run --rm -T -e MODE="$3" -e VUS="$VUS" -e RATE="$RATE" -e WARMUP="$WARMUP" -e DURATION="$DURATION" \
    -e OUT="$f" k6 run -q /scripts/bookings.js >/dev/null 2>"$OUT/$1-$3-$2.k6.log" || true
  touch "$stop"; wait $sp; rm -f "$stop"
  echo "$WARMUP" > "$OUT/$1-$3-$2.warmup"
}

start_app() { # app tag
  compose rm -sf "$1" >/dev/null 2>&1 || true
  scripts/reset-db.sh
  compose create "$1" >/dev/null 2>&1
  local t0 t1; t0=$(date +%s%N)
  docker start "app-$1" >/dev/null
  until curl -fs -o /dev/null http://127.0.0.1:18000/up; do sleep 0.01; done
  t1=$(date +%s%N)
  echo "$(( (t1 - t0) / 1000000 ))" > "$OUT/$1-coldstart-$2.ms"
  sleep 2
}

for rep in $(seq 1 "$REPS"); do
  for app in $APPS; do
    echo "== $app, run $rep"
    start_app "$app" "$rep-a"
    scripts/sample.sh "app-$app" "$OUT/.idle" > "$OUT/$app-idle-$rep.res" & ip=$!; sleep 3; touch "$OUT/.idle"; wait $ip; rm -f "$OUT/.idle"
    k6run "$app" "$rep" throughput
    start_app "$app" "$rep-b"
    k6run "$app" "$rep" latency
    docker logs "app-$app" > "$OUT/$app-$rep.app.log" 2>&1 || true
    compose rm -sf "$app" >/dev/null 2>&1
  done
done
python3 scripts/report.py
