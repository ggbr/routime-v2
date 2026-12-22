<?php

namespace Tests\Feature;

class DayFlowTest extends RoutimeTestCase
{
    public function test_disruption_previews_overflow_and_candidates_by_weight_and_protects_fixed(): void
    {
        $this->task(['title' => 'Baixa', 'weight' => 'low', 'estimate_minutes' => 120]);
        $this->task(['title' => 'Alta', 'weight' => 'high', 'estimate_minutes' => 120]);
        $this->task(['title' => 'Fixa', 'weight' => 'low', 'fixed' => true, 'estimate_minutes' => 120]);
        $this->postJson('/api/blocks', ['date' => $this->today(), 'minutes' => 480, 'life_area_id' => $this->area('eu'), 'title' => 'Enchimento']);
        $free = $this->getJson('/api/balance/'.$this->today())->json('free');

        $p = $this->postJson('/api/day/'.$this->today().'/disruption/preview', ['title' => 'Urgência', 'life_area_id' => $this->area('persona'), 'minutes' => $free + 60])
            ->assertOk()->json();
        $this->assertSame(60, $p['overflow_minutes']);
        $this->assertSame(['Baixa', 'Alta'], collect($p['candidates'])->pluck('title')->all());
        $this->assertCount(1, $p['suggested']);

        // Preview não muda nada.
        $this->assertSame($free, $this->getJson('/api/balance/'.$this->today())->json('free'));

        $tomorrow = now(config('routime.timezone'))->addDay()->toDateString();
        $r = $this->postJson('/api/day/'.$this->today().'/disruption', ['title' => 'Urgência', 'life_area_id' => $this->area('persona'), 'minutes' => $free + 60,
            'urgency' => 'now', 'weight' => 'high', 'yield' => $p['suggested']])->assertCreated()->json();
        $this->assertSame(60, $r['balance']['free']);
        $this->assertSame('Baixa', collect($this->getJson('/api/tasks?date='.$tomorrow)->json())->first()['title']);
    }

    public function test_diary_blocks_search_similar_and_close_day_snapshot(): void
    {
        $t = $this->task(['title' => 'Entrega do relatório']);
        $this->postJson('/api/diary/'.$this->today().'/blocks', ['type' => 'text', 'content' => 'Reunião foi produtiva'])->assertCreated();
        $this->postJson('/api/diary/'.$this->today().'/blocks', ['type' => 'heading', 'content' => 'Resumo'])->assertCreated();
        $this->postJson("/api/tasks/{$t['id']}/complete");
        $left = $this->task(['title' => 'Sobrou']);
        $this->assertSame('Reunião foi produtiva', $this->getJson('/api/diary/search?q=produtiva')->json('0.snippet'));

        $c = $this->postJson('/api/day/'.$this->today().'/close', ['leftovers' => [['task_id' => $left['id'], 'action' => 'week']]])->assertOk()->json();
        $this->assertSame(1, $c['summary']['done_by_me']);
        $this->assertSame('Entrega do relatório', $c['snapshot']['tasks_done'][0]['title']);
        $this->assertCount(3, $c['snapshot']['diary_blocks']);
        $this->assertNull($this->getJson('/api/tasks/'.$left['id'])->json('scheduled_for'));
        $this->assertTrue($this->getJson('/api/day/'.$this->today())->json('closed'));
        $this->getJson('/api/closures/'.$this->today())->assertOk();
    }

    public function test_links_and_vault_keep_secret_encrypted_and_hidden(): void
    {
        $this->postJson('/api/links', ['title' => 'GitHub', 'url' => 'https://github.com'])->assertCreated();
        $v = $this->postJson('/api/vault', ['title' => 'Banco', 'username' => 'eu', 'secret' => 'segredo123'])->assertCreated()->json();
        $this->assertArrayNotHasKey('secret', $v);
        $this->assertArrayNotHasKey('secret', $this->getJson('/api/vault')->json('0'));
        $this->assertNotSame('segredo123', \DB::table('vault_entries')->value('secret'));
        $this->postJson("/api/vault/{$v['id']}/reveal")->assertJsonPath('secret', 'segredo123');
    }

    public function test_auth_token_endpoint_and_protection(): void
    {
        $this->app['auth']->forgetGuards();
        $this->getJson('/api/tasks')->assertUnauthorized();
        $cfg = ['email' => 'eu@routime.local', 'password' => 'senha-de-desenvolvimento'];
        $this->postJson('/api/auth/token', ['email' => $cfg['email'], 'password' => 'errada', 'device_name' => 'mac'])->assertStatus(422);
        $this->postJson('/api/auth/token', ['email' => $cfg['email'], 'password' => $cfg['password'], 'device_name' => 'mac'])->assertOk()->assertJsonStructure(['token']);
    }

    public function test_agent_tokens_cannot_reach_the_vault_or_user_data(): void
    {
        $v = $this->postJson('/api/vault', ['title' => 'Banco', 'secret' => 'segredo123'])->assertCreated()->json();
        \Laravel\Sanctum\Sanctum::actingAs(\App\Models\Agent::create(['name' => 'x']), ['agent']);
        $this->getJson('/api/vault')->assertForbidden();
        $this->postJson("/api/vault/{$v['id']}/reveal")->assertForbidden();
        $this->getJson('/api/diary/'.$this->today())->assertForbidden();
        $tools = collect($this->postJson('/api/mcp', ['jsonrpc' => '2.0', 'id' => 1, 'method' => 'tools/list'])->json('result.tools'))->pluck('name');
        $this->assertFalse($tools->contains(fn ($n) => str_contains($n, 'vault')));
    }

