<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Relations\BelongsTo;

class Booking extends Model
{
    protected $fillable = ['user_id', 'slot_id', 'guests', 'status'];

    public function slot(): BelongsTo
    {
        return $this->belongsTo(Slot::class);
    }
}
