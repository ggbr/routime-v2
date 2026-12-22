# Contrato da API do Routime (v1)

Servidor Laravel. Base: `/api`. JSON, `snake_case`. Datas `YYYY-MM-DD`, horas `HH:MM` no fuso `America/Sao_Paulo`, instantes em ISO 8601.
Auth: `Authorization: Bearer <token>` (Laravel Sanctum). Erros de validação: `422 {message, errors}`; regra de negócio violada: `422 {message}`; sem token: `401`.
Este documento é o contrato dos apps de Mac e iPhone. Mudanças que quebram aqui são avisadas na descrição do PR.

## Enums
| Campo | Valores |
|---|---|
| `urgency` | `now`, `today`, `week` |
| `weight` | `high`, `medium`, `low` |
| `assignee` | `me`, `agent` |
| `status` (tarefa) | `todo`, `done` |
| `agent_stage` | `to_delegate`, `with_agent`, `verify`, `returned`, `ok` |
| `block.kind` | `task`, `habit`, `verification`, `briefing`, `sleep`, `other` |
| `habit_log.status` | `done`, `minimal`, `skipped` |
| `diary_block.type` | `text`, `heading`, `todo`, `quote`, `task` |

## Regras de conta (resumo)
- O dia tem 1440 min. Todo bloco do dia sai do saldo e vai para uma área. `free = 1440 - reserved`.
- Hábito com duração reserva bloco nos dias escolhidos (gerado ao consultar o dia).
- Tarefa delegada: o briefing (`briefing_minutes`, padrão 5) entra no saldo como bloco `briefing`; a execução do agente (`estimate_minutes`) NÃO entra, aparece em `agent_minutes`; a verificação (`verify_minutes`, padrão 10) entra num bloco `verification`. Só `ok` conclui a tarefa.
- O agente só leva `with_agent → verify` (ou anota progresso). Só o usuário usa `ok` e `returned`.

## Auth
- `POST /auth/token` `{email, password, device_name}` → `{token}` (usuário único semeado por `ROUTIME_USER_EMAIL`/`ROUTIME_USER_PASSWORD`)
- `DELETE /auth/token` revoga o token atual.
- Tokens de agente: `POST /agents` (ver Agentes). Têm habilidade `agent` e só alcançam `/agent/*` e `/mcp`; nas rotas do usuário recebem `403`. O agente nunca aprova a própria entrega.

## Áreas (papéis) `/life-areas`
`GET`, `POST {name, color?}`, `PATCH /{id} {name?, color?, position?, archived?}`, `DELETE /{id}`, `POST /{id}/merge {into}` (junta o papel em outro sem perder histórico: tarefas, hábitos e blocos passam para o destino e o original é arquivado).
Objeto: `{id, name, slug, color, position, archived}`. Padrão semeado: Sono, Eu, Core, Persona, Casa, Igreja.

## Tarefas `/tasks`
Objeto: `{id, life_area_id, area?, title, notes, assignee, status, agent_stage, urgency, weight, fixed, estimate_minutes, briefing, done_criteria, checklist[], briefing_minutes, verify_minutes, scheduled_for, starts_at, completed_by, completed_by_name, completed_at, returned_count, events?[]}`
- `GET /tasks?assignee&agent_stage&date&area_id&status&inbox=1`
- `POST /tasks {life_area_id, title, notes?, urgency?, weight?, fixed?, estimate_minutes?, scheduled_for?, starts_at?}` (assignee `agent` ao criar já cria em `to_delegate`)
- `GET /tasks/{id}` (com `events`), `PATCH /tasks/{id}`, `DELETE /tasks/{id}`
- `POST /tasks/{id}/complete` (só tarefa sua), `POST /tasks/{id}/reopen`
- `POST /tasks/{id}/delegate {briefing, done_criteria?, checklist?[], estimate_minutes?}` → `to_delegate`, cria bloco de briefing se a tarefa tem dia
- `POST /tasks/{id}/take-back`
- `POST /tasks/{id}/stage {stage, actor_name?, note?}` (sempre como usuário); `POST /tasks/{id}/approve` (→ `ok`); `POST /tasks/{id}/return {reason}` (→ `returned`)
- `POST /tasks/{id}/events {note}` anotação livre no histórico
Evento: `{id, type, actor, actor_name, from_stage, to_stage, note, created_at}`.

## Dia `GET /day/{date?}`
```json
{ "date": "2026-12-22", "closed": false,
  "balance": { /* ver Saldo */ },
  "tasks": [Task], "blocks": [Block],
  "verification": { "next_block": Block|null, "waiting": [Task] },
  "alerts": [{ "type": "stale_delivery", "task_id": 1, "message": "…" }],
  "agent_minutes": 120 }
```

