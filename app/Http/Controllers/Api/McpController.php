<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Services\AgentTasks;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Throwable;

/** Servidor MCP mínimo (JSON-RPC 2.0 sobre HTTP) para agentes externos. */
class McpController extends Controller
{
    public function __construct(private AgentTasks $agents) {}

    private function tools(): array
    {
        $id = ['type' => 'object', 'properties' => ['task_id' => ['type' => 'integer']], 'required' => ['task_id']];
        $withNote = ['type' => 'object', 'properties' => ['task_id' => ['type' => 'integer'], 'note' => ['type' => 'string']], 'required' => ['task_id', 'note']];

        return [
            ['name' => 'list_my_tasks', 'description' => 'Tarefas delegadas disponíveis: para pegar, em andamento ou devolvidas.', 'inputSchema' => ['type' => 'object', 'properties' => new \stdClass]],
            ['name' => 'get_task', 'description' => 'Briefing, critério de pronto, lista do que conferir e histórico de uma tarefa.', 'inputSchema' => $id],
            ['name' => 'claim_task', 'description' => 'Pega uma tarefa para trabalhar (vai para "com o agente").', 'inputSchema' => $id],
            ['name' => 'report_progress', 'description' => 'Anota o andamento no histórico da tarefa.', 'inputSchema' => $withNote],
            ['name' => 'deliver_task', 'description' => 'Entrega para verificação. Só o usuário aprova ou devolve.', 'inputSchema' => $withNote],
            ['name' => 'search_diary', 'description' => 'Busca no diário de trabalho do usuário.', 'inputSchema' => ['type' => 'object', 'properties' => ['q' => ['type' => 'string']], 'required' => ['q']]],
        ];
    }

    public function handle(Request $request): JsonResponse
    {
        $id = $request->input('id');
        $reply = fn (array $r) => response()->json(['jsonrpc' => '2.0', 'id' => $id] + $r);
        $params = (array) $request->input('params', []);

        switch ($request->input('method')) {
            case 'initialize':
                return $reply(['result' => ['protocolVersion' => '2025-03-26', 'capabilities' => ['tools' => new \stdClass],
                    'serverInfo' => ['name' => 'routime', 'version' => '1.0.0']]]);
            case 'notifications/initialized':
                return response()->json(null, 202);
            case 'ping':
                return $reply(['result' => new \stdClass]);
            case 'tools/list':
                return $reply(['result' => ['tools' => $this->tools()]]);
            case 'tools/call':
                $args = (array) ($params['arguments'] ?? []);
                $agent = $request->user();
                try {
                    $out = match ($params['name'] ?? '') {
                        'list_my_tasks' => $this->agents->list(),
                        'get_task' => $this->agents->get((int) $args['task_id']),
                        'claim_task' => $this->agents->claim($agent, (int) $args['task_id']),
                        'report_progress' => $this->agents->progress($agent, (int) $args['task_id'], (string) $args['note']),
                        'deliver_task' => $this->agents->deliver($agent, (int) $args['task_id'], (string) $args['note']),
                        'search_diary' => $this->agents->searchDiary((string) $args['q']),
                        default => throw new \InvalidArgumentException('Ferramenta desconhecida.'),
                    };

                    return $reply(['result' => ['content' => [['type' => 'text', 'text' => json_encode($out, JSON_UNESCAPED_UNICODE)]], 'isError' => false]]);
                } catch (Throwable $e) {
                    return $reply(['result' => ['content' => [['type' => 'text', 'text' => $e->getMessage()]], 'isError' => true]]);
                }
            default:
                return $reply(['error' => ['code' => -32601, 'message' => 'Método não encontrado.']]);
        }
    }
}
