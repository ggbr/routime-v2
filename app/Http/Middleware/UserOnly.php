<?php

namespace App\Http\Middleware;

use App\Models\User;
use Closure;
use Illuminate\Http\Request;

/** Tokens de agente só alcançam /agent/* e /mcp. */
class UserOnly
{
    public function handle(Request $request, Closure $next)
    {
        abort_unless($request->user() instanceof User, 403, 'Token de agente não acessa esta rota.');

        return $next($request);
    }
}
