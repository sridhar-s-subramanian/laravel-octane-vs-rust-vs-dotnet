<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model as Eloquent;

abstract class Model extends Eloquent
{
    // Columns are timestamptz, which Postgres returns as "2027-01-15 09:00:00+00".
    protected $dateFormat = 'Y-m-d H:i:sO';
}
