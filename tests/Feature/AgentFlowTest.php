<?php

namespace Tests\Feature;

use App\Models\Agent;
use App\Models\User;
use Laravel\Sanctum\Sanctum;

class AgentFlowTest extends RoutimeTestCase
{
    public function test_full_delegation_cycle_with_agent_token_and_user_approval(): void
    {
        $t = $this->task(['title' => 'Delegar']);
        $this->postJson("/api/tasks/{$t['id']}/delegate", ['briefing' => 'Faça X', 'done_criteria' => 'testes passam', 'checklist' => ['rodar testes']])->assertOk();
        $this->assertSame('to_delegate', $this->getJson('/api/tasks/'.$t['id'])->json('agent_stage'));

        $res = $this->postJson('/api/agents', ['name' => 'claude'])->assertCreated()->json();
        $agent = Agent::find($res['agent']['id']);

        // O agente pega, anota e entrega — mas nunca aprova.
        Sanctum::actingAs($agent, ['agent']);
        $this->assertCount(1, $this->getJson('/api/agent/tasks')->json());
        $this->postJson("/api/agent/tasks/{$t['id']}/claim")->assertOk();
        $this->postJson("/api/agent/tasks/{$t['id']}/progress", ['note' => 'metade feita'])->assertOk();
        $this->postJson("/api/tasks/{$t['id']}/approve")->assertForbidden(); // token de agente fora das rotas do usuário
        $this->postJson("/api/agent/tasks/{$t['id']}/deliver", ['note' => 'pronto'])->assertOk();
        $this->postJson("/api/agent/tasks/{$t['id']}/deliver", ['note' => 'de novo'])->assertStatus(422);

        // O usuário devolve, o agente refaz, o usuário aprova.
        Sanctum::actingAs(User::first(), ['*']);
        $this->postJson("/api/tasks/{$t['id']}/return", [])->assertStatus(422);
        $this->postJson("/api/tasks/{$t['id']}/return", ['reason' => 'faltou teste'])->assertOk();
        Sanctum::actingAs($agent, ['agent']);
        $this->postJson("/api/agent/tasks/{$t['id']}/claim")->assertOk();
        $this->postJson("/api/agent/tasks/{$t['id']}/deliver", ['note' => 'refeito'])->assertOk();
        Sanctum::actingAs(User::first(), ['*']);
        $this->postJson("/api/tasks/{$t['id']}/stage", ['stage' => 'ok'])->assertOk()->assertJsonPath('status', 'done');
    }

    public function test_only_ok_completes_and_executor_is_recorded_and_enters_diary_and_metrics(): void
    {
        $t = $this->task();
        $this->postJson("/api/tasks/{$t['id']}/complete")->assertOk()->assertJsonPath('completed_by', 'me');
        $d = $this->task(['title' => 'Do agente']);
        $this->postJson("/api/tasks/{$d['id']}/delegate", ['briefing' => 'b'])->assertOk();
        $this->postJson("/api/tasks/{$d['id']}/complete")->assertStatus(422);

        $agent = Agent::create(['name' => 'claude']);
        Sanctum::actingAs($agent, ['agent']);
        $this->postJson("/api/agent/tasks/{$d['id']}/claim");
        $this->postJson("/api/agent/tasks/{$d['id']}/deliver", ['note' => 'ok']);
        Sanctum::actingAs(User::first(), ['*']);
        $this->postJson("/api/tasks/{$d['id']}/approve")->assertOk()->assertJsonPath('completed_by', 'agent')->assertJsonPath('completed_by_name', 'claude');

        $m = collect($this->getJson('/api/metrics/weekly')->json())->firstWhere('name', 'Core');
        $this->assertSame(1, $m['done_by_me']);
        $this->assertSame(1, $m['done_by_agent']);
        $this->assertSame(10, $m['verify_minutes']);
        $types = collect($this->getJson('/api/diary/'.$this->today())->json('blocks'))->pluck('type')->all();
        $this->assertSame(['task', 'task'], $types);
    }

    public function test_stale_delivery_raises_alert_and_board_counts(): void
    {
        $t = $this->task();
        $this->postJson("/api/tasks/{$t['id']}/delegate", ['briefing' => 'b']);
        \App\Models\Task::whereKey($t['id'])->update(['agent_stage' => 'verify', 'stage_changed_at' => now()->subDays(2)]);
        $this->assertSame('stale_delivery', $this->getJson('/api/day/'.$this->today())->json('alerts.0.type'));
        $board = $this->getJson('/api/agents/board')->json();
        $this->assertSame(1, $board['counts']['verify']);
        $this->assertSame(1, $board['waiting_for_me']);
    }

    public function test_mcp_lists_tools_and_runs_them(): void
    {
        $t = $this->task();
        $this->postJson("/api/tasks/{$t['id']}/delegate", ['briefing' => 'b']);
        Sanctum::actingAs(Agent::create(['name' => 'codex']), ['agent']);
        $this->postJson('/api/mcp', ['jsonrpc' => '2.0', 'id' => 1, 'method' => 'tools/list'])->assertJsonCount(6, 'result.tools');
        $r = $this->postJson('/api/mcp', ['jsonrpc' => '2.0', 'id' => 2, 'method' => 'tools/call', 'params' => ['name' => 'claim_task', 'arguments' => ['task_id' => $t['id']]]]);
        $this->assertFalse($r->json('result.isError'));
        $r = $this->postJson('/api/mcp', ['jsonrpc' => '2.0', 'id' => 3, 'method' => 'tools/call', 'params' => ['name' => 'claim_task', 'arguments' => ['task_id' => $t['id']]]]);
        $this->assertTrue($r->json('result.isError'));
    }
}
