<?php

namespace App\Enums;

enum BlockKind: string
{
    case Task = 'task';
    case Habit = 'habit';
    case Verification = 'verification';
    case Briefing = 'briefing';
    case Sleep = 'sleep';
    case Other = 'other';
}
