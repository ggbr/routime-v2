<?php

namespace App\Http\Controllers\Api;

use App\Enums\BlockKind;
use App\Http\Controllers\Controller;
use App\Models\Block;
use App\Services\Ledger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class BlockController extends Controller
{
    public function __construct(private Ledger $ledger) {}

    private function check(string $date, int $minutes, ?int $ignore = null): ?JsonResponse
    {
        $reserved = (int) Block::whereDate('date', $date)->when($ignore, fn ($q) => $q->where('id', '!=', $ignore))->sum('minutes');
        if ($reserved + $minutes > Ledger::TOTAL) {
            return response()->json(['message' => 'O bloco passaria das 24h do dia.'], 422);
        }

        return null;
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'date' => 'required|date', 'start_time' => ['nullable', 'regex:/^([01]\d|2[0-3]):[0-5]\d$/'],
            'minutes' => 'required|integer|min:5|max:1440', 'life_area_id' => 'required|exists:life_areas,id',
            'kind' => ['sometimes', Rule::enum(BlockKind::class)], 'title' => 'required|string|max:200',
            'task_id' => 'nullable|exists:tasks,id', 'fixed' => 'sometimes|boolean',
        ]);
        $this->ledger->ensureDay($this->day($data['date']));
        if ($err = $this->check($data['date'], $data['minutes'])) {
            return $err;
        }

        return response()->json(Block::create($data), 201);
    }

    public function update(Request $request, Block $block): JsonResponse
    {
        $data = $request->validate([
            'date' => 'sometimes|date', 'start_time' => ['nullable', 'regex:/^([01]\d|2[0-3]):[0-5]\d$/'],
            'minutes' => 'sometimes|integer|min:5|max:1440', 'life_area_id' => 'sometimes|exists:life_areas,id',
            'title' => 'sometimes|string|max:200', 'fixed' => 'sometimes|boolean',
        ]);
        if ($err = $this->check($data['date'] ?? $block->date->toDateString(), $data['minutes'] ?? $block->minutes, $block->id)) {
            return $err;
        }
        $block->update($data);

        return response()->json($block);
    }

    public function destroy(Block $block): JsonResponse
    {
        $block->delete();

        return response()->json(null, 204);
    }
}
