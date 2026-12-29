# Laravel Octane vs Laravel Rust vs ASP.NET Core

The same small booking API, written with Laravel Octane, Laravel for Rust and ASP.NET Core,
then load tested on the same machine with the same database, the same data and the same traffic.
Write-up: https://sivasubramanian.me/blog/laravel-octane-vs-rust-vs-dotnet/

| App | Framework | Runtime |
|---|---|---|
| `apps/laravel-octane` | Laravel 13.49 + Octane 2.28 | PHP 8.5.14 (ZTS) on FrankenPHP 1.14 worker mode |
| `apps/laravel-rust` | Laravel for Rust 0.5.0 (public beta) | Rust 1.100, Axum + Tokio, release build |
| `apps/dotnet` | ASP.NET Core 10 minimal API, EF Core 10.0.15 + Npgsql 10.0.4 | .NET 10.0.16 |

## The app

A venue booking API. Postgres 17 for data, Redis 7 for cache. Every app uses the
same SQL schema and seed (`shared/db`): 1,000 users, 50 venues, 12,000 time slots and 20,000 bookings.

| Endpoint | Auth | What it does | Share of traffic |
|---|---|---|---|
| `GET /api/v1/venues/{id}/slots?date=` | none | validates the date, reads the day's 8 slots | 40% |
| `GET /api/v1/venues/{id}` | none | venue from Redis, cached for 60 s | 25% |
| `GET /api/v1/me/bookings` | bearer token | user's bookings, 20 per page, slot eager loaded | 20% |
| `POST /api/v1/bookings` | bearer token | validates, then in a transaction locks the slot row (`FOR UPDATE`), checks capacity (409 when full), adds the seats and creates the booking (201) | 15% |

Auth is the same in all three: the token's SHA-256 is stored in `users.api_token` and the app looks the user up by it
(`Auth::viaRequest` in PHP, a `RequestGuard` in Rust, a small `AuthenticationHandler` in .NET).
The Laravel apps are written the way the framework docs show. The .NET app uses EF Core with a pooled `DbContext`,
the Redis `IDistributedCache`, and one line of SQL for the row lock (`FromSql`), since EF Core has no lock method.
Its validation is written by hand so it returns the same 422 shape as Laravel, and its JSON is snake_case.

`scripts/check.sh` runs the same 14 checks against each app (200, 401, 404, 409, 422, 201,
eight slots per day, seat count goes up) before anything is timed.

Known differences, kept as each framework does it by default:
- A missing `date` query parameter gives 400 on Rust, 422 on PHP and .NET.
- Rust rejects requests whose Host header doesn't match `APP_URL` (trusted hosts on by default). Octane and .NET don't check.
- PHP prints timestamps with microseconds.

## How it was measured

- One machine: 4 vCPU Intel Xeon cloud VM, 16 GB RAM, Docker 29 on cgroup v1. Not production hardware, so compare the apps with each other, not with your servers.
- Each app container is pinned to **one CPU core** (`cpuset: "0"`) with a 2 GiB memory limit.
  Postgres and Redis share cores 1 and 2. k6 runs on core 3, so the load generator never takes the app's CPU.
- Before every run the database is recreated from a seeded template and Redis is flushed (`scripts/reset-db.sh`).
- **Max throughput:** k6 with 64 virtual users and no think time, a warm-up, then 60 s measured.
- **Fixed load:** k6 at a constant 100 requests per second (open model), a warm-up, then 60 s measured.
- **Warm-up:** 90 s for Octane and Rust, 180 s for .NET. .NET's tiered JIT needs 75 to 100 s of saturated load on one core
  to reach full speed; Octane and Rust are at full speed within seconds. The .NET runs with a 90 s warm-up are kept in
  `results/dotnet-90s-warmup` (max req/s 2,704, 3,435 and 1,972).
- CPU and memory are read from the container's cgroup every 0.5 s (memory like `docker stats`: usage minus inactive page cache).
  `scripts/steady.sh` repeats the fixed load and samples only after the warm-up, so JIT work doesn't count.
