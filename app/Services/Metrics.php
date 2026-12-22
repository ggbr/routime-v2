<?php

namespace App\Services;

use App\Models\LifeArea;
use App\Models\Task;
use App\Models\TaskEvent;
use Illuminate\Support\Carbon;

class Metrics
{
    public function weekly(Carbon $start): array
    {
        $from = $start->copy()->startOfDay();
        $to = $start->copy()->addDays(6)->endOfDay();
        $done = Task::where('status', 'done')->whereBetween('completed_at', [$from, $to])->get()->groupBy('life_area_id');
        $returned = TaskEvent::where('type', 'returned')->whereBetween('created_at', [$from, $to])->with('task')->get()
            ->groupBy(fn ($e) => $e->task?->life_area_id);

        return LifeArea::where('archived', false)->orderBy('position')->get()->map(function (LifeArea $a) use ($done, $returned) {
            $d = $done[$a->id] ?? collect();
            $agent = $d->where('completed_by', 'agent');

            return ['life_area_id' => $a->id, 'name' => $a->name,
                'done_by_me' => $d->where('completed_by', 'me')->count(),
                'done_by_agent' => $agent->count(),
                'verify_minutes' => (int) $agent->sum('verify_minutes'),
                'returned' => ($returned[$a->id] ?? collect())->count()];
        })->all();
    }
}
