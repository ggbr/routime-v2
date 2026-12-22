<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class HabitLog extends Model
{
    protected $fillable = ['habit_id', 'date', 'status'];

    protected function casts(): array
    {
        return ['date' => 'date:Y-m-d'];
    }
}
