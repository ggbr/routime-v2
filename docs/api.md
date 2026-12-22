# Contrato da API do Routime (v1)

Servidor Laravel. Base: `/api`. JSON, `snake_case`. Datas `YYYY-MM-DD`, horas `HH:MM` no fuso `America/Sao_Paulo`, instantes (`created_at`, `completed_at`…) em ISO 8601 UTC. O "dia" do usuário segue `ROUTIME_TIMEZONE`.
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
- `POST /auth/token` `{email, password, device_name}` → `{token}` (usuário único criado por `php artisan routime:install`)
- `PUT /auth/password` `{current_password, password, password_confirmation}` → `204` (mínimo 10 caracteres).
- `DELETE /auth/token` revoga o token atual.
- Tokens de agente: `POST /agents` (ver Agentes). Têm habilidade `agent` e só alcançam `/agent/*` e `/mcp`; nas rotas do usuário recebem `403`. O agente nunca aprova a própria entrega.

## Áreas (papéis) `/life-areas`
`GET`, `POST {name, color?}`, `PATCH /{id} {name?, color?, position?, archived?}`, `DELETE /{id}`, `POST /{id}/merge {into}` (junta o papel em outro sem perder histórico: tarefas, hábitos e blocos passam para o destino e o original é arquivado).
Objeto: `{id, name, slug, color, position, archived}`. Padrão semeado: Sono, Eu, Core, Persona, Casa, Igreja.

## Tarefas `/tasks`
Objeto: `{id, life_area_id, area?, title, notes, assignee, status, agent_stage, urgency, weight, fixed, estimate_minutes, briefing, done_criteria, checklist[], briefing_minutes, verify_minutes, scheduled_for, starts_at, completed_by, completed_by_name, completed_at, returned_count, events?[]}`
- `GET /tasks?assignee&agent_stage&date&area_id&status&inbox=1` (`date` lista as tarefas marcadas para aquele dia, qualquer dia; `inbox=1` lista as sem dia). Arrastar na Semana = `PATCH /tasks/{id} {scheduled_for: "YYYY-MM-DD"|null}`: o bloco no saldo acompanha o novo dia; `null` devolve para a caixa de entrada.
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
  "work": { "limit_minutes": 480, "planned_minutes": 125, "over_minutes": 0 },
  "tasks": [Task], "blocks": [Block],
  "verification": { "next_block": Block|null, "waiting": [Task] },
  "alerts": [{ "type": "stale_delivery", "task_id": 1, "message": "…" }],
  "agent_minutes": 120 }
```

`work` soma tarefas, briefings e verificações do dia contra `work_limit_minutes` (ver Configurações do dia). Também vêm em `/day`: `suggest_minimal` e `agent_minutes` (execução dos agentes, fora do saldo).

## Configurações do dia `GET|PUT /settings/day`
`{sleep_start, sleep_minutes, work_limit_minutes, verification_slots[], verification_minutes}`. O `PUT` aceita qualquer subconjunto, refaz os blocos de sono e verificação de hoje em diante e o saldo passa a usar os valores novos.
```json
{ "sleep_start": "22:30", "sleep_minutes": 480, "work_limit_minutes": 480,
  "verification_slots": ["11:00", "16:00"], "verification_minutes": 30 }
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
- `GET /diary/{date}/similar` → página de um dia parecido (mesmo dia da semana, a mais recente com texto) ou `null`: `{date, reason, excerpt, closed_at, blocks[]}`.
- Tarefa concluída por você (ou aprovada) entra no diário do dia como bloco `task`.

## Fechar o dia
- `POST /day/{date}/close {leftovers: [{task_id, action: "tomorrow"|"week"|"drop"}]}` → fecha, salva `closure` e move o que sobrou.
- `GET /closures/{date}` → `{date, closed_at, summary: {done_by_me, done_by_agent, minutes_by_area}, snapshot: {tasks_done[], diary_blocks[], balance}}`; `GET /closures?from&to` → lista enxuta para a coluna de dias salvos (ver exemplos); `GET /closures/{date}` traz o detalhe completo.