- **Cold start:** from `docker start` until `/up` answers 200.
- Each test ran **3 times**; the tables show medians. Raw k6 summaries are in `results/raw`.
- Octane runs 2 FrankenPHP workers with OPcache on. Rust and .NET use a pool of 20 database connections.
  .NET runs with its default garbage collector settings.
- A 409 (slot full) counts as a correct answer, not an error.

## Results

| | Max req/s | p50 at max (ms) | p99 at max (ms) | CPU at max (cores) | Peak memory at max (MB) |
|---|---|---|---|---|---|
| Laravel Octane (PHP 8.5, FrankenPHP) | 360 | 175.0 | 236.2 | 0.92 | 156 |
| Laravel Rust 0.5 | 5349 | 7.8 | 37.2 | 0.95 | 13 |
| ASP.NET Core 10 (EF Core) | 2919 | 16.4 | 57.1 | 0.98 | 220 |

Fixed load of 100 req/s (CPU and memory here are sampled across the warm-up and the measured minute; the table after it samples the measured minute only):

| | p50 (ms) | p95 (ms) | p99 (ms) | CPU (cores) | Memory (MB) | Idle memory (MB) | Cold start (ms) |
|---|---|---|---|---|---|---|---|
| Laravel Octane (PHP 8.5, FrankenPHP) | 3.92 | 9.55 | 14.37 | 0.370 | 153 | 103 | 1586 |
| Laravel Rust 0.5 | 1.14 | 3.60 | 4.77 | 0.060 | 14 | 6 | 194 |
| ASP.NET Core 10 (EF Core) | 1.46 | 5.48 | 6.84 | 0.200 | 218 | 26 | 724 |

Max req/s in each of the runs: Laravel Octane (PHP 8.5, FrankenPHP) 349, 360, 378; Laravel Rust 0.5 5,349, 5,256, 5,490; ASP.NET Core 10 (EF Core) 2,919, 2,978, 2,485

Req/s during the warm-up of each max run: Laravel Octane (PHP 8.5, FrankenPHP) (90 s) 363, 358, 357; Laravel Rust 0.5 (90 s) 4,828, 5,443, 4,936; ASP.NET Core 10 (EF Core) (180 s) 1,805, 2,168, 1,838

CPU and memory at 100 req/s, sampled after the warm-up only (scripts/steady.sh):

| | CPU (cores) | Average memory (MB) | Peak memory (MB) |
|---|---|---|---|
| Laravel Octane (PHP 8.5, FrankenPHP) | 0.380 | 154 | 158 |
| Laravel Rust 0.5 | 0.060 | 14 | 14 |
| ASP.NET Core 10 (EF Core) | 0.150 | 218 | 218 |

Docker image size (uncompressed): Laravel Octane (PHP 8.5, FrankenPHP) 954 MB, Laravel Rust 0.5 165 MB, ASP.NET Core 10 (EF Core) 353 MB

Failed requests (median share) at max load: Laravel Octane (PHP 8.5, FrankenPHP) 0.00%, Laravel Rust 0.5 0.00%, ASP.NET Core 10 (EF Core) 0.00%

## Run it yourself

```bash
echo "APP_KEY=base64:$(head -c32 /dev/urandom | base64)" > .env
docker compose --profile octane --profile rust --profile dotnet build
scripts/check.sh                            # same answers from all three
WARMUP=90s scripts/bench.sh 3 octane rust   # about 30 minutes
WARMUP=180s scripts/bench.sh 3 dotnet       # about 25 minutes
scripts/steady.sh 3 octane rust dotnet      # CPU and memory after the warm-up
python3 scripts/report.py
cat results/RESULTS.md
```

Settings can be changed with environment variables: `VUS`, `RATE`, `WARMUP`, `DURATION`, `OCTANE_WORKERS`.
`scripts/sample.sh` reads cgroup v1 or v2 paths.

## Caveats

- Laravel for Rust is a public beta (0.5.0). Numbers will move.
- One way to write .NET: EF Core, not Dapper or raw Npgsql, and no ReadyToRun or Native AOT.
- One small API on one core. Real apps spend more time in the database, in other services and in your own code.
- A shared cloud VM is noisy, so read the multipliers as rough.

## License

MIT. See [LICENSE](LICENSE).
