<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Agent;
use App\Models\Task;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AgentController extends Controller
{
    public function index(): JsonResponse
    {
        return response()->json(Agent::orderBy('id')->get()->map(fn (Agent $a) => $a->toArray() + ['last_used_at' => $a->tokens()->max('last_used_at')]));
    }

    public function store(Request $request): JsonResponse
    {
        $agent = Agent::create($request->validate(['name' => 'required|string|max:80']));

        return response()->json(['agent' => $agent, 'token' => $agent->createToken($agent->name, ['agent'])->plainTextToken], 201);
    }

    public function destroy(Agent $agent): JsonResponse
    {
        $agent->tokens()->delete();
        $agent->delete();

        return response()->json(null, 204);
    }

    public function board(): JsonResponse
    {
        $tasks = Task::with('area')->where('assignee', 'agent')->orderBy('stage_changed_at')->get();
        $stages = collect(['to_delegate', 'with_agent', 'verify', 'returned', 'ok'])
            ->mapWithKeys(fn ($s) => [$s => $tasks->filter(fn ($t) => $t->agent_stage?->value === $s)->values()]);
        $cut = now()->subHours(config('routime.stale_delivery_hours'));

        return response()->json([
            'stages' => $stages,
            'counts' => $stages->map->count(),
            'waiting_for_me' => $stages['verify']->count(),
            'alerts' => $stages['verify']->filter(fn ($t) => $t->stage_changed_at?->lt($cut))->map(fn ($t) => [
                'type' => 'stale_delivery', 'task_id' => $t->id, 'message' => "«{$t->title}» espera verificação há mais de um dia."])->values(),
        ]);
    }
}
