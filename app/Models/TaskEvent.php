<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class TaskEvent extends Model
{
    public const UPDATED_AT = null;

    protected $fillable = ['task_id', 'type', 'actor', 'actor_name', 'from_stage', 'to_stage', 'note'];

    public function task(): BelongsTo
    {
        return $this->belongsTo(Task::class);
    }
}
