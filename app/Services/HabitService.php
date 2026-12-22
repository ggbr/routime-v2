<?php

namespace App\Services;

use App\Models\Habit;
use App\Models\HabitLog;
use Illuminate\Support\Carbon;

class HabitService
{
    public function streak(Habit $habit): int
    {
        $logs = $habit->logs()->whereIn('status', ['done', 'minimal'])->pluck('date')->map(fn ($d) => $d->toDateString())->flip();
        $day = today();
        if (! isset($logs[$day->toDateString()])) {
            $day = $day->subDay(); // hoje ainda pode ser feito
        }
        $n = 0;
        for ($i = 0; $i < 400; $i++, $day = $day->subDay()) {
            if (! in_array($day->dayOfWeek, $habit->weekdays, true)) {
                continue;
            }
            if (! isset($logs[$day->toDateString()])) {
                break;
            }
            $n++;
        }

        return $n;
    }

    public function present(Habit $habit): array
    {
        return $habit->toArray() + ['streak' => $this->streak($habit)];
    }

    public function week(Carbon $start): array
    {
        $dates = collect(range(0, 6))->map(fn ($i) => $start->copy()->addDays($i));
        $logs = HabitLog::whereBetween('date', [$dates->first()->toDateString(), $dates->last()->toDateString()])->get()
            ->groupBy('habit_id');

        return Habit::where('active', true)->orderBy('id')->get()->map(function (Habit $h) use ($dates, $logs) {
            $byDate = ($logs[$h->id] ?? collect())->mapWithKeys(fn ($l) => [$l->date->toDateString() => $l->status]);

            return ['habit_id' => $h->id, 'name' => $h->name, 'days' => $dates->map(fn ($d) => [
                'date' => $d->toDateString(),
                'scheduled' => in_array($d->dayOfWeek, $h->weekdays, true),
                'status' => $byDate[$d->toDateString()] ?? null,
            ])->all()];
        })->all();
    }
}
