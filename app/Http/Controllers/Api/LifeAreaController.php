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
        $data = $request->validate(['name' => 'required|string|max:80', 'color' => 'nullable|string|max:9']);
        $slug = Str::slug($data['name']);
        $area = LifeArea::create(array_filter($data) + [
            'slug' => LifeArea::where('slug', $slug)->exists() ? $slug.'-'.Str::lower(Str::random(4)) : $slug,
            'position' => (int) LifeArea::max('position') + 1,
        ]);

        return response()->json($area, 201);
    }

    public function update(Request $request, LifeArea $lifeArea): JsonResponse
    {
        $lifeArea->update($request->validate([
            'name' => 'sometimes|string|max:80', 'color' => 'sometimes|string|max:9',
            'position' => 'sometimes|integer|min:0', 'archived' => 'sometimes|boolean',
        ]));

        return response()->json($lifeArea);
    }

    /** Junta uma área em outra sem perder histórico: tarefas, hábitos e blocos passam para a área de destino. */
    public function merge(Request $request, LifeArea $lifeArea): JsonResponse
    {
        $into = LifeArea::findOrFail($request->validate(['into' => 'required|exists:life_areas,id'])['into']);
        \DB::transaction(function () use ($lifeArea, $into) {
            foreach (['tasks', 'habits', 'blocks'] as $table) {
                \DB::table($table)->where('life_area_id', $lifeArea->id)->update(['life_area_id' => $into->id]);
            }
            $lifeArea->update(['archived' => true]);
        });

        return response()->json($into);
    }

    public function destroy(LifeArea $lifeArea): JsonResponse
    {
        $lifeArea->delete();

        return response()->json(null, 204);
    }
}
