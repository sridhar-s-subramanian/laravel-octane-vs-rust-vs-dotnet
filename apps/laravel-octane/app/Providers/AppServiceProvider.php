<?php

namespace App\Providers;

use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\ServiceProvider;

class AppServiceProvider extends ServiceProvider
{
    public function boot(): void
    {
        // Same scheme as the Rust and Go apps: the bearer token's SHA-256 is stored in users.api_token.
        Auth::viaRequest('api-token', function (Request $request) {
            $token = $request->bearerToken();

            return $token ? User::where('api_token', hash('sha256', $token))->first() : null;
        });
    }
}
