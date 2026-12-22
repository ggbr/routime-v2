<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\LifeArea;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class LifeAreaController extends Controller
{
    public function index(): JsonResponse
    {
        return response()->json(LifeArea::orderBy('position')->get());
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'max:80'],
            'color' => ['nullable', 'string', 'max:9'],
        ]);
        $area = LifeArea::create($data + [
            'slug' => Str::slug($data['name']),
            'position' => (int) LifeArea::max('position') + 1,
        ]);

        return response()->json($area, 201);
    }

    public function update(Request $request, LifeArea $lifeArea): JsonResponse
    {
        $lifeArea->update($request->validate([
            'name' => ['sometimes', 'string', 'max:80'],
            'color' => ['sometimes', 'string', 'max:9'],
            'position' => ['sometimes', 'integer', 'min:0'],
        ]));

        return response()->json($lifeArea);
    }

    public function destroy(LifeArea $lifeArea): JsonResponse
    {
        $lifeArea->delete();

        return response()->json(null, 204);
    }
}
