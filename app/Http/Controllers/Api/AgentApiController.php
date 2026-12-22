<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\AgentTasks;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use InvalidArgumentException;

class AgentApiController extends Controller
{
    public function __construct(private AgentTasks $agents) {}

    private function run(callable $fn): JsonResponse
    {
        try {
            return response()->json($fn());
        } catch (InvalidArgumentException $e) {
            return response()->json(['message' => $e->getMessage()], 422);
        }
    }

    public function tasks(): JsonResponse
    {
        return response()->json($this->agents->list());
    }

    public function claim(Request $request, int $id): JsonResponse
    {
        return $this->run(fn () => $this->agents->claim($request->user(), $id));
    }

    public function progress(Request $request, int $id): JsonResponse
    {
        $note = $request->validate(['note' => 'required|string'])['note'];

        return $this->run(fn () => $this->agents->progress($request->user(), $id, $note));
    }

    public function deliver(Request $request, int $id): JsonResponse
    {
        $note = $request->validate(['note' => 'required|string'])['note'];

        return $this->run(fn () => $this->agents->deliver($request->user(), $id, $note));
    }

    public function diary(Request $request): JsonResponse
    {
        return response()->json($this->agents->searchDiary($request->validate(['q' => 'required|string|min:2'])['q']));
    }
}
