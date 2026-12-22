<?php

namespace App\Services;

use App\Enums\Assignee;
use App\Enums\BlockKind;
use App\Enums\TaskStatus;
use App\Enums\Urgency;
use App\Enums\Weight;
use App\Models\Block;
use App\Models\Task;
use Illuminate\Support\Carbon;

/** Imprevisto: mostra quanto o dia estoura e o que pode ceder, do menor peso ao maior. Nada muda sem confirmação. */
class Disruption
{
    public function __construct(private Ledger $ledger) {}

    public function preview(Carbon $day, int $minutes): array
    {
        $balance = $this->ledger->balance($day);
        $overflow = max(0, $minutes - $balance['free']);

        $tasks = Task::whereDate('scheduled_for', $day)->where('status', TaskStatus::Todo->value)
            ->where('assignee', Assignee::Me->value)->where('fixed', false)->get()
            ->map(fn (Task $t) => ['task_id' => $t->id, 'block_id' => null, 'title' => $t->title, 'weight' => $t->weight->value,
                'minutes' => $t->estimate_minutes, '_k' => [$t->weight->rank(), $t->urgency->rank() * -1]]);
        $blocks = Block::whereDate('date', $day)->where('fixed', false)->where('kind', BlockKind::Habit->value)->get()
            ->map(fn (Block $b) => ['task_id' => null, 'block_id' => $b->id, 'title' => $b->title, 'weight' => Weight::Medium->value,
                'minutes' => $b->minutes, '_k' => [Weight::Medium->rank(), 0]]);

        $candidates = $tasks->concat($blocks)->sort(fn ($a, $b) => $a['_k'] <=> $b['_k'])->values();

        // Sugestão mínima: cede do menor peso para o maior até cobrir o estouro.
        $acc = 0;
        $suggested = [];
        foreach ($candidates as $c) {
            if ($acc >= $overflow) {
                break;
            }
            $acc += $c['minutes'];
            $suggested[] = $c['task_id'] ? ['task_id' => $c['task_id']] : ['block_id' => $c['block_id']];
        }

        return [
            'free_before' => $balance['free'],
            'overflow_minutes' => $overflow,
            'candidates' => $candidates->map(fn ($c) => collect($c)->except('_k')->all())->all(),
            'suggested' => $overflow > 0 ? $suggested : [],
        ];
    }

    public function confirm(Carbon $day, array $data, array $yield, ?Carbon $moveTo = null): Task
    {
        $moveTo ??= $day->copy()->addDay();
        foreach ($yield as $y) {
            if (! empty($y['task_id']) && $t = Task::find($y['task_id'])) {
                $t->update(['scheduled_for' => $moveTo->toDateString()]);
                $this->ledger->syncTask($t);
            } elseif (! empty($y['block_id']) && $b = Block::find($y['block_id'])) {
                $b->update(['date' => $moveTo->toDateString()]);
            }
        }
        $task = Task::create([
            'life_area_id' => $data['life_area_id'], 'title' => $data['title'], 'estimate_minutes' => $data['minutes'],
            'urgency' => $data['urgency'] ?? Urgency::Now->value, 'weight' => $data['weight'] ?? Weight::High->value,
            'scheduled_for' => $day->toDateString(),
        ]);
        $task->events()->create(['type' => 'created', 'actor' => 'me', 'note' => 'Imprevisto']);
        $this->ledger->syncTask($task);

        return $task;
    }
}
