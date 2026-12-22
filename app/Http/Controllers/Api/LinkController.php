<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Link;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class LinkController extends Controller
{
    public function index(): JsonResponse
    {
        return response()->json(Link::orderBy('position')->orderBy('id')->get());
    }

    public function store(Request $request): JsonResponse
    {
        return response()->json(Link::create($request->validate(['title' => 'required|string|max:120', 'url' => 'required|string|max:500',
            'group' => 'nullable|string|max:80', 'position' => 'sometimes|integer|min:0'])), 201);
    }

    public function update(Request $request, Link $link): JsonResponse
    {
        $link->update($request->validate(['title' => 'sometimes|string|max:120', 'url' => 'sometimes|string|max:500',
            'group' => 'nullable|string|max:80', 'position' => 'sometimes|integer|min:0']));

        return response()->json($link);
    }

    public function destroy(Link $link): JsonResponse
    {
        $link->delete();

        return response()->json(null, 204);
    }
}
