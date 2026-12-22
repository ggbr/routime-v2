<?php

return [
    // Minutos do usuário gastos por tarefa delegada a agente (delegar + revisar).
    // Regra inicial, fácil de mudar; o tempo do agente não desconta do saldo.
    'agent_review_minutes' => (int) env('ROUTIME_AGENT_REVIEW_MINUTES', 10),

    // Capacidade padrão do dia, em minutos.
    'day_capacity_minutes' => (int) env('ROUTIME_DAY_CAPACITY_MINUTES', 360),
];
