<?php

namespace App\Services;

use App\Models\DiaryBlock;
use App\Models\DiaryPage;
use App\Models\Task;
use Illuminate\Support\Carbon;

class DiaryService
{
    public function page(Carbon|string $date): DiaryPage
    {
        return DiaryPage::firstOrCreate(['date' => Carbon::parse($date)->toDateString()]);
    }

    public function present(DiaryPage $page): array
    {
        return [
            'date' => $page->date->toDateString(),
            'closed_at' => $page->closed_at,
            'blocks' => $page->blocks()->get()->map(fn (DiaryBlock $b) => $this->block($b))->all(),
        ];
    }

    /** Primeiras palavras do que foi escrito no dia (ignora blocos de tarefa). */
    public function firstWords(DiaryPage $page, int $max = 120): ?string
    {
        $text = $page->blocks()->whereIn('type', ['text', 'heading', 'quote', 'todo'])->whereNotNull('content')->where('content', '!=', '')->value('content');

        return $text === null ? null : mb_strimwidth($text, 0, $max, '…');
    }

    public function block(DiaryBlock $b): array
    {
        return ['id' => $b->id, 'position' => $b->position, 'type' => $b->type, 'content' => $b->content,
            'checked' => $b->checked, 'task_id' => $b->task_id];
    }

    public function add(DiaryPage $page, string $type, ?string $content, ?int $position = null, ?int $taskId = null): DiaryBlock
    {
        $position ??= (int) $page->blocks()->max('position') + 1;

        return $page->blocks()->create(['type' => $type, 'content' => $content, 'position' => $position, 'task_id' => $taskId]);
    }

    /** Tarefa concluída entra no diário do dia, com a hora. */
    public function taskDone(Task $task): void
    {
        $when = ($task->completed_at ?? now())->timezone(config('routime.timezone'));
        $page = $this->page($when->toDateString());
        $who = $task->completed_by === 'agent' ? ' (agente'.($task->completed_by_name ? ' '.$task->completed_by_name : '').')' : '';
        if ($page->blocks()->where('task_id', $task->id)->exists()) {
            return;
        }
        $this->add($page, 'task', $when->format('H:i').' · '.$task->title.$who, null, $task->id);
    }

    public function search(string $q, ?string $from = null, ?string $to = null): array
    {
        return DiaryBlock::query()->join('diary_pages', 'diary_pages.id', '=', 'diary_blocks.diary_page_id')
            ->where('diary_blocks.content', 'like', '%'.addcslashes($q, '%_').'%')
            ->when($from, fn ($qq) => $qq->where('diary_pages.date', '>=', $from))
            ->when($to, fn ($qq) => $qq->where('diary_pages.date', '<=', $to))
            ->orderByDesc('diary_pages.date')->limit(50)
            ->get(['diary_pages.date', 'diary_blocks.id', 'diary_blocks.content'])
            ->map(fn ($r) => ['date' => substr((string) $r->date, 0, 10), 'block_id' => $r->id, 'snippet' => mb_substr((string) $r->content, 0, 160)])
            ->all();
    }

    /** Nota de um dia parecido: mesmo dia da semana, o mais recente com texto. */
    public function similar(Carbon $day): ?array
    {
        $page = DiaryPage::where('date', '<', $day->toDateString())->orderByDesc('date')->get()
            ->first(fn (DiaryPage $p) => $p->date->dayOfWeek === $day->dayOfWeek
                && $p->blocks()->whereIn('type', ['text', 'quote', 'heading'])->whereNotNull('content')->where('content', '!=', '')->exists());

        if (! $page) {
            return null;
        }
        $names = ['domingo', 'segunda', 'terça', 'quarta', 'quinta', 'sexta', 'sábado'];
        $excerpt = $this->firstWords($page);

        return ['date' => $page->date->toDateString(), 'reason' => 'Mesmo dia da semana ('.$names[$day->dayOfWeek].'), mais recente com anotações.',
            'excerpt' => $excerpt] + $this->present($page);
    }
}
