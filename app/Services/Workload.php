<?php

namespace App\Services;

use App\Models\Task;
use Illuminate\Support\Carbon;

class Workload
{
    public const DEFAULT_CAPACITY_MINUTES = 360;

    /** @return array{capacity:int, planned:int, mine:int, review:int, remaining:int, ratio:float, status:string} */
    public function forDay(Carbon $day, ?int $capacity = null): array
    {
        $capacity ??= self::DEFAULT_CAPACITY_MINUTES;
        $tasks = Task::whereDate('scheduled_for', $day)->get();

        $mine = $tasks->where('assignee.value', 'me')->sum->workloadMinutes();
        $review = $tasks->where('assignee.value', 'agent')->sum->workloadMinutes();
        $planned = $mine + $review;
        $ratio = $capacity > 0 ? round($planned / $capacity, 2) : 0.0;

        return [
            'capacity' => $capacity,
            'planned' => $planned,
            'mine' => $mine,
            'review' => $review,
            'remaining' => max(0, $capacity - $planned),
            'ratio' => $ratio,
            'status' => $ratio > 1 ? 'over' : ($ratio >= 0.85 ? 'tight' : 'ok'),
        ];
    }
}
