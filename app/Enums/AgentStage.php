<?php

namespace App\Enums;

/** Estágios do mini Kanban das tarefas delegadas a um agente externo. */
enum AgentStage: string
{
    case Backlog = 'backlog';
    case Delegated = 'delegated';
    case Running = 'running';
    case Review = 'review';
    case Rework = 'rework';
    case Done = 'done';
}
