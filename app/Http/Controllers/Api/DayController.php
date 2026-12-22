<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Task;
use App\Services\Workload;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

class DayController extends Controller
{
    public function show(Request $request, Workload $workload, ?string $date = null): JsonResponse
    {
        $day = $date ? Carbon::parse($date) : today();

        return response()->json([
            'date' => $day->toDateString(),
            'workload' => $workload->forDay($day, $request->integer('capacity') ?: null),
            'tasks' => Task::with('area')->whereDate('scheduled_for', $day)->orderBy('priority')->orderBy('id')->get(),
        ]);
    }

    /** Quantas tarefas cada executor (eu ou agente) concluiu, por área da vida. */
    public function metrics(Request $request): JsonResponse
    {
        $rows = Task::query()
            ->join('life_areas', 'life_areas.id', '=', 'tasks.life_area_id')
            ->where('tasks.status', 'done')
            ->when($request->query('from'), fn ($q, $v) => $q->whereDate('tasks.completed_at', '>=', $v))
            ->when($request->query('to'), fn ($q, $v) => $q->whereDate('tasks.completed_at', '<=', $v))
            ->groupBy('life_areas.slug', 'life_areas.name', 'tasks.completed_by')
            ->select('life_areas.slug', 'life_areas.name', 'tasks.completed_by', DB::raw('count(*) as total'))
            ->get();

        return response()->json($rows);
    }
}
