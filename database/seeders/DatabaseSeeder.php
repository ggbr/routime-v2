<?php

namespace Database\Seeders;

use App\Services\Installer;
use Illuminate\Database\Seeder;

/** Só para desenvolvimento e testes. Em produção use `php artisan routime:install`. */
class DatabaseSeeder extends Seeder
{
    public function run(Installer $installer): void
    {
        if (app()->isProduction()) {
            $this->command?->error('Não rode o seed em produção. Use: php artisan routime:install --email=voce@exemplo.com');

            return;
        }
        $installer->run(config('routime.user.email') ?: 'eu@routime.local', config('routime.user.password') ?: 'senha-de-desenvolvimento');
    }
}
