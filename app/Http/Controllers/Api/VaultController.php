<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\VaultEntry;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class VaultController extends Controller
{
    public function index(): JsonResponse
    {
        return response()->json(VaultEntry::orderBy('title')->get());
    }

    public function store(Request $request): JsonResponse
    {
        $d = $request->validate(['title' => 'required|string|max:120', 'username' => 'nullable|string|max:200', 'url' => 'nullable|string|max:500',
            'notes' => 'nullable|string', 'secret' => 'required|string']);

        return response()->json(VaultEntry::create($d), 201);
    }

    public function update(Request $request, VaultEntry $vault): JsonResponse
    {
        $vault->update($request->validate(['title' => 'sometimes|string|max:120', 'username' => 'nullable|string|max:200', 'url' => 'nullable|string|max:500',
            'notes' => 'nullable|string', 'secret' => 'sometimes|string']));

        return response()->json($vault);
    }

    public function reveal(VaultEntry $vault): JsonResponse
    {
        return response()->json(['secret' => $vault->secret]);
    }

    public function destroy(VaultEntry $vault): JsonResponse
    {
        $vault->delete();

        return response()->json(null, 204);
    }
}
