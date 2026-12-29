#!/usr/bin/env bash
# Gives every run the same starting data: "bench" is recreated from a seeded template.
set -euo pipefail
cd "$(dirname "$0")/.."
psql() { docker compose exec -T postgres psql -U postgres -v ON_ERROR_STOP=1 -q "$@"; }

if ! psql -d postgres -tAc "select 1 from pg_database where datname='bench_template'" | grep -q 1; then
  echo "Seeding template database (once)..."
  psql -d postgres -c "create database bench_template"
  psql -d bench_template -f /bench-db/schema.sql
  psql -d bench_template -f /bench-db/seed.sql
fi
psql -d postgres -c "select pg_terminate_backend(pid) from pg_stat_activity where datname='bench' and pid <> pg_backend_pid()" >/dev/null
psql -d postgres -c "drop database if exists bench"
psql -d postgres -c "create database bench template bench_template"
psql -d bench -c "vacuum analyze" 
docker compose exec -T redis redis-cli flushall >/dev/null
