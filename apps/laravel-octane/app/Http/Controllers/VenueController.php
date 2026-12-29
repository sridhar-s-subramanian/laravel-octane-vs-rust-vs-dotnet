<?php

namespace App\Http\Controllers;

use App\Models\Slot;
use App\Models\Venue;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Cache;

class VenueController
{
    public function show(int $venue)
    {
        // Cache plain data, as the Rust and Go apps do. Laravel 13 refuses to unserialize objects from the cache by default.
        return Cache::remember("venue:{$venue}", 60, fn () => Venue::findOrFail($venue)->toArray());
    }

    public function slots(Request $request, int $venue)
    {
        $filters = $request->validate(['date' => ['required', 'date_format:Y-m-d']]);

        $start = Carbon::createFromFormat('Y-m-d', $filters['date'], 'UTC')->startOfDay();

        return Slot::where('venue_id', $venue)
            ->where('starts_at', '>=', $start)
            ->where('starts_at', '<', $start->copy()->addDay())
            ->orderBy('starts_at')
            ->get();
    }
}
