<?php

use App\Http\Controllers\BookingController;
use App\Http\Controllers\VenueController;
use Illuminate\Support\Facades\Route;

Route::get('/venues/{venue}', [VenueController::class, 'show']);
Route::get('/venues/{venue}/slots', [VenueController::class, 'slots']);

Route::middleware('auth:api')->group(function () {
    Route::get('/me/bookings', [BookingController::class, 'index']);
    Route::post('/bookings', [BookingController::class, 'store']);
});
