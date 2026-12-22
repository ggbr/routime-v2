<?php

namespace App\Services;

use App\Enums\Assignee;
use App\Enums\TaskStatus;
use App\Models\DayClosure;
use App\Models\Task;
use Illuminate\Support\Carbon;

/** Fechar o dia: guarda diário, tarefas feitas e para onde foi o saldo, e destina o que ficou aberto. */
class DayCloser
{
    public function __construct(private Ledger $ledger, private DiaryService $diary) {}

    public function close(Carbon $day, array $leftovers): DayClosure
    {
        $date = $day->toDateString();
        $actions = collect($leftovers)->keyBy('task_id');
        foreach (Task::whereDate('scheduled_for', $date)->where('status', TaskStatus::Todo->value)->get() as $task) {
            $action = $actions[$task->id]['action'] ?? 'tomorrow';
            match ($action) {
                'week' => $task->update(['scheduled_for' => null, 'urgency' => 'week']),
                'drop' => $task->update(['scheduled_for' => null]),
                default => $task->update(['scheduled_for' => $day->copy()->addDay()->toDateString()]),
            };
            $this->ledger->syncTask($task->fresh());
        }

        $done = Task::with('area')->where('status', TaskStatus::Done->value)
            ->whereBetween('completed_at', [$day->copy()->startOfDay(), $day->copy()->endOfDay()])->get();
        $page = $this->diary->page($day);
        $page->update(['closed_at' => now()]);
        $diary = $this->diary->present($page->fresh());
        $balance = $this->ledger->balance($day);

        return DayClosure::updateOrCreate(['date' => $date], [
            'closed_at' => now(),
            'summary' => [
                'done_by_me' => $done->where('completed_by', Assignee::Me->value)->count(),
                'done_by_agent' => $done->where('completed_by', Assignee::Agent->value)->count(),
                'minutes_by_area' => $balance['by_area'],
            ],
            'snapshot' => [
                'tasks_done' => $done->map(fn (Task $t) => ['id' => $t->id, 'title' => $t->title, 'area' => $t->area?->name,
                    'completed_by' => $t->completed_by, 'completed_by_name' => $t->completed_by_name])->values()->all(),
                'diary_blocks' => $diary['blocks'],
                'balance' => $balance,
            ],
        ]);
    }
}
