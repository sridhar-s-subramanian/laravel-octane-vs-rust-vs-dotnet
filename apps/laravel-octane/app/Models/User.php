<?php

namespace App\Models;

use Illuminate\Foundation\Auth\User as Authenticatable;

class User extends Authenticatable
{
    protected $dateFormat = 'Y-m-d H:i:sO';

    protected $hidden = ['password', 'remember_token', 'api_token'];
}
