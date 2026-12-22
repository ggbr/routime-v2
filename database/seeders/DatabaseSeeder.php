<?php

namespace Database\Seeders;

use App\Models\LifeArea;
use Illuminate\Database\Seeder;
use Illuminate\Support\Str;

class DatabaseSeeder extends Seeder
{
    public function run(): void
    {
        $areas = [
            ['Eu (saúde e cuidado)', '#34C759'],
            ['Família e casa', '#FF9F0A'],
            ['Igreja', '#AF52DE'],
            ['Core', '#0A84FF'],
            ['Persona', '#FF375F'],
        ];
        foreach ($areas as $i => [$name, $color]) {
            LifeArea::firstOrCreate(['slug' => Str::slug($name)], ['name' => $name, 'color' => $color, 'position' => $i]);
        }
    }
}
