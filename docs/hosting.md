# Hospedagem: Laravel Cloud + MySQL

O servidor roda no **Laravel Cloud** com **Laravel MySQL**. Cada merge na `main` publica um novo deploy. Conferido na documentação atual do Cloud (deploy guide e environments).

## Configuração do ambiente no Laravel Cloud

1. **Aplicação:** conecte o repositório `ggbr/routime-v2`, branch `main`, região à sua escolha. Ative o deploy automático da branch.
2. **Banco:** na tela do ambiente, *Add database* → Laravel MySQL, na mesma região. O Cloud injeta `DB_HOST`, `DB_USERNAME`, `DB_PASSWORD`, `DB_DATABASE`… sozinho. SQLite não funciona no Cloud (o disco é apagado a cada deploy).
3. **Build commands:**
   ```sh
   composer install --no-dev
   php artisan optimize
   ```
   Sem `npm`: o servidor não tem frontend. `optimize` fica no build, não no deploy.
4. **Deploy commands:**
   ```sh
   php artisan migrate --force
   ```
   Só isso. Não rode `db:seed` (em produção ele se recusa), `optimize:clear`, `storage:link` nem `queue:restart`.
5. **Variáveis de ambiente** (aba de variáveis do ambiente; redeploy depois de mudar):

   | Variável | Valor |
   |---|---|
   | `APP_KEY` | **Fixa.** Gere uma vez (`php artisan key:generate --show` no seu computador) e guarde uma cópia fora do Cloud. Ela cifra as senhas do cofre: se mudar, os segredos antigos ficam ilegíveis. Se o Cloud já gerou uma, copie o valor dela e guarde também. |
   | `APP_ENV` | `production` |
   | `APP_DEBUG` | `false` |
   | `APP_URL` | a URL `*.laravel.cloud` ou o seu domínio |
   | `CACHE_STORE` e `SESSION_DRIVER` | `database` |
   | `ROUTIME_TIMEZONE` | `America/Sao_Paulo` (padrão) |

   Não precisa de `ROUTIME_USER_PASSWORD`.
6. **Primeiro deploy → criar o usuário** (uma vez). Na aba *Commands* do ambiente:
   ```sh
   php artisan routime:install --email=voce@exemplo.com
   ```
   Cria os papéis e o usuário único e **mostra uma senha forte gerada, só nessa hora**: guarde. Rodar de novo não muda nada. Para escolher a senha: `--password=...`.
7. **Domínio:** o Cloud dá um `*.laravel.cloud` com HTTPS. Domínio próprio é opcional (o iPhone exige HTTPS, e o Cloud já cuida disso).

Checagem de saúde: `GET /up`. API em `/api` (contrato em `docs/api.md`). Login: `POST /api/auth/token`.

## Depois do primeiro deploy
- Entrar nos apps com o e-mail e a senha gerada.
- Trocar a senha: `PUT /api/auth/password {current_password, password, password_confirmation}` (mínimo de 10 caracteres).
- **Backup:** o MySQL do Cloud faz backup conforme o plano; confira a retenção no painel do banco. O diário e o cofre moram nele.
- **Conectar um agente:** `POST /api/agents {"name":"claude"}` devolve um token uma vez. Use em `Authorization: Bearer …` nas rotas `/api/agent/*` ou aponte o cliente MCP para `POST /api/mcp`.

## Rodar local
```sh
composer install
cp .env.example .env && php artisan key:generate
touch database/database.sqlite
php artisan migrate --seed   # só em desenvolvimento: papéis + usuário eu@routime.local
php artisan serve
```
Testes: `php artisan test` (SQLite em memória). Contra MySQL: `DB_CONNECTION=mysql DB_HOST=127.0.0.1 DB_DATABASE=routime_test DB_USERNAME=… DB_PASSWORD=… php artisan test`. O CI roda nos dois.

## Pendências suas
1. Trocar a branch padrão do repo para `main` (Settings > Branches).
2. Criar/conectar a conta do Laravel Cloud e o banco, como acima.
3. Busca por sentido no diário (RAG): hoje é por texto. Por sentido pede serviço de embeddings (chave e custo); fica para depois.
4. Apple: conta de desenvolvedor para instalar o app no iPhone (é com os apps).
