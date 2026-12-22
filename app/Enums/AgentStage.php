<?php

namespace App\Enums;

/** Estágios da tarefa delegada a um agente externo. Só `Ok` conclui a tarefa. */
enum AgentStage: string
{
    case ToDelegate = 'to_delegate';
    case WithAgent = 'with_agent';
    case Verify = 'verify';
    case Returned = 'returned';
    case Ok = 'ok';
}
