<?php

namespace App\Http\Controllers\Api;

use App\Enums\AgentStage;
use App\Enums\Assignee;
use App\Enums\Urgency;
use App\Enums\Weight;
use App\Http\Controllers\Controller;
use App\Models\Task;
use App\Services\Ledger;
use App\Services\TaskWorkflow;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;
use InvalidArgumentException;

class TaskController extends Controller
{
    public function __construct(private TaskWorkflow $workflow, private Ledger $ledger) {}

    public function index(Request $request): JsonResponse
    {
        $tasks = Task::with('area')
            ->when($request->query('assignee'), fn ($q, $v) => $q->where('assignee', $v))
            ->when($request->query('agent_stage'), fn ($q, $v) => $q->where('agent_stage', $v))
            ->when($request->query('status'), fn ($q, $v) => $q->where('status', $v))
            ->when($request->query('area_id'), fn ($q, $v) => $q->where('life_area_id', $v))
            ->when($request->query('date'), fn ($q, $v) => $q->whereDate('scheduled_for', $v))
            ->when($request->boolean('inbox'), fn ($q) => $q->whereNull('scheduled_for')->where('status', 'todo'))
            ->orderBy('id')->get();

        return response()->json($tasks);
    }

    private function rules(bool $create): array
    {
        $req = $create ? 'required' : 'sometimes';

        return [
            'life_area_id' => [$req, 'exists:life_areas,id'],
            'title' => [$req, 'string', 'max:200'],
            'notes' => 'nullable|string',
            'urgency' => ['sometimes', Rule::enum(Urgency::class)],
            'weight' => ['sometimes', Rule::enum(Weight::class)],
            'fixed' => 'sometimes|boolean',
            'estimate_minutes' => 'sometimes|integer|min:5|max:1440',
            'scheduled_for' => 'nullable|date',
            'starts_at' => ['nullable', 'regex:/^([01]\d|2[0-3]):[0-5]\d$/'],
        ];
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate($this->rules(true) + ['assignee' => ['sometimes', Rule::enum(Assignee::class)]]);
        $task = Task::create($data + [
            'briefing_minutes' => config('routime.briefing_minutes'), 'verify_minutes' => config('routime.verify_minutes'),
        ]);
        if (($data['assignee'] ?? null) === 'agent') {
            $task->update(['agent_stage' => AgentStage::ToDelegate, 'stage_changed_at' => now()]);
        }
        $this->workflow->log($task, 'created', Assignee::Me);
        $this->ledger->syncTask($task);

        return response()->json($task->refresh()->load("area"), 201);
    }

    public function show(Task $task): JsonResponse
    {
        return response()->json($task->load('area', 'events'));
    }

    public function update(Request $request, Task $task): JsonResponse
    {
        $task->update($request->validate($this->rules(false) + [
            'briefing' => 'nullable|string', 'done_criteria' => 'nullable|string',
            'checklist' => 'nullable|array', 'checklist.*' => 'string',
        ]));
        $this->ledger->syncTask($task);

        return response()->json($task->load('area'));
    }

    public function destroy(Task $task): JsonResponse
    {
        $task->delete();

        return response()->json(null, 204);
    }

    private function guard(callable $fn): JsonResponse
    {
        try {
            return response()->json($fn());
        } catch (InvalidArgumentException $e) {
            return response()->json(['message' => $e->getMessage()], 422);
        }
    }

    public function complete(Task $task): JsonResponse
    {
        return $this->guard(fn () => $this->workflow->complete($task));
    }

    public function reopen(Task $task): JsonResponse
    {
        return $this->guard(fn () => $this->workflow->reopen($task));
    }

    public function delegate(Request $request, Task $task): JsonResponse
    {
        $data = $request->validate([
            'briefing' => 'required|string', 'done_criteria' => 'nullable|string',
            'checklist' => 'nullable|array', 'checklist.*' => 'string', 'estimate_minutes' => 'sometimes|integer|min:5|max:1440',
        ]);

        return $this->guard(fn () => $this->workflow->delegate($task, $data));
    }

    public function takeBack(Task $task): JsonResponse
    {
        return $this->guard(fn () => $this->workflow->takeBack($task));
    }

    public function stage(Request $request, Task $task): JsonResponse
    {
        $data = $request->validate([
            'stage' => ['required', Rule::enum(AgentStage::class)], 'actor_name' => 'nullable|string|max:80', 'note' => 'nullable|string',
        ]);

        return $this->guard(fn () => $this->workflow->moveStage($task, AgentStage::from($data['stage']),
            Assignee::Me, $data['actor_name'] ?? null, $data['note'] ?? null));
    }

    public function approve(Task $task): JsonResponse
    {
        return $this->guard(fn () => $this->workflow->moveStage($task, AgentStage::Ok, Assignee::Me));
    }

    public function return(Request $request, Task $task): JsonResponse
    {
        $reason = $request->validate(['reason' => 'required|string'])['reason'];

        return $this->guard(fn () => $this->workflow->moveStage($task, AgentStage::Returned, Assignee::Me, null, $reason));
    }

    public function event(Request $request, Task $task): JsonResponse
    {
        $this->workflow->log($task, 'note', Assignee::Me, null, $request->validate(['note' => 'required|string'])['note']);

        return response()->json($task->load('events'), 201);
    }
}
