<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Habit;
use App\Models\HabitLog;
use App\Services\HabitService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class HabitController extends Controller
{
    public function __construct(private HabitService $habits) {}

    private function rules(bool $create): array
    {
        $r = $create ? 'required' : 'sometimes';

        return [
            'name' => [$r, 'string', 'max:120'], 'life_area_id' => 'sometimes|exists:life_areas,id',
            'minutes' => [$r, 'integer', 'min:5', 'max:720'], 'weekdays' => [$r, 'array', 'min:1'], 'weekdays.*' => 'integer|between:0,6',
            'start_time' => ['nullable', 'regex:/^([01]\d|2[0-3]):[0-5]\d$/'],
            'minimal_title' => 'nullable|string|max:120', 'minimal_minutes' => 'nullable|integer|min:1|max:720', 'active' => 'sometimes|boolean',
        ];
    }

    public function index(): JsonResponse
    {
        return response()->json(Habit::orderBy('id')->get()->map(fn ($h) => $this->habits->present($h)));
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate($this->rules(true));
        // Padrão: o tempo do hábito vai para a área "Eu".
        $data['life_area_id'] ??= \App\Models\LifeArea::where('slug', 'eu')->value('id') ?? \App\Models\LifeArea::query()->value('id');

        return response()->json($this->habits->present(Habit::create($data)), 201);
    }

    public function update(Request $request, Habit $habit): JsonResponse
    {
        $habit->update($request->validate($this->rules(false)));
        // Blocos de hoje em diante são refeitos a partir das regras novas.
        \App\Models\Block::where('habit_id', $habit->id)->whereDate('date', '>=', today())->delete();

        return response()->json($this->habits->present($habit));
    }

    public function destroy(Habit $habit): JsonResponse
    {
        \App\Models\Block::where('habit_id', $habit->id)->whereDate('date', '>=', today())->delete();
        $habit->delete();

        return response()->json(null, 204);
    }

    public function log(Request $request, Habit $habit): JsonResponse
    {
        $data = $request->validate(['date' => 'required|date', 'status' => 'required|in:done,minimal,skipped']);

        return response()->json(HabitLog::updateOrCreate(['habit_id' => $habit->id, 'date' => $data['date']], ['status' => $data['status']]));
    }

    public function week(Request $request): JsonResponse
    {
        $start = $request->query('start') ? $this->day($request->query('start')) : $this->day()->startOfWeek();

        return response()->json($this->habits->week($start));
    }
}
