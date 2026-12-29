# Results

Medians across runs. See README for the exact method and hardware.

| | Max req/s | p50 at max (ms) | p99 at max (ms) | CPU at max (cores) | Peak memory at max (MB) |
|---|---|---|---|---|---|
| Laravel Octane (PHP 8.5, FrankenPHP) | 360 | 175.0 | 236.2 | 0.92 | 156 |
| Laravel Rust 0.5 | 5349 | 7.8 | 37.2 | 0.95 | 13 |
| ASP.NET Core 10 (EF Core) | 2919 | 16.4 | 57.1 | 0.98 | 220 |

Fixed load of 100 req/s:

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
