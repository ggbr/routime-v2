<?php

namespace App\Http\Controllers\Api;

use App\Enums\Assignee;
use App\Enums\BlockKind;
use App\Http\Controllers\Controller;
use App\Models\DayClosure;
use App\Models\DiaryPage;
use App\Models\Habit;
use App\Models\Task;
use App\Services\DayCloser;
use App\Services\Disruption;
use App\Services\Ledger;
use App\Services\Metrics;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;

class DayController extends Controller
{
    public function __construct(private Ledger $ledger) {}

    public function show(?string $date = null): JsonResponse
    {
        $day = $this->day($date);
        $balance = $this->ledger->balance($day);
        $blocks = $this->ledger->blocks($day);
        $tasks = Task::with('area')->whereDate('scheduled_for', $day)->orderBy('id')->get();

        $now = Carbon::now(config('routime.timezone'));
        $next = $blocks->where('kind', BlockKind::Verification)->whereNull('task_id')
            ->first(fn ($b) => ! $day->isSameDay($now) || $b->start_time >= $now->format('H:i'));
        $waiting = Task::with('area')->where('agent_stage', 'verify')->orderBy('stage_changed_at')->get();
        $cut = $now->copy()->subHours(config('routime.stale_delivery_hours'));

        return response()->json([
            'date' => $day->toDateString(),
            'closed' => (bool) DiaryPage::whereDate('date', $day)->whereNotNull('closed_at')->exists(),
            'balance' => $balance,
            'work' => $this->ledger->work($day),
            'tasks' => $tasks,
            'blocks' => $blocks,
            'verification' => ['next_block' => $next, 'waiting' => $waiting],
            'alerts' => $waiting->filter(fn ($t) => $t->stage_changed_at && $t->stage_changed_at->lt($cut))
                ->map(fn ($t) => ['type' => 'stale_delivery', 'task_id' => $t->id,
                    'message' => "«{$t->title}» espera verificação há mais de um dia."])->values(),
            'agent_minutes' => (int) $tasks->where('assignee', Assignee::Agent)->where('status.value', 'todo')->sum('estimate_minutes'),
            'suggest_minimal' => Habit::where('active', true)->whereNotNull('minimal_title')->get()
                ->filter(fn (Habit $h) => in_array($day->dayOfWeek, $h->weekdays, true) && $balance['free'] < 0)
                ->map(fn (Habit $h) => ['habit_id' => $h->id, 'minimal_title' => $h->minimal_title, 'minimal_minutes' => $h->minimal_minutes])->values(),
        ]);
    }

    public function balance(?string $date = null): JsonResponse
    {
        return response()->json($this->ledger->balance($this->day($date)));
    }

    private function disruptionRules(): array
    {
        return ['title' => 'required|string|max:200', 'life_area_id' => 'required|exists:life_areas,id', 'minutes' => 'required|integer|min:5|max:1440',
            'urgency' => 'sometimes|in:now,today,week', 'weight' => 'sometimes|in:high,medium,low'];
    }

    public function disruptionPreview(Request $request, Disruption $d, string $date): JsonResponse
    {
        $data = $request->validate($this->disruptionRules());

        return response()->json($d->preview($this->day($date), $data['minutes']));
    }

    public function disruption(Request $request, Disruption $d, string $date): JsonResponse
    {
        $data = $request->validate($this->disruptionRules() + ['yield' => 'sometimes|array', 'move_to' => 'nullable|date']);
        $day = $this->day($date);
        $task = $d->confirm($day, $data, $data['yield'] ?? [], isset($data['move_to']) ? $this->day($data['move_to']) : null);

        return response()->json(['task' => $task->load('area'), 'balance' => $this->ledger->balance($day)], 201);
    }

    public function close(Request $request, DayCloser $closer, string $date): JsonResponse
    {
        $data = $request->validate(['leftovers' => 'sometimes|array', 'leftovers.*.task_id' => 'required|exists:tasks,id',
            'leftovers.*.action' => 'required|in:tomorrow,week,drop']);

        return response()->json($closer->close($this->day($date), $data['leftovers'] ?? []));
    }

    public function closure(string $date): JsonResponse
    {
        return response()->json(DayClosure::whereDate('date', $date)->firstOrFail());
    }

    public function closures(Request $request, \App\Services\DiaryService $diary): JsonResponse
    {
        $rows = DayClosure::when($request->query('from'), fn ($q, $v) => $q->whereDate('date', '>=', $v))
            ->when($request->query('to'), fn ($q, $v) => $q->whereDate('date', '<=', $v))->orderByDesc('date')->get();

        return response()->json($rows->map(function (DayClosure $c) use ($diary) {
            $page = DiaryPage::whereDate('date', $c->date)->first();

            return ['date' => $c->date->toDateString(), 'closed_at' => $c->closed_at,
                'first_words' => $page ? $diary->firstWords($page) : null,
                'done_by_me' => $c->summary['done_by_me'] ?? 0, 'done_by_agent' => $c->summary['done_by_agent'] ?? 0,
                'tasks_done' => collect($c->snapshot['tasks_done'] ?? [])->pluck('title')->values()];
        }));
    }

    public function metrics(Request $request, Metrics $m): JsonResponse
    {
        $start = $request->query('start') ? $this->day($request->query('start')) : $this->day()->startOfWeek();

        return response()->json($m->weekly($start));
    }
}
