<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('tasks', function (Blueprint $table) {
            $table->id();
            $table->foreignId('life_area_id')->constrained()->cascadeOnDelete();
            $table->string('title');
            $table->text('notes')->nullable();
            $table->string('assignee')->default('me');
            $table->string('status')->default('todo');
            $table->string('agent_stage')->nullable();
            $table->unsignedSmallInteger('estimate_minutes')->default(30);
            $table->unsignedSmallInteger('priority')->default(2); // 1 urgente, 2 normal, 3 baixa
            $table->date('scheduled_for')->nullable()->index();
            $table->string('completed_by')->nullable(); // me | agent
            $table->string('completed_by_name')->nullable();
            $table->timestamp('completed_at')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('tasks');
    }
};
