<?php

namespace Database\Seeders;

use App\Models\LifeArea;
use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        // Papéis provisórios: podem ser renomeados ou juntados depois sem perder histórico.
        $areas = [['Sono', '#5E5CE6'], ['Eu', '#34C759'], ['Core', '#0A84FF'], ['Persona', '#FF375F'], ['Casa', '#FF9F0A'], ['Igreja', '#AF52DE']];
        foreach ($areas as $i => [$name, $color]) {
            LifeArea::firstOrCreate(['slug' => Str::slug($name)], ['name' => $name, 'color' => $color, 'position' => $i]);
        }

        $cfg = config('routime.user');
        User::firstOrCreate(['email' => $cfg['email']], ['name' => 'Eu', 'password' => Hash::make($cfg['password'])]);
    }
}