## Frutos da semana `GET /fruits/week?start=YYYY-MM-DD`
Entregas concluídas por papel, para a árvore. `start` padrão: segunda atual. Só aparecem papéis com entrega.
```json
{ "start": "2026-12-21", "end": "2026-12-27", "total": 1,
  "areas": [ { "life_area_id": 3, "name": "Core", "color": "#0A84FF", "delivered": 1,
    "items": [ { "task_id": 1, "title": "Revisar proposta", "completed_by": "me", "completed_at": "2026-12-22T05:24:47.000000Z" } ] } ] }
```

## Métricas `GET /metrics/weekly?start=YYYY-MM-DD`
`[{life_area_id, name, done_by_me, done_by_agent, verify_minutes, returned}]` por área, na semana que começa em `start` (padrão: segunda atual). O tempo de agente nunca se mistura com o seu.

## Links e cofre
- `/links`: `{id, title, url, group, position}` CRUD.
- `/vault`: lista `{id, title, username, url, notes}` sem segredo; `POST /vault/{id}/reveal` → `{secret}` (segredo cifrado no banco). CRUD normal; `secret` só entra em `POST`/`PATCH`.

## MCP
`POST /mcp` (JSON-RPC 2.0, token de agente). Ferramentas: `list_my_tasks`, `claim_task`, `report_progress`, `deliver_task`, `search_diary`, `get_task`.

## Exemplos de resposta

**`GET /habits/week`** (semana de segunda a domingo; `scheduled` diz se o hábito cai naquele dia, `status` é `done|minimal|skipped|null`)
```json
[ { "habit_id": 1, "name": "Correr", "days": [
  { "date": "2026-12-21", "scheduled": false, "status": null },
  { "date": "2026-12-22", "scheduled": true,  "status": "done" },
  { "date": "2026-12-23", "scheduled": false, "status": null } /* …7 dias */ ] } ]
```

**`POST /habits`** `{name, minutes, weekdays, start_time?, minimal_title?, minimal_minutes?, life_area_id?}` → `201`
```json
{ "id": 1, "name": "Correr", "minutes": 60, "weekdays": [2], "start_time": "06:30", "life_area_id": 2,
  "minimal_title": "Caminhar 10 min", "minimal_minutes": 10, "active": true, "streak": 0 }
```

**Tarefa** (`GET /tasks/{id}`; em listas, `events` não vem). `checklist` é sempre array.
```json
{ "id": 2, "life_area_id": 3, "title": "Migrar relatório", "notes": null, "assignee": "agent", "status": "todo",
  "agent_stage": "to_delegate", "stage_changed_at": "2026-12-22T05:24:47.000000Z", "urgency": "today", "weight": "medium",
  "fixed": false, "estimate_minutes": 60, "briefing": "Migrar o relatório X para Y", "done_criteria": "Testes passam",
  "checklist": ["Rodar testes", "Ver o diff"], "briefing_minutes": 5, "verify_minutes": 10,
  "scheduled_for": "2026-12-22", "starts_at": null, "completed_by": null, "completed_by_name": null, "completed_at": null,
  "returned_count": 0,
  "area": { "id": 3, "name": "Core", "slug": "core", "color": "#0A84FF", "position": 2, "archived": false },
  "events": [ { "id": 2, "type": "delegated", "actor": "me", "actor_name": null, "from_stage": null, "to_stage": "to_delegate", "note": "Migrar o relatório X para Y", "created_at": "…" } ] }
```
`events[].type`: `created`, `delegated`, `taken_back`, `stage_changed`, `returned`, `progress`, `completed`, `reopened`, `note`.

**Saldo** (`GET /balance/{date}`; `statement` em ordem de hora, blocos sem hora no fim; `by_area` com `life_area_id: null` é a verificação)
```json
{ "date": "2026-12-22", "total": 1440, "reserved": 665, "free": 775,
  "by_area": [ { "life_area_id": 2, "name": "Eu", "minutes": 60 }, { "life_area_id": null, "name": "Verificação", "minutes": 60 } ],
  "statement": [ { "block_id": 7, "start_time": "06:30", "minutes": 60, "title": "Correr", "kind": "habit", "life_area_id": 2, "balance_after": 1380 },
                 { "block_id": 3, "start_time": null, "minutes": 5, "title": "Briefing: Migrar relatório", "kind": "briefing", "life_area_id": 3, "balance_after": 775 } ] }
```

**Bloco**
```json
{ "id": 1, "date": "2026-12-22", "start_time": "09:00", "minutes": 60, "life_area_id": 3, "kind": "task",
  "title": "Revisar proposta", "task_id": 1, "habit_id": null, "fixed": false }
```

