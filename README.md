# Routime

Gestão pessoal de tarefas, hábitos e carga do dia, com delegação a agentes de IA externos.

## Arquitetura

- **Servidor (este repositório):** Laravel 13, banco SQLite por padrão, API JSON protegida por Laravel Sanctum. Um MCP para agentes externos vem em seguida, sobre a mesma API.
- **Clientes (a definir):** app de Mac e app de iPhone, consumindo a API.

## Onde está cada coisa

- `docs/api.md`: contrato da API usado pelos apps de Mac e iPhone.
- `docs/hosting.md`: deploy no Laravel Cloud + MySQL, variáveis e o que depende de você.
- Regras do produto: documento "Routime: rotina real e regras do produto".

Resumo das regras: o dia é um saldo de 24h (`/api/balance`); hábitos reservam horas; imprevisto mostra o que cede por peso; tarefa delegada tem cinco estágios e só o usuário dá o ok; o diário em blocos é amarrado ao dia e fechar o dia salva tudo; agentes externos usam `/api/agent/*` ou o MCP em `/api/mcp`.

## Rodando do zero
```sh
composer install
cp .env.example .env && php artisan key:generate
touch database/database.sqlite
php artisan migrate --seed   # só dev: papéis + eu@routime.local / senha-de-desenvolvimento
php artisan serve            # API em http://127.0.0.1:8000/api
```

## Testes
`php artisan test`
