<?php

namespace App\Services;

use App\Enums\AgentStage;
use App\Enums\Assignee;
use App\Models\Agent;
use App\Models\Task;
use InvalidArgumentException;

/** O que um agente externo pode fazer, por API ou MCP. Nunca aprova nem devolve. */
class AgentTasks
{
    public function __construct(private TaskWorkflow $workflow, private DiaryService $diary) {}

    public function list(): array
    {
        return Task::with('area')->where('assignee', 'agent')->whereIn('agent_stage', ['to_delegate', 'with_agent', 'returned'])
            ->whereNotNull('briefing')->orderBy('id')->get()->map(fn (Task $t) => $this->view($t))->all();
    }

    public function view(Task $t): array
    {
        return ['id' => $t->id, 'title' => $t->title, 'area' => $t->area?->name, 'stage' => $t->agent_stage?->value,
            'briefing' => $t->briefing, 'done_criteria' => $t->done_criteria, 'checklist' => $t->checklist ?? [],
            'estimate_minutes' => $t->estimate_minutes, 'returned_count' => $t->returned_count,
            'history' => $t->events()->latest('id')->limit(20)->get()->reverse()->values()->map(fn ($e) => [
                'type' => $e->type, 'actor' => $e->actor, 'actor_name' => $e->actor_name, 'note' => $e->note, 'at' => $e->created_at])->all()];
    }

    private function mine(int $id): Task
    {
        $t = Task::findOrFail($id);
        if (! $t->isAgent()) {
            throw new InvalidArgumentException('A tarefa não está delegada a um agente.');
        }

        return $t;
    }

    public function claim(Agent $agent, int $id): array
    {
        $t = $this->mine($id);
        if (! in_array($t->agent_stage, [AgentStage::ToDelegate, AgentStage::Returned], true) || ! $t->briefing) {
            throw new InvalidArgumentException('A tarefa não está disponível para pegar.');
        }

        return $this->view($this->workflow->moveStage($t, AgentStage::WithAgent, Assignee::Agent, $agent->name));
    }

    public function progress(Agent $agent, int $id, string $note): array
    {
        $t = $this->mine($id);
        if ($t->agent_stage !== AgentStage::WithAgent) {
            throw new InvalidArgumentException('Só dá para anotar andamento de tarefa que está com o agente.');
        }
        $this->workflow->log($t, 'progress', Assignee::Agent, $agent->name, $note);

        return $this->view($t);
    }

    public function deliver(Agent $agent, int $id, string $note): array
    {
        $t = $this->mine($id);
        if ($t->agent_stage !== AgentStage::WithAgent) {
            throw new InvalidArgumentException('Só entrega tarefa que está com o agente.');
        }

        return $this->view($this->workflow->moveStage($t, AgentStage::Verify, Assignee::Agent, $agent->name, $note));
    }

    public function get(int $id): array
    {
        return $this->view($this->mine($id));
    }

    public function searchDiary(string $q): array
    {
        return $this->diary->search($q);
    }
}
