#!/usr/bin/env bash
# Fixed-load pass that samples CPU and memory only in the measured window, after the warm-up.
# Usage: scripts/steady.sh [reps] [apps...]
set -euo pipefail
cd "$(dirname "$0")/.."
REPS=${1:-3}; shift || true
APPS=${*:-octane rust dotnet}
RATE=${RATE:-100}; WARMUP=${WARMUP:-90s}; DURATION=${DURATION:-60s}
OUT=results/raw; mkdir -p "$OUT"; chmod 777 "$OUT"
compose() { docker compose "$@"; }
for rep in $(seq 1 "$REPS"); do
  for app in $APPS; do
    echo "== steady $app, run $rep"
    compose rm -sf "$app" >/dev/null 2>&1 || true
    scripts/reset-db.sh
    compose up -d "$app" >/dev/null 2>&1
    until curl -fs -o /dev/null http://127.0.0.1:18000/up; do sleep 0.1; done
    sleep 2
    stop=$(mktemp -u)
    ( sleep $(( ${WARMUP%s} + 2 )); scripts/sample.sh "app-$app" "$stop" > "$OUT/$app-steady-$rep.res" ) &
    sp=$!
    compose run --rm -T -e MODE=latency -e RATE="$RATE" -e WARMUP="$WARMUP" -e DURATION="$DURATION" \
      -e OUT="/results/raw/$app-steady-$rep.json" k6 run -q /scripts/bookings.js >/dev/null 2>"$OUT/$app-steady-$rep.k6.log" || true
    touch "$stop"; wait $sp; rm -f "$stop"
    compose rm -sf "$app" >/dev/null 2>&1
  done
done
