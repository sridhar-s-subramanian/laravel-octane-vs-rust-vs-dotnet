# Booking API on Laravel Octane

The PHP side of the benchmark: Laravel 13 with Octane 2 on FrankenPHP (PHP 8.5).
It implements the same booking API as `../laravel-rust` and `../laravel-go`.

- Routes: `routes/api.php` (prefix `/api/v1`)
- Controllers: `app/Http/Controllers/VenueController.php`, `BookingController.php`
- Token auth: `app/Providers/AppServiceProvider.php` (`api-token` guard)
- Container: `Dockerfile`

See the README at the repo root for how to build, check and benchmark it.
