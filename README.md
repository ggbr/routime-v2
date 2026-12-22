# Routime

Gestão pessoal de tarefas, hábitos e carga do dia, com delegação a agentes de IA externos.

## Arquitetura

- **Servidor (este repositório):** Laravel 13, banco SQLite por padrão, API JSON protegida por Laravel Sanctum. Um MCP para agentes externos vem em seguida, sobre a mesma API.
- **Clientes (a definir):** app de Mac e app de iPhone, consumindo a API.

## Conceitos do servidor

- **Áreas da vida** (Eu, Família, Igreja, Core, Persona...): toda tarefa pertence a uma.
- **Tarefa** atribuída a `me` ou `agent`. Tarefa de agente pesa 0 na execução e entra na carga do dia só pelo tempo de revisão: um tempo fixo por tarefa delegada (padrão 10 min, `ROUTIME_AGENT_REVIEW_MINUTES`).
- **Mini Kanban do agente:** `backlog → delegated → running → review → (rework | done)`. O agente move até `review`; só o usuário aprova (`done`) ou devolve (`rework`).
- **Registro de execução:** cada mudança vira um `task_events`; `completed_by` guarda quem fez, para as métricas por área.

## Rodando

```sh
composer install
cp .env.example .env && php artisan key:generate
php artisan migrate --seed
php artisan test
```

## Endpoints principais (`/api`, Bearer token Sanctum)

`GET day/{date?}` (tarefas e carga) · `apiResource tasks` · `POST tasks/{id}/complete|delegate|take-back|stage` · `apiResource life-areas` · `GET metrics/executions`
