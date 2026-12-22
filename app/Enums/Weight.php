<?php

namespace App\Enums;

enum Weight: string
{
    case High = 'high';
    case Medium = 'medium';
    case Low = 'low';

    /** Quanto menor, mais cedo o item cede num imprevisto. */
    public function rank(): int
    {
        return match ($this) {self::Low => 0, self::Medium => 1, self::High => 2};
    }
}
