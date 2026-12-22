<?php

return [
    // Fuso do usuário: define "hoje" e as horas dos blocos.
    'timezone' => env('ROUTIME_TIMEZONE', 'America/Sao_Paulo'),

    // Regra inicial de tarefa delegada, fácil de mudar (ver docs/api.md).
    'briefing_minutes' => (int) env('ROUTIME_BRIEFING_MINUTES', 5),
    'verify_minutes' => (int) env('ROUTIME_VERIFY_MINUTES', 10),

    // Blocos gerados em todo dia.
    'sleep' => ['start' => '22:30', 'minutes' => 480],
    'verification_slots' => ['11:00', '16:00'],
    'verification_minutes' => 30,

    // Limite de trabalho por dia (tarefas, briefings e verificações), em minutos.
    'work_limit_minutes' => 480,

    // Entrega parada em "verify" há mais que isso vira alerta.
    'stale_delivery_hours' => 24,

    // Usuário único criado por `php artisan routime:install` (sem senha padrão).
    'user' => ['email' => env('ROUTIME_USER_EMAIL'), 'password' => env('ROUTIME_USER_PASSWORD')],
];
