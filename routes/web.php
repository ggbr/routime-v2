<?php

use Illuminate\Support\Facades\Route;

// Servidor só de API: a raiz apenas identifica o serviço. Saúde em /up.
Route::get('/', fn () => response()->json(['name' => 'Routime', 'api' => url('/api')]));
