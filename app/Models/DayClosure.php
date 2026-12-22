<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class DayClosure extends Model
{
    protected $fillable = ['date', 'closed_at', 'summary', 'snapshot'];

    protected function casts(): array
    {
        return ['date' => 'date:Y-m-d', 'closed_at' => 'datetime', 'summary' => 'array', 'snapshot' => 'array'];
    }
}
