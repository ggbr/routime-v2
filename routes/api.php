<?php

use App\Http\Controllers\Api\AgentApiController;
use App\Http\Controllers\Api\AgentController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\BlockController;
use App\Http\Controllers\Api\DayController;
use App\Http\Controllers\Api\DiaryController;
use App\Http\Controllers\Api\HabitController;
use App\Http\Controllers\Api\LifeAreaController;
use App\Http\Controllers\Api\LinkController;
use App\Http\Controllers\Api\McpController;
use App\Http\Controllers\Api\SettingsController;
use App\Http\Controllers\Api\TaskController;
use App\Http\Controllers\Api\VaultController;
use Illuminate\Support\Facades\Route;

Route::post('auth/token', [AuthController::class, 'token'])->middleware('throttle:10,1');

// Rotas do usuário (app de Mac e iPhone).
Route::middleware(['auth:sanctum', 'user.only'])->group(function () {
    Route::put('auth/password', [AuthController::class, 'password']);
    Route::delete('auth/token', [AuthController::class, 'revoke']);

    Route::post('life-areas/{lifeArea}/merge', [LifeAreaController::class, 'merge']);
    Route::apiResource('life-areas', LifeAreaController::class)->parameters(['life-areas' => 'lifeArea'])->except('show');

    Route::apiResource('tasks', TaskController::class);
    Route::post('tasks/{task}/complete', [TaskController::class, 'complete']);
    Route::post('tasks/{task}/reopen', [TaskController::class, 'reopen']);
    Route::post('tasks/{task}/delegate', [TaskController::class, 'delegate']);
    Route::post('tasks/{task}/take-back', [TaskController::class, 'takeBack']);
    Route::post('tasks/{task}/stage', [TaskController::class, 'stage']);
    Route::post('tasks/{task}/approve', [TaskController::class, 'approve']);
    Route::post('tasks/{task}/return', [TaskController::class, 'return']);
    Route::post('tasks/{task}/events', [TaskController::class, 'event']);

    Route::get('day/{date?}', [DayController::class, 'show'])->where('date', '\d{4}-\d{2}-\d{2}');
    Route::get('balance/{date?}', [DayController::class, 'balance']);
    Route::post('day/{date}/disruption/preview', [DayController::class, 'disruptionPreview']);
    Route::post('day/{date}/disruption', [DayController::class, 'disruption']);
    Route::post('day/{date}/close', [DayController::class, 'close']);
    Route::get('closures', [DayController::class, 'closures']);
    Route::get('closures/{date}', [DayController::class, 'closure']);
    Route::get('metrics/weekly', [DayController::class, 'metrics']);

    Route::get('settings/day', [SettingsController::class, 'show']);
    Route::put('settings/day', [SettingsController::class, 'update']);
    Route::get('fruits/week', [SettingsController::class, 'fruits']);

    Route::apiResource('blocks', BlockController::class)->only(['store', 'update', 'destroy']);

    Route::get('habits/week', [HabitController::class, 'week']);
    Route::apiResource('habits', HabitController::class)->except('show');
    Route::post('habits/{habit}/log', [HabitController::class, 'log']);

    Route::get('agents/board', [AgentController::class, 'board']);
    Route::apiResource('agents', AgentController::class)->only(['index', 'store', 'destroy']);

    Route::get('diary/search', [DiaryController::class, 'search']);
    Route::patch('diary/blocks/{block}', [DiaryController::class, 'updateBlock']);
    Route::delete('diary/blocks/{block}', [DiaryController::class, 'deleteBlock']);
    Route::get('diary/{date}', [DiaryController::class, 'show']);
    Route::get('diary/{date}/similar', [DiaryController::class, 'similar']);
    Route::post('diary/{date}/blocks', [DiaryController::class, 'addBlock']);
    Route::post('diary/{date}/reorder', [DiaryController::class, 'reorder']);

    Route::apiResource('links', LinkController::class)->except('show');
    Route::post('vault/{vault}/reveal', [VaultController::class, 'reveal']);
    Route::apiResource('vault', VaultController::class)->except('show');
});

// Rotas do agente externo (token com habilidade "agent").
Route::middleware(['auth:sanctum', 'ability:agent'])->group(function () {
    Route::get('agent/tasks', [AgentApiController::class, 'tasks']);
    Route::post('agent/tasks/{id}/claim', [AgentApiController::class, 'claim']);
    Route::post('agent/tasks/{id}/progress', [AgentApiController::class, 'progress']);
    Route::post('agent/tasks/{id}/deliver', [AgentApiController::class, 'deliver']);
    Route::get('agent/diary/search', [AgentApiController::class, 'diary']);
    Route::post('mcp', [McpController::class, 'handle']);
});
