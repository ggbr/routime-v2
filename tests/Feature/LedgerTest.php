<?php

namespace Tests\Feature;

class LedgerTest extends RoutimeTestCase
{
    public function test_day_starts_with_sleep_and_verification_blocks_and_tasks_come_out_of_the_balance(): void
    {
        $b = $this->getJson('/api/balance/'.$this->today())->assertOk()->json();
        $this->assertSame(1440, $b['total']);
        $this->assertSame(540, $b['reserved']); // sono 480 + 2 verificações de 30
        $t = $this->task();
        $this->assertSame([], $t['checklist']);
        $b = $this->getJson('/api/balance/'.$this->today())->json();
        $this->assertSame(1440 - 600, $b['free']);
        $this->assertSame(0, end($b['statement'])['balance_after'] - $b['free']);
    }

    public function test_agent_execution_stays_out_of_the_balance_and_only_briefing_counts(): void
    {
        $t = $this->task(['title' => 'Delegada']);
        $this->postJson("/api/tasks/{$t['id']}/delegate", ['briefing' => 'Faça X', 'estimate_minutes' => 40])->assertOk();
        $day = $this->getJson('/api/day/'.$this->today())->json();
        $this->assertSame(540 + 5, $day['balance']['reserved']);
        $this->assertSame(40, $day['agent_minutes']);
    }

    public function test_manual_block_cannot_pass_24h(): void
    {
        $this->postJson('/api/blocks', ['date' => $this->today(), 'minutes' => 1000, 'life_area_id' => $this->area()])->assertStatus(422);
        $this->postJson('/api/blocks', ['date' => $this->today(), 'minutes' => 120, 'life_area_id' => $this->area('eu'), 'title' => 'Leitura', 'kind' => 'other'])->assertCreated();
    }

    public function test_habit_reserves_hours_on_chosen_weekdays_and_logs_streak(): void
    {
        $dow = now(config('routime.timezone'))->dayOfWeek;
        $h = $this->postJson('/api/habits', ['name' => 'Correr', 'minutes' => 60, 'weekdays' => [$dow], 'minimal_title' => 'Caminhar 10 min', 'minimal_minutes' => 10])
            ->assertCreated()->json();
        $this->assertSame($this->area('eu'), $h['life_area_id']);
        $this->assertSame(1440 - 600, $this->getJson('/api/balance/'.$this->today())->json('free'));
        $this->postJson("/api/habits/{$h['id']}/log", ['date' => $this->today(), 'status' => 'done'])->assertOk();
        $this->assertSame(1, $this->getJson('/api/habits')->json('0.streak'));
        $this->assertCount(7, $this->getJson('/api/habits/week')->json('0.days'));
    }

    public function test_areas_can_be_renamed_and_merged_without_losing_history(): void
    {
        $t = $this->task();
        $this->postJson('/api/life-areas/'.$this->area('core').'/merge', ['into' => $this->area('persona')])->assertOk();
        $this->assertSame($this->area('persona'), $this->getJson('/api/tasks/'.$t['id'])->json('life_area_id'));
    }
}
