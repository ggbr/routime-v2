<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\DiaryBlock;
use App\Services\DiaryService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DiaryController extends Controller
{
    public function __construct(private DiaryService $diary) {}

    public function show(string $date): JsonResponse
    {
        return response()->json($this->diary->present($this->diary->page($this->day($date))));
    }

    public function addBlock(Request $request, string $date): JsonResponse
    {
        $d = $request->validate(['type' => 'required|in:text,heading,todo,quote,task', 'content' => 'nullable|string', 'position' => 'nullable|integer|min:0']);
        $block = $this->diary->add($this->diary->page($this->day($date)), $d['type'], $d['content'] ?? null, $d['position'] ?? null);

        return response()->json($this->diary->block($block), 201);
    }

    public function updateBlock(Request $request, DiaryBlock $block): JsonResponse
    {
        $block->update($request->validate(['type' => 'sometimes|in:text,heading,todo,quote,task', 'content' => 'nullable|string', 'checked' => 'sometimes|boolean', 'position' => 'sometimes|integer|min:0']));

        return response()->json($this->diary->block($block));
    }

    public function deleteBlock(DiaryBlock $block): JsonResponse
    {
        $block->delete();

        return response()->json(null, 204);
    }

    public function reorder(Request $request, string $date): JsonResponse
    {
        $ids = $request->validate(['ids' => 'required|array', 'ids.*' => 'integer'])['ids'];
        $page = $this->diary->page($this->day($date));
        foreach ($ids as $i => $id) {
            $page->blocks()->where('id', $id)->update(['position' => $i + 1]);
        }

        return response()->json($this->diary->present($page->fresh()));
    }

    public function search(Request $request): JsonResponse
    {
        $q = $request->validate(['q' => 'required|string|min:2', 'from' => 'nullable|date', 'to' => 'nullable|date'])['q'];

        return response()->json($this->diary->search($q, $request->query('from'), $request->query('to')));
    }

    public function similar(string $date): JsonResponse
    {
        return response()->json($this->diary->similar($this->day($date)));
    }
}
