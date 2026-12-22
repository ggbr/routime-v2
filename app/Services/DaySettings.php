<?php

namespace App\Services;

use App\Models\Setting;

/** Configurações do dia: o que o usuário grava vale mais que o padrão de config/routime.php. */
class DaySettings
{
    public const KEY = 'day';

    public function defaults(): array
    {
        return [
            'sleep_start' => config('routime.sleep.start'),
            'sleep_minutes' => config('routime.sleep.minutes'),
            'work_limit_minutes' => config('routime.work_limit_minutes'),
            'verification_slots' => config('routime.verification_slots'),
            'verification_minutes' => config('routime.verification_minutes'),
        ];
    }

    public function get(): array
    {
        return array_replace($this->defaults(), Setting::find(self::KEY)?->value ?? []);
    }

    public function update(array $data): array
    {
        $new = array_replace($this->get(), $data);
        Setting::updateOrCreate(['key' => self::KEY], ['value' => $new]);

        return $new;
    }
}
