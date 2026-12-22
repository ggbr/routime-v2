# Routime

Gestão pessoal de tarefas, hábitos e carga do dia, com delegação a agentes de IA externos.

## Arquitetura

- **Servidor (este repositório):** Laravel 13, banco SQLite por padrão, API JSON protegida por Laravel Sanctum. Um MCP para agentes externos vem em seguida, sobre a mesma API.
- **Clientes (a definir):** app de Mac e app de iPhone, consumindo a API.

## Onde está cada coisa

- `docs/api.md`: contrato da API usado pelos apps de Mac e iPhone.
- `docs/hosting.md`: como rodar, variáveis e o que depende de você.
- Regras do produto: documento "Routime: rotina real e regras do produto".

Resumo das regras: o dia é um saldo de 24h (`/api/balance`); hábitos reservam horas; imprevisto mostra o que cede por peso; tarefa delegada tem cinco estágios e só o usuário dá o ok; o diário em blocos é amarrado ao dia e fechar o dia salva tudo; agentes externos usam `/api/agent/*` ou o MCP em `/api/mcp`.

## Testes
`php artisan test`