**Prévia de imprevisto** (`POST /day/{date}/disruption/preview`); `suggested` serve direto como `yield` na confirmação
```json
{ "free_before": 775, "overflow_minutes": 225,
  "candidates": [ { "task_id": null, "block_id": 7, "title": "Correr", "weight": "medium", "minutes": 60 },
                  { "task_id": 1, "block_id": null, "title": "Revisar proposta", "weight": "high", "minutes": 60 } ],
  "suggested": [ { "block_id": 7 }, { "task_id": 1 } ] }
```
Confirmação (`POST /day/{date}/disruption`) → `201 {"task": Task, "balance": Saldo}`.

**Quadro dos agentes** (`GET /agents/board`; `stages.*` são listas de Tarefa)
```json
{ "stages": { "to_delegate": [Task], "with_agent": [], "verify": [], "returned": [], "ok": [] },
  "counts": { "to_delegate": 1, "with_agent": 0, "verify": 0, "returned": 0, "ok": 0 },
  "waiting_for_me": 0, "alerts": [ { "type": "stale_delivery", "task_id": 2, "message": "«Migrar relatório» espera verificação há mais de um dia." } ] }
```

**Novo agente** (`POST /agents`) → `201`; o token só aparece nesta resposta
```json
{ "agent": { "id": 1, "name": "claude" }, "token": "1|KalZt6X7…" }
```

**Visão do agente** (`GET /agent/tasks`)
```json
[ { "id": 2, "title": "Migrar relatório", "area": "Core", "stage": "to_delegate", "briefing": "Migrar o relatório X para Y",
    "done_criteria": "Testes passam", "checklist": ["Rodar testes", "Ver o diff"], "estimate_minutes": 60, "returned_count": 0,
    "history": [ { "type": "delegated", "actor": "me", "actor_name": null, "note": "Migrar o relatório X para Y", "at": "…" } ] } ]
```

**Diário** (`GET /diary/{date}`); bloco `task` entra sozinho com a hora local
```json
{ "date": "2026-12-22", "closed_at": null,
  "blocks": [ { "id": 1, "position": 1, "type": "task", "content": "02:24 · Revisar proposta", "checked": false, "task_id": 1 } ] }
```

**Fechar o dia** (`POST /day/{date}/close`)
```json
{ "date": "2026-12-22", "closed_at": "…",
  "summary": { "done_by_me": 1, "done_by_agent": 0, "minutes_by_area": [ { "life_area_id": 3, "name": "Core", "minutes": 60 } ] },
  "snapshot": { "tasks_done": [ { "id": 1, "title": "Revisar proposta", "area": "Core", "completed_by": "me", "completed_by_name": null } ],
                "diary_blocks": [ /* blocos do diário */ ], "balance": { /* Saldo do fim do dia */ } } }
```

**Métricas** (`GET /metrics/weekly`)
```json
[ { "life_area_id": 3, "name": "Core", "done_by_me": 1, "done_by_agent": 2, "verify_minutes": 20, "returned": 1 } ]
```

**Busca no diário** (`GET /diary/search?q=produtiva`)
```json
[ { "date": "2026-12-20", "block_id": 14, "snippet": "Reunião foi produtiva" } ]
```

**Dia parecido** (`GET /diary/{date}/similar`)
```json
{ "date": "2026-12-15", "reason": "Mesmo dia da semana (terça), mais recente com anotações.",
  "excerpt": "Semana difícil, mas fechei o relatório", "closed_at": "2026-12-15T22:10:00.000000Z",
  "blocks": [ { "id": 3, "position": 1, "type": "text", "content": "Semana difícil, mas fechei o relatório", "checked": false, "task_id": null } ] }
```

**Dias salvos** (`GET /closures?from=2026-12-01&to=2026-12-31`, do mais recente ao mais antigo)
```json
[ { "date": "2026-12-15", "closed_at": "2026-12-15T22:10:00.000000Z", "first_words": "Semana difícil, mas fechei o relatório",
    "done_by_me": 1, "done_by_agent": 2, "tasks_done": ["Revisar proposta"] } ]
```
`first_words` é `null` se o dia não tem texto; `tasks_done` lista os títulos das tarefas feitas naquele dia.
