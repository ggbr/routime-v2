<?php

namespace Tests\Feature;

use App\Models\LifeArea;
use App\Models\Task;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class TaskWorkflowTest extends TestCase
{
    use RefreshDatabase;

    private LifeArea $area;

    protected function setUp(): void
    {
        parent::setUp();
        $this->area = LifeArea::create(['name' => 'Core', 'slug' => 'core']);
    }

    public function test_agent_task_weighs_only_review_in_day_workload(): void
    {
        Sanctum::actingAs(User::factory()->create());
        $day = today()->toDateString();
        Task::create(['life_area_id' => $this->area->id, 'title' => 'A', 'estimate_minutes' => 60, 'scheduled_for' => $day]);
        $t = Task::create(['life_area_id' => $this->area->id, 'title' => 'B', 'estimate_minutes' => 60, 'scheduled_for' => $day]);
        $this->postJson("/api/tasks/{$t->id}/delegate")->assertOk();

        $w = $this->getJson('/api/day')->assertOk()->json('workload');
        $this->assertSame(60, $w['mine']);
        $this->assertSame(10, $w['review']);
        $this->assertSame(70, $w['planned']);
    }

    public function test_only_user_approves_and_executor_is_recorded(): void
    {
        Sanctum::actingAs(User::factory()->create());
        $t = Task::create(['life_area_id' => $this->area->id, 'title' => 'B', 'estimate_minutes' => 40]);
        $this->postJson("/api/tasks/{$t->id}/delegate");
        $this->postJson("/api/tasks/{$t->id}/stage", ['stage' => 'running', 'actor_name' => 'claude'])->assertOk();
        $this->postJson("/api/tasks/{$t->id}/stage", ['stage' => 'review'])->assertOk();
        $this->postJson("/api/tasks/{$t->id}/stage", ['stage' => 'done'])->assertStatus(422);
        $this->postJson("/api/tasks/{$t->id}/stage", ['stage' => 'done', 'actor' => 'me'])->assertOk();

        $t->refresh();
        $this->assertSame('agent', $t->completed_by);
        $this->assertSame('claude', $t->completed_by_name);
        $m = $this->getJson('/api/metrics/executions')->json();
        $this->assertSame('agent', $m[0]['completed_by']);
        $this->assertSame(1, $m[0]['total']);
    }

    public function test_requires_authentication(): void
    {
        $this->getJson('/api/tasks')->assertUnauthorized();
    }
}
