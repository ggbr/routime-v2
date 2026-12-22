<?php

namespace App\Enums;

enum Urgency: string
{
    case Now = 'now';
    case Today = 'today';
    case Week = 'week';

    public function rank(): int
    {
        return match ($this) {self::Now => 0, self::Today => 1, self::Week => 2};
    }
}
