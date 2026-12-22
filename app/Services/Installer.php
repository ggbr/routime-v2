<?php

namespace App\Services;

use App\Models\LifeArea;
use App\Models\User;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

/** Instalação inicial: papéis padrão e o usuário único. Idempotente. */
class Installer
{
    /** Papéis provisórios: podem ser renomeados ou juntados depois sem perder histórico. */
    public const AREAS = [['Sono', '#5E5CE6'], ['Eu', '#34C759'], ['Core', '#0A84FF'], ['Persona', '#FF375F'], ['Casa', '#FF9F0A'], ['Igreja', '#AF52DE']];

    /** @return array{areas_created:int, user_created:bool, password:?string} password só vem preenchida se foi gerada agora. */
    public function run(string $email, ?string $password = null): array
    {
        $created = 0;
        foreach (self::AREAS as $i => [$name, $color]) {
            $area = LifeArea::firstOrCreate(['slug' => Str::slug($name)], ['name' => $name, 'color' => $color, 'position' => $i]);
            $created += (int) $area->wasRecentlyCreated;
        }

        if (User::query()->exists()) {
            return ['areas_created' => $created, 'user_created' => false, 'password' => null];
        }
        $generated = $password === null || $password === '';
        $password = $generated ? Str::password(24, symbols: false) : $password;
        User::create(['name' => 'Eu', 'email' => $email, 'password' => Hash::make($password)]);

        return ['areas_created' => $created, 'user_created' => true, 'password' => $generated ? $password : null];
    }
}
