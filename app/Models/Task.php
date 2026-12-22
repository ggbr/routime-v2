<?php

namespace App\Models;

use App\Enums\AgentStage;
use App\Enums\Assignee;
use App\Enums\TaskStatus;
use App\Enums\Urgency;
use App\Enums\Weight;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Task extends Model
{
    protected $attributes = ['assignee' => 'me', 'status' => 'todo', 'urgency' => 'today', 'weight' => 'medium', 'fixed' => false,
        'estimate_minutes' => 30, 'briefing_minutes' => 5, 'verify_minutes' => 10, 'returned_count' => 0];

    protected $fillable = [
        'life_area_id', 'title', 'notes', 'assignee', 'status', 'agent_stage', 'stage_changed_at',
        'urgency', 'weight', 'fixed', 'estimate_minutes', 'briefing', 'done_criteria', 'checklist',
        'briefing_minutes', 'verify_minutes', 'scheduled_for', 'starts_at',
        'completed_by', 'completed_by_name', 'completed_at', 'returned_count',
    ];

    protected function casts(): array
    {
        return [
            'assignee' => Assignee::class,
            'status' => TaskStatus::class,
            'agent_stage' => AgentStage::class,
            'urgency' => Urgency::class,
            'weight' => Weight::class,
            'fixed' => 'boolean',
            'scheduled_for' => 'date:Y-m-d',
            'stage_changed_at' => 'datetime',
            'completed_at' => 'datetime',
        ];
    }

    protected function checklist(): \Illuminate\Database\Eloquent\Casts\Attribute
    {
        return \Illuminate\Database\Eloquent\Casts\Attribute::make(
            get: fn ($v) => $v === null ? [] : (is_array($v) ? $v : json_decode($v, true)),
            set: fn ($v) => json_encode($v ?? []),
        );
    }

    public function area(): BelongsTo
    {
        return $this->belongsTo(LifeArea::class, 'life_area_id');
    }

    public function events(): HasMany
    {
        return $this->hasMany(TaskEvent::class)->orderBy('id');
    }

    public function isAgent(): bool
    {
        return $this->assignee === Assignee::Agent;
    }
}
