<?php

namespace App\Http\Controllers;

use Illuminate\Support\Carbon;

abstract class Controller
{
    protected function day(?string $date = null): Carbon
    {
        return $date ? Carbon::parse($date, config('routime.timezone'))->startOfDay()
            : Carbon::now(config('routime.timezone'))->startOfDay();
    }
}
