# Hospedagem e pendências do servidor

O servidor é um app Laravel 13 comum (PHP 8.3+, SQLite por padrão). Nada aqui depende de conta paga até você querer os apps falando com ele fora do seu computador.

## Rodar local
```sh
composer install
cp .env.example .env && php artisan key:generate
touch database/database.sqlite
php artisan migrate --seed   # cria os papéis e o usuário único
php artisan serve            # http://127.0.0.1:8000, API em /api
```

## Variáveis de ambiente
| Variável | Para quê |
|---|---|
| `APP_KEY` | Obrigatória. Também cifra o cofre de senhas: se trocar, os segredos antigos ficam ilegíveis. |
| `APP_URL` | URL pública do servidor. |
| `ROUTIME_USER_EMAIL`, `ROUTIME_USER_PASSWORD` | Usuário único criado pelo seed. Troque a senha padrão antes de expor o servidor. |
| `ROUTIME_TIMEZONE` / `APP_TIMEZONE` | Padrão `America/Sao_Paulo`. |
| `ROUTIME_BRIEFING_MINUTES`, `ROUTIME_VERIFY_MINUTES` | Regra da tarefa delegada (5 e 10). |
| `DB_CONNECTION`, `DB_DATABASE` | SQLite por padrão; o arquivo precisa de volume persistente. |

## O que só você resolve
1. **Onde hospedar.** Opções simples para uso pessoal: Laravel Cloud, Fly.io (com volume para o SQLite) ou um VPS pequeno com Caddy. Exige HTTPS, porque o iPhone só fala com HTTPS.
2. **Conta e gasto** no provedor escolhido e o domínio.
3. **Backup** do arquivo SQLite (o cofre e o diário moram nele).
4. **Busca por sentido no diário (RAG).** Hoje a busca é por texto. A busca por sentido pede um serviço de embeddings (chave e custo) e uma extensão de vetores; fica anotada para depois.
5. **Branch padrão do repositório** em Settings > Branches: trocar para `main`.
6. **Apple:** conta de desenvolvedor para instalar o app no iPhone e usar widgets/notificações (é com os apps, não com o servidor).

## Conectar um agente
`POST /api/agents {"name":"claude"}` devolve um token uma vez. Use como `Authorization: Bearer <token>` em `/api/agent/*` ou aponte o cliente MCP para `POST /api/mcp`.
