<?php

namespace App\Models;

class Slot extends Model
{
    protected function casts(): array
    {
        return ['starts_at' => 'datetime', 'capacity' => 'integer', 'booked' => 'integer'];
    }
}
