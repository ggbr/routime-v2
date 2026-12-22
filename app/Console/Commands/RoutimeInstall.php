<?php

namespace App\Console\Commands;

use App\Services\Installer;
use Illuminate\Console\Command;

class RoutimeInstall extends Command
{
    protected $signature = 'routime:install {--email= : E-mail do usuário (ou ROUTIME_USER_EMAIL)} {--password= : Senha (ou ROUTIME_USER_PASSWORD); se faltar, uma senha forte é gerada}';

    protected $description = 'Cria os papéis padrão e o usuário único, sem senha padrão conhecida. Pode rodar de novo sem efeito.';

    public function handle(Installer $installer): int
    {
        $email = $this->option('email') ?: config('routime.user.email');
        if (! $email && ! \App\Models\User::query()->exists()) {
            $this->error('Informe --email ou defina ROUTIME_USER_EMAIL.');

            return self::FAILURE;
        }
        $r = $installer->run((string) $email, $this->option('password') ?: config('routime.user.password'));

        $this->info("Papéis criados: {$r['areas_created']}.");
        if (! $r['user_created']) {
            $this->line('Já existe um usuário; nada mudou.');
        } elseif ($r['password']) {
            $this->warn("Usuário {$email} criado. Senha gerada (aparece só agora, guarde): {$r['password']}");
        } else {
            $this->info("Usuário {$email} criado com a senha informada.");
        }

        return self::SUCCESS;
    }
}
