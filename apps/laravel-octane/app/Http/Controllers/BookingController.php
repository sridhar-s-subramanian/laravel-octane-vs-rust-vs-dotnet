<?php

namespace App\Http\Controllers;

use App\Models\Booking;
use App\Models\Slot;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class BookingController
{
    public function index(Request $request)
    {
        return Booking::where('user_id', $request->user()->id)
            ->with('slot')
            ->latest('id')
            ->paginate(20);
    }

    public function store(Request $request)
    {
        $input = $request->validate([
            'slot_id' => ['required', 'integer', 'min:1'],
            'guests' => ['required', 'integer', 'min:1', 'max:8'],
        ]);

        $booking = DB::transaction(function () use ($request, $input) {
            $slot = Slot::whereKey($input['slot_id'])->lockForUpdate()->firstOrFail();

            abort_if($slot->booked + $input['guests'] > $slot->capacity, 409, 'This slot is full.');

            DB::table('slots')->where('id', $slot->id)->increment('booked', $input['guests']);

            return Booking::create([
                'user_id' => $request->user()->id,
                'slot_id' => $slot->id,
                'guests' => $input['guests'],
                'status' => 'confirmed',
            ]);
        });

        return response()->json($booking, 201);
    }
}
