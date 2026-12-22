<?php

use App\Http\Controllers\Api\DayController;
use App\Http\Controllers\Api\LifeAreaController;
use App\Http\Controllers\Api\TaskController;
use Illuminate\Support\Facades\Route;

Route::middleware('auth:sanctum')->group(function () {
    Route::apiResource('life-areas', LifeAreaController::class)->parameters(['life-areas' => 'lifeArea'])->except('show');

    Route::apiResource('tasks', TaskController::class);
    Route::post('tasks/{task}/complete', [TaskController::class, 'complete']);
    Route::post('tasks/{task}/delegate', [TaskController::class, 'delegate']);
    Route::post('tasks/{task}/take-back', [TaskController::class, 'takeBack']);
    Route::post('tasks/{task}/stage', [TaskController::class, 'stage']);

    Route::get('day/{date?}', [DayController::class, 'show']);
    Route::get('metrics/executions', [DayController::class, 'metrics']);
});