## Blocos `/blocks`
Objeto: `{id, date, start_time, minutes, life_area_id, kind, title, task_id, habit_id, fixed}`.
`POST {date, start_time?, minutes, life_area_id, kind?, title, task_id?, fixed?}` · `PATCH /{id}` · `DELETE /{id}`. Um bloco manual que passaria de 1440 min no dia é recusado (422). Blocos criados por tarefas podem deixar `free` negativo (dia estourado). Os blocos `verification` gerados no dia têm `life_area_id: null`.

## Saldo `GET /balance/{date?}`
`{date, total: 1440, reserved, free, by_area: [{life_area_id, name, minutes}], statement: [{block_id, start_time, minutes, title, kind, life_area_id, balance_after}]}`

## Hábitos `/habits`
Objeto: `{id, name, life_area_id, minutes, weekdays: [0-6, 0=domingo], start_time, minimal_title, minimal_minutes, active, streak}`
`GET`, `POST`, `PATCH /{id}`, `DELETE /{id}`, `POST /{id}/log {date, status}`, `GET /habits/week?start=` (grade semana: hábito × dia com status).
No `/day`, quando o dia estoura (`free < 0`), `suggest_minimal` lista os hábitos do dia com versão mínima: `[{habit_id, minimal_title, minimal_minutes}]`. Editar ou apagar um hábito refaz os blocos de hoje em diante.

## Imprevisto
- `POST /day/{date}/disruption/preview {title, life_area_id, minutes, urgency, weight}` → `{overflow_minutes, free_before, candidates: [{task_id|block_id, title, weight, minutes}]}`: o que pode ceder, do menor peso ao maior. Itens `fixed` não entram.
- `POST /day/{date}/disruption {…mesmo, yield: [{task_id|block_id}], move_to?}` cria a tarefa e o bloco e adia os escolhidos (`move_to`, padrão amanhã). Nada é remarcado sem esta confirmação.

## Agentes
- `GET /agents` · `POST /agents {name}` → `{agent, token}` (token mostrado uma vez) · `DELETE /agents/{id}` (revoga)
- `GET /agents/board` → `{stages: {to_delegate:[Task], with_agent:[Task], verify:[Task], returned:[Task], ok:[Task]}, counts, waiting_for_me, alerts}`; entrega parada em `verify` há mais de 1 dia gera alerta `stale_delivery`.
- Com token de agente: `GET /agent/tasks` (tarefas delegadas com briefing em `to_delegate`, `with_agent` ou `returned`, já com briefing, critério de pronto, checklist e histórico), `POST /agent/tasks/{id}/claim` (`to_delegate|returned → with_agent`), `POST /agent/tasks/{id}/progress {note}`, `POST /agent/tasks/{id}/deliver {note}` (→ `verify`), `GET /agent/diary/search?q=`.

## Diário
- `GET /diary/{date}` → `{date, closed_at, blocks: [{id, position, type, content, checked, task_id}]}` (cria a página sob demanda)
- `POST /diary/{date}/blocks {type, content?, position?}` · `PATCH /diary/blocks/{id}` · `DELETE /diary/blocks/{id}` · `POST /diary/{date}/reorder {ids: []}`
- `GET /diary/search?q=&from=&to=` (texto; busca por sentido ainda não) busca por texto → `[{date, block_id, snippet}]`
- `GET /diary/{date}/similar` → nota de um dia parecido (mesmo dia da semana, mais recente com texto).
- Tarefa concluída por você (ou aprovada) entra no diário do dia como bloco `task`.

## Fechar o dia
- `POST /day/{date}/close {leftovers: [{task_id, action: "tomorrow"|"week"|"drop"}]}` → fecha, salva `closure` e move o que sobrou.
- `GET /closures/{date}` → `{date, closed_at, summary: {done_by_me, done_by_agent, minutes_by_area}, snapshot: {tasks_done[], diary_blocks[], balance}}`; `GET /closures?from&to`.

## Métricas `GET /metrics/weekly?start=YYYY-MM-DD`
`[{life_area_id, name, done_by_me, done_by_agent, verify_minutes, returned}]` por área, na semana que começa em `start` (padrão: segunda atual). O tempo de agente nunca se mistura com o seu.

## Links e cofre
- `/links`: `{id, title, url, group, position}` CRUD.
- `/vault`: lista `{id, title, username, url, notes}` sem segredo; `POST /vault/{id}/reveal` → `{secret}` (segredo cifrado no banco). CRUD normal; `secret` só entra em `POST`/`PATCH`.

## MCP
`POST /mcp` (JSON-RPC 2.0, token de agente). Ferramentas: `list_my_tasks`, `claim_task`, `report_progress`, `deliver_task`, `search_diary`, `get_task`.
