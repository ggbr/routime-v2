<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Block;
use App\Models\Task;
use App\Services\DaySettings;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class SettingsController extends Controller
{
    public function __construct(private DaySettings $settings) {}

    public function show(): JsonResponse
    {
        return response()->json($this->settings->get());
    }

    public function update(Request $request): JsonResponse
    {
        $time = ['regex:/^([01]\d|2[0-3]):[0-5]\d$/'];
        $data = $request->validate([
            'sleep_start' => ['sometimes', ...$time], 'sleep_minutes' => 'sometimes|integer|min:0|max:960',
            'work_limit_minutes' => 'sometimes|integer|min:30|max:1440',
            'verification_slots' => 'sometimes|array|max:6', 'verification_slots.*' => $time,
            'verification_minutes' => 'sometimes|integer|min:5|max:240',
        ]);
        $new = $this->settings->update($data);
        // Dias de hoje em diante passam a usar os valores novos; blocos fixos gerados são refeitos.
        Block::whereDate('date', '>=', today())->where('fixed', true)->whereIn('kind', ['sleep', 'verification'])->whereNull('task_id')->delete();

        return response()->json($new);
    }

    /** Frutos da semana: entregas concluídas por papel, para a árvore. */
    public function fruits(Request $request): JsonResponse
    {
        $start = $request->query('start') ? $this->day($request->query('start')) : $this->day()->startOfWeek();
        $done = Task::with('area')->where('status', 'done')
            ->whereBetween('completed_at', [$start->copy(), $start->copy()->addDays(6)->endOfDay()])->orderBy('completed_at')->get()
            ->groupBy('life_area_id');

        return response()->json(['start' => $start->toDateString(), 'end' => $start->copy()->addDays(6)->toDateString(),
            'total' => $done->flatten()->count(),
            'areas' => $done->map(fn ($g) => [
                'life_area_id' => $g->first()->life_area_id, 'name' => $g->first()->area?->name, 'color' => $g->first()->area?->color,
                'delivered' => $g->count(),
                'items' => $g->map(fn ($t) => ['task_id' => $t->id, 'title' => $t->title, 'completed_by' => $t->completed_by,
                    'completed_at' => $t->completed_at])->values(),
            ])->values()]);
    }
}
