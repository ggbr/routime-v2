<?php

namespace Tests\Feature;

use App\Models\LifeArea;
use App\Models\User;
use Database\Seeders\DatabaseSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

abstract class RoutimeTestCase extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->seed(DatabaseSeeder::class);
        Sanctum::actingAs(User::first(), ['*']);
    }

    protected function area(string $slug = 'core'): int
    {
        return LifeArea::where('slug', $slug)->value('id');
    }

    protected function today(): string
    {
        return now(config('routime.timezone'))->toDateString();
    }

    protected function task(array $over = []): array
    {
        return $this->postJson('/api/tasks', $over + ['life_area_id' => $this->area(), 'title' => 'Tarefa', 'estimate_minutes' => 60, 'scheduled_for' => $this->today()])
            ->assertCreated()->json();
    }
}
