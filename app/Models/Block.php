<?php

namespace App\Models;

use App\Enums\BlockKind;
use Illuminate\Database\Eloquent\Model;

class Block extends Model
{
    protected $attributes = ['fixed' => false, 'kind' => 'other'];

    protected $fillable = ['date', 'start_time', 'minutes', 'life_area_id', 'kind', 'title', 'task_id', 'habit_id', 'fixed'];

    protected function casts(): array
    {
        return ['date' => 'date:Y-m-d', 'kind' => BlockKind::class, 'fixed' => 'boolean'];
    }
}
