<?php

namespace App\Http\Controllers\Api;

use App\Enums\AgentStage;
use App\Enums\Assignee;
use App\Http\Controllers\Controller;
use App\Models\Task;
use App\Services\TaskWorkflow;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use InvalidArgumentException;

class TaskController extends Controller
{
    public function __construct(private TaskWorkflow $workflow) {}

    public function index(Request $request): JsonResponse
    {
        $tasks = Task::with('area')
            ->when($request->query('assignee'), fn ($q, $v) => $q->where('assignee', $v))
            ->when($request->query('agent_stage'), fn ($q, $v) => $q->where('agent_stage', $v))
            ->when($request->query('date'), fn ($q, $v) => $q->whereDate('scheduled_for', $v))
            ->orderBy('priority')->orderBy('id')
            ->get();

        return response()->json($tasks);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'life_area_id' => ['required', 'exists:life_areas,id'],
            'title' => ['required', 'string', 'max:200'],
            'notes' => ['nullable', 'string'],
            'estimate_minutes' => ['nullable', 'integer', 'min:5', 'max:600'],
            'priority' => ['nullable', 'integer', 'between:1,3'],
            'scheduled_for' => ['nullable', 'date'],
            'assignee' => ['nullable', Rule::enum(Assignee::class)],
        ]);
        $task = Task::create($data);
        if (($data['assignee'] ?? null) === 'agent') {
            $task->update(['agent_stage' => AgentStage::Backlog]);
        }
        $this->workflow->log($task, 'created', Assignee::Me);

        return response()->json($task->load('area'), 201);
    }

    public function show(Task $task): JsonResponse
    {
        return response()->json($task->load('area', 'events'));
    }

    public function update(Request $request, Task $task): JsonResponse
    {
        $task->update($request->validate([
            'life_area_id' => ['sometimes', 'exists:life_areas,id'],
            'title' => ['sometimes', 'string', 'max:200'],
            'notes' => ['nullable', 'string'],
            'estimate_minutes' => ['sometimes', 'integer', 'min:5', 'max:600'],
            'priority' => ['sometimes', 'integer', 'between:1,3'],
            'scheduled_for' => ['nullable', 'date'],
        ]));

        return response()->json($task->load('area'));
    }

    public function destroy(Task $task): JsonResponse
    {
        $task->delete();

        return response()->json(null, 204);
    }

    public function complete(Task $task): JsonResponse
    {
        return response()->json($this->workflow->complete($task));
    }

    public function delegate(Request $request, Task $task): JsonResponse
    {
        $note = $request->validate(['note' => ['nullable', 'string']])['note'] ?? null;

        return response()->json($this->workflow->delegate($task, $note));
    }

    public function takeBack(Task $task): JsonResponse
    {
        return response()->json($this->workflow->takeBack($task));
    }

    /** Usado pelo agente externo (API/MCP) e pelo usuário para mover a tarefa no mini Kanban. */
    public function stage(Request $request, Task $task): JsonResponse
    {
        $data = $request->validate([
            'stage' => ['required', Rule::enum(AgentStage::class)],
            'actor' => ['nullable', Rule::enum(Assignee::class)],
            'actor_name' => ['nullable', 'string', 'max:80'],
            'note' => ['nullable', 'string'],
        ]);

        try {
            $task = $this->workflow->moveStage(
                $task,
                AgentStage::from($data['stage']),
                Assignee::from($data['actor'] ?? 'agent'),
                $data['actor_name'] ?? null,
                $data['note'] ?? null,
            );
        } catch (InvalidArgumentException $e) {
            return response()->json(['message' => $e->getMessage()], 422);
        }

        return response()->json($task);
    }
}
