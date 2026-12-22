<?php

namespace App\Services;

use App\Enums\AgentStage;
use App\Enums\Assignee;
use App\Enums\TaskStatus;
use App\Models\Task;
use InvalidArgumentException;

/** Regras de delegação, ciclo do agente, aprovação e registro de quem executou. */
class TaskWorkflow
{
    public function __construct(private Ledger $ledger, private DiaryService $diary) {}

    public function log(Task $task, string $type, Assignee $actor, ?string $actorName = null, ?string $note = null, ?AgentStage $from = null, ?AgentStage $to = null): void
    {
        $task->events()->create([
            'type' => $type, 'actor' => $actor->value, 'actor_name' => $actorName,
            'from_stage' => $from?->value, 'to_stage' => $to?->value, 'note' => $note,
        ]);
    }

    public function delegate(Task $task, array $data = []): Task
    {
        $task->fill([
            'assignee' => Assignee::Agent, 'agent_stage' => AgentStage::ToDelegate, 'stage_changed_at' => now(),
            'briefing' => $data['briefing'] ?? $task->briefing,
            'done_criteria' => $data['done_criteria'] ?? $task->done_criteria,
            'checklist' => $data['checklist'] ?? $task->checklist,
            'estimate_minutes' => $data['estimate_minutes'] ?? $task->estimate_minutes,
            'briefing_minutes' => $task->briefing_minutes ?: config('routime.briefing_minutes'),
        ])->save();
        $this->log($task, 'delegated', Assignee::Me, null, $data['briefing'] ?? null, null, AgentStage::ToDelegate);
        $this->ledger->syncTask($task);

        return $task;
    }

    public function takeBack(Task $task): Task
    {
        $task->update(['assignee' => Assignee::Me, 'agent_stage' => null, 'stage_changed_at' => null]);
        $this->log($task, 'taken_back', Assignee::Me);
        $this->ledger->syncTask($task);

        return $task;
    }

    /** O agente leva `to_delegate|returned → with_agent → verify`; só o usuário usa `ok` e `returned`. */
    public function moveStage(Task $task, AgentStage $to, Assignee $actor, ?string $actorName = null, ?string $note = null): Task
    {
        if (! $task->isAgent()) {
            throw new InvalidArgumentException('A tarefa não está delegada a um agente.');
        }
        if (in_array($to, [AgentStage::Ok, AgentStage::Returned], true) && $actor !== Assignee::Me) {
            throw new InvalidArgumentException('Somente o usuário aprova (ok) ou devolve uma tarefa.');
        }
        if ($to === AgentStage::Returned && ! $note) {
            throw new InvalidArgumentException('Informe o motivo ao devolver.');
        }
        $from = $task->agent_stage;
        if ($from === $to) {
            return $task;
        }

        $task->agent_stage = $to;
        $task->stage_changed_at = now();
        if ($to === AgentStage::Returned) {
            $task->returned_count++;
        }
        if ($to === AgentStage::Ok) {
            $task->status = TaskStatus::Done;
            $task->completed_by = Assignee::Agent->value;
            $task->completed_by_name = $task->events()->where('actor', 'agent')->whereNotNull('actor_name')->latest('id')->value('actor_name');
            $task->completed_at = now();
        } elseif ($task->status === TaskStatus::Done) {
            $task->status = TaskStatus::Todo;
            $task->completed_by = $task->completed_by_name = $task->completed_at = null;
        }
        $task->save();
        $this->log($task, $to === AgentStage::Returned ? 'returned' : 'stage_changed', $actor, $actorName, $note, $from, $to);
        if ($to === AgentStage::Ok) {
            $this->diary->taskDone($task);
        }
        $this->ledger->syncTask($task);

        return $task;
    }

    public function complete(Task $task): Task
    {
        if ($task->isAgent()) {
            throw new InvalidArgumentException('Tarefa delegada só conclui com ok depois da verificação.');
        }
        $task->update(['status' => TaskStatus::Done, 'completed_by' => Assignee::Me->value, 'completed_at' => now()]);
        $this->log($task, 'completed', Assignee::Me);
        $this->diary->taskDone($task);

        return $task;
    }

    public function reopen(Task $task): Task
    {
        $task->update(['status' => TaskStatus::Todo, 'completed_by' => null, 'completed_by_name' => null, 'completed_at' => null]);
        if ($task->isAgent() && $task->agent_stage === AgentStage::Ok) {
            $task->update(['agent_stage' => AgentStage::Verify, 'stage_changed_at' => now()]);
        }
        $this->log($task, 'reopened', Assignee::Me);
        $this->ledger->syncTask($task);

        return $task;
    }
}
