<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Habit extends Model
{
    protected $fillable = ['name', 'life_area_id', 'minutes', 'weekdays', 'start_time', 'minimal_title', 'minimal_minutes', 'active'];

    protected function casts(): array
    {
        return ['weekdays' => 'array', 'active' => 'boolean'];
    }

    public function logs(): HasMany
    {
        return $this->hasMany(HabitLog::class);
    }
}
