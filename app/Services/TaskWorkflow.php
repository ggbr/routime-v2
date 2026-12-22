<?php

namespace App\Services;

use App\Enums\AgentStage;
use App\Enums\Assignee;
use App\Enums\TaskStatus;
use App\Models\Task;
use InvalidArgumentException;

/** Regras de delegação, estágios do agente e registro de quem executou. */
class TaskWorkflow
{
    public function log(Task $task, string $type, Assignee $actor, ?string $actorName = null, ?string $note = null, ?AgentStage $from = null, ?AgentStage $to = null): void
    {
        $task->events()->create([
            'type' => $type,
            'actor' => $actor->value,
            'actor_name' => $actorName,
            'from_stage' => $from?->value,
            'to_stage' => $to?->value,
            'note' => $note,
        ]);
    }

    public function delegate(Task $task, ?string $note = null): Task
    {
        $task->update(['assignee' => Assignee::Agent, 'agent_stage' => AgentStage::Backlog]);
        $this->log($task, 'delegated', Assignee::Me, null, $note, null, AgentStage::Backlog);

        return $task;
    }

    public function takeBack(Task $task): Task
    {
        $task->update(['assignee' => Assignee::Me, 'agent_stage' => null]);
        $this->log($task, 'taken_back', Assignee::Me);

        return $task;
    }

    public function moveStage(Task $task, AgentStage $to, Assignee $actor, ?string $actorName = null, ?string $note = null): Task
    {
        if ($task->assignee !== Assignee::Agent) {
            throw new InvalidArgumentException('A tarefa não está delegada a um agente.');
        }
        // Só o usuário aprova (done) ou devolve (rework) depois da revisão.
        if (in_array($to, [AgentStage::Done, AgentStage::Rework], true) && $actor !== Assignee::Me) {
            throw new InvalidArgumentException('Somente o usuário aprova ou devolve uma tarefa em revisão.');
        }

        $from = $task->agent_stage;
        $task->agent_stage = $to;
        if ($to === AgentStage::Done) {
            $task->status = TaskStatus::Done;
            $task->completed_by = Assignee::Agent->value;
            $task->completed_by_name = $task->events()->where('actor', 'agent')->latest('id')->value('actor_name');
            $task->completed_at = now();
        } elseif ($task->status === TaskStatus::Done) {
            $task->status = TaskStatus::Todo;
            $task->completed_by = $task->completed_by_name = $task->completed_at = null;
        }
        $task->save();
        $this->log($task, 'stage_changed', $actor, $actorName, $note, $from, $to);

        return $task;
    }

    public function complete(Task $task): Task
    {
        $task->update([
            'status' => TaskStatus::Done,
            'completed_by' => Assignee::Me->value,
            'completed_at' => now(),
        ]);
        $this->log($task, 'completed', Assignee::Me);

        return $task;
    }
}
