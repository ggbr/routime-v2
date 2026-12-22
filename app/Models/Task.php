<?php

namespace App\Models;

use App\Enums\AgentStage;
use App\Enums\Assignee;
use App\Enums\TaskStatus;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Task extends Model
{
    use HasFactory;

    protected $fillable = [
        'life_area_id', 'title', 'notes', 'assignee', 'status', 'agent_stage',
        'estimate_minutes', 'priority', 'scheduled_for',
        'completed_by', 'completed_by_name', 'completed_at',
    ];

    protected function casts(): array
    {
        return [
            'assignee' => Assignee::class,
            'status' => TaskStatus::class,
            'agent_stage' => AgentStage::class,
            'scheduled_for' => 'date',
            'completed_at' => 'datetime',
        ];
    }

    public function area(): BelongsTo
    {
        return $this->belongsTo(LifeArea::class, 'life_area_id');
    }

    public function events(): HasMany
    {
        return $this->hasMany(TaskEvent::class)->orderBy('id');
    }

    /** Minutos que esta tarefa pesa na carga do dia (tarefa de agente pesa só o tempo fixo de delegar e revisar). */
    public function workloadMinutes(): int
    {
        if ($this->assignee === Assignee::Agent) {
            return config('routime.agent_review_minutes');
        }

        return $this->estimate_minutes;
    }
}