    public function test_day_settings_drive_the_balance_and_work_limit(): void
    {
        $this->assertSame(540, $this->getJson('/api/balance/'.$this->today())->json('reserved'));
        $cfg = $this->putJson('/api/settings/day', ['sleep_minutes' => 420, 'verification_slots' => ['10:00'], 'verification_minutes' => 20, 'work_limit_minutes' => 300])
            ->assertOk()->json();
        $this->assertSame(['10:00'], $cfg['verification_slots']);
        $this->assertSame(440, $this->getJson('/api/balance/'.$this->today())->json('reserved')); // 420 + 20
        $this->task(['estimate_minutes' => 300]);
        $w = $this->getJson('/api/day/'.$this->today())->json('work');
        $this->assertSame(['limit_minutes' => 300, 'planned_minutes' => 320, 'over_minutes' => 20], $w);
    }

    public function test_fruits_of_the_week_group_deliveries_by_area(): void
    {
        $a = $this->task(['title' => 'A']);
        $b = $this->task(['title' => 'B', 'life_area_id' => $this->area('persona')]);
        $this->postJson("/api/tasks/{$a['id']}/complete");
        $this->postJson("/api/tasks/{$b['id']}/complete");
        $f = $this->getJson('/api/fruits/week')->assertOk()->json();
        $this->assertSame(2, $f['total']);
        $this->assertCount(2, $f['areas']);
    }

    public function test_week_drag_moves_task_between_days_and_lists_by_date(): void
    {
        $t = $this->task();
        $other = now(config('routime.timezone'))->addDays(3)->toDateString();
        $this->patchJson('/api/tasks/'.$t['id'], ['scheduled_for' => $other])->assertOk()->assertJsonPath('scheduled_for', $other);
        $this->assertCount(0, $this->getJson('/api/tasks?date='.$this->today())->json());
        $this->assertSame($t['id'], $this->getJson('/api/tasks?date='.$other)->json('0.id'));
        $this->assertSame(60, collect($this->getJson('/api/balance/'.$other)->json('by_area'))->firstWhere('name', 'Core')['minutes']);
        $this->patchJson('/api/tasks/'.$t['id'], ['scheduled_for' => null])->assertOk();
        $this->assertSame($t['id'], $this->getJson('/api/tasks?inbox=1')->json('0.id'));
    }

    public function test_similar_and_closures_index_are_ready_for_the_diary_column(): void
    {
        $lastWeek = now(config('routime.timezone'))->subWeek()->toDateString();
        $this->postJson("/api/diary/$lastWeek/blocks", ['type' => 'text', 'content' => 'Semana difícil, mas fechei o relatório'])->assertCreated();
        $t = $this->task(['scheduled_for' => $lastWeek]);
        $this->postJson("/api/tasks/{$t['id']}/complete");
        \App\Models\Task::whereKey($t['id'])->update(['completed_at' => $lastWeek.' 15:00:00']);
        $this->postJson("/api/day/$lastWeek/close", ['leftovers' => []])->assertOk();

        $s = $this->getJson('/api/diary/'.$this->today().'/similar')->assertOk()->json();
        $this->assertSame($lastWeek, $s['date']);
        $this->assertStringContainsString('Mesmo dia da semana', $s['reason']);
        $this->assertSame('Semana difícil, mas fechei o relatório', $s['excerpt']);

        $c = $this->getJson('/api/closures')->assertOk()->json('0');
        $this->assertSame($lastWeek, $c['date']);
        $this->assertSame('Semana difícil, mas fechei o relatório', $c['first_words']);
        $this->assertSame(['Tarefa'], $c['tasks_done']);
    }

    public function test_install_command_creates_first_user_with_generated_password_once(): void
    {
        config(['routime.user.email' => null, 'routime.user.password' => null]);
        \App\Models\User::query()->delete();
        $this->artisan('routime:install', ['--email' => 'dono@exemplo.com'])->expectsOutputToContain('Senha gerada')->assertSuccessful();
        $u = \App\Models\User::first();
        $this->assertSame('dono@exemplo.com', $u->email);
        $this->artisan('routime:install', ['--email' => 'outro@exemplo.com'])->expectsOutputToContain('Já existe um usuário')->assertSuccessful();
        $this->assertSame(1, \App\Models\User::count());
        $this->artisan('routime:install')->assertSuccessful(); // sem e-mail só falha se for criar
    }

    public function test_user_can_change_password(): void
    {
        $this->putJson('/api/auth/password', ['current_password' => 'errada', 'password' => 'nova-senha-forte', 'password_confirmation' => 'nova-senha-forte'])->assertStatus(422);
        $this->putJson('/api/auth/password', ['current_password' => 'senha-de-desenvolvimento', 'password' => 'nova-senha-forte', 'password_confirmation' => 'nova-senha-forte'])->assertNoContent();
        $this->assertTrue(\Illuminate\Support\Facades\Hash::check('nova-senha-forte', \App\Models\User::first()->password));
    }
}
