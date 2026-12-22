<?php

namespace App\Services;

use App\Enums\Assignee;
use App\Enums\BlockKind;
use App\Models\Block;
use App\Models\Habit;
use App\Models\LifeArea;
use App\Models\Task;
use Illuminate\Support\Carbon;

/** Saldo de 24h: gera blocos fixos do dia, mantém os blocos das tarefas e calcula o extrato. */
class Ledger
{
    public const TOTAL = 1440;

    public function __construct(private DaySettings $settings) {}

    public function ensureDay(Carbon $day): void
    {
        $cfg = $this->settings->get();
        $date = $day->toDateString();
                $sono = LifeArea::where('slug', 'sono')->first();
        if (! Block::where('date', $date)->where('kind', BlockKind::Sleep)->exists()) {
            Block::create(['date' => $date, 'start_time' => $cfg['sleep_start'], 'minutes' => $cfg['sleep_minutes'],
                'life_area_id' => $sono?->id, 'kind' => BlockKind::Sleep, 'title' => 'Sono', 'fixed' => true]);
        }
        foreach ($cfg['verification_slots'] as $slot) {
            Block::firstOrCreate(
                ['date' => $date, 'kind' => BlockKind::Verification, 'start_time' => $slot, 'task_id' => null],
                ['minutes' => $cfg['verification_minutes'], 'title' => 'Bloco de verificação', 'fixed' => true],
            );
        }
        $weekday = $day->dayOfWeek;
        Habit::where('active', true)->get()->filter(fn (Habit $h) => in_array($weekday, $h->weekdays, true))
            ->each(fn (Habit $h) => Block::firstOrCreate(
                ['date' => $date, 'habit_id' => $h->id],
                ['start_time' => $h->start_time, 'minutes' => $h->minutes, 'life_area_id' => $h->life_area_id,
                    'kind' => BlockKind::Habit, 'title' => $h->name, 'fixed' => false],
            ));
    }

    /** Refaz os blocos de tarefa/briefing. A execução do agente nunca entra no saldo. */
    public function syncTask(Task $task): void
    {
        Block::where('task_id', $task->id)->whereIn('kind', [BlockKind::Task->value, BlockKind::Briefing->value])->delete();
        if (! $task->scheduled_for) {
            return;
        }
        $date = $task->scheduled_for->toDateString();
        if ($task->assignee === Assignee::Me) {
            Block::create(['date' => $date, 'start_time' => $task->starts_at, 'minutes' => $task->estimate_minutes,
                'life_area_id' => $task->life_area_id, 'kind' => BlockKind::Task, 'title' => $task->title,
                'task_id' => $task->id, 'fixed' => $task->fixed]);
        } elseif ($task->agent_stage?->value !== 'to_delegate' || $task->briefing) {
            Block::create(['date' => $date, 'start_time' => $task->starts_at, 'minutes' => $task->briefing_minutes,
                'life_area_id' => $task->life_area_id, 'kind' => BlockKind::Briefing, 'title' => 'Briefing: '.$task->title,
                'task_id' => $task->id, 'fixed' => $task->fixed]);
        }
    }

    public function balance(Carbon $day): array
    {
        $this->ensureDay($day);
        $blocks = Block::where('date', $day->toDateString())->get()
            ->sortBy(fn (Block $b) => ($b->start_time ?? '99:99').sprintf('%08d', $b->id))->values();
        $areas = LifeArea::pluck('name', 'id');
        $reserved = (int) $blocks->sum('minutes');

        $by = $blocks->groupBy(fn (Block $b) => $b->life_area_id ?? 0)->map(fn ($g, $id) => [
            'life_area_id' => $id ?: null,
            'name' => $id ? ($areas[$id] ?? '—') : 'Verificação',
            'minutes' => (int) $g->sum('minutes'),
        ])->values()->all();

        $running = self::TOTAL;
        $statement = $blocks->map(function (Block $b) use (&$running) {
            $running -= $b->minutes;

            return ['block_id' => $b->id, 'start_time' => $b->start_time, 'minutes' => $b->minutes, 'title' => $b->title,
                'kind' => $b->kind->value, 'life_area_id' => $b->life_area_id, 'balance_after' => $running];
        })->all();

        return ['date' => $day->toDateString(), 'total' => self::TOTAL, 'reserved' => $reserved,
            'free' => self::TOTAL - $reserved, 'by_area' => $by, 'statement' => $statement];
    }

    /** Minutos de trabalho do dia (tarefas, briefings e verificações) contra o limite configurado. */
    public function work(Carbon $day): array
    {
        $this->ensureDay($day);
        $planned = (int) Block::whereDate('date', $day)->whereIn('kind', ['task', 'briefing', 'verification'])->sum('minutes');
        $limit = $this->settings->get()['work_limit_minutes'];

        return ['limit_minutes' => $limit, 'planned_minutes' => $planned, 'over_minutes' => max(0, $planned - $limit)];
    }

    public function blocks(Carbon $day)
    {
        $this->ensureDay($day);

        return Block::where('date', $day->toDateString())->get()
            ->sortBy(fn (Block $b) => ($b->start_time ?? '99:99').sprintf('%08d', $b->id))->values();
    }
}
