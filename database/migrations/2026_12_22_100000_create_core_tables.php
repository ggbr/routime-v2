<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('life_areas', function (Blueprint $t) {
            $t->id();
            $t->string('name');
            $t->string('slug')->unique();
            $t->string('color', 9)->default('#8E8E93');
            $t->unsignedSmallInteger('position')->default(0);
            $t->boolean('archived')->default(false);
            $t->timestamps();
        });

        Schema::create('agents', function (Blueprint $t) {
            $t->id();
            $t->string('name');
            $t->timestamps();
        });

        Schema::create('tasks', function (Blueprint $t) {
            $t->id();
            $t->foreignId('life_area_id')->constrained()->cascadeOnDelete();
            $t->string('title');
            $t->text('notes')->nullable();
            $t->string('assignee')->default('me');
            $t->string('status')->default('todo');
            $t->string('agent_stage')->nullable();
            $t->timestamp('stage_changed_at')->nullable();
            $t->string('urgency')->default('today');
            $t->string('weight')->default('medium');
            $t->boolean('fixed')->default(false);
            $t->unsignedSmallInteger('estimate_minutes')->default(30);
            $t->text('briefing')->nullable();
            $t->text('done_criteria')->nullable();
            $t->json('checklist')->nullable();
            $t->unsignedSmallInteger('briefing_minutes')->default(5);
            $t->unsignedSmallInteger('verify_minutes')->default(10);
            $t->date('scheduled_for')->nullable()->index();
            $t->string('starts_at', 5)->nullable();
            $t->string('completed_by')->nullable();
            $t->string('completed_by_name')->nullable();
            $t->timestamp('completed_at')->nullable();
            $t->unsignedSmallInteger('returned_count')->default(0);
            $t->timestamps();
        });

        Schema::create('task_events', function (Blueprint $t) {
            $t->id();
            $t->foreignId('task_id')->constrained()->cascadeOnDelete();
            $t->string('type');
            $t->string('actor');
            $t->string('actor_name')->nullable();
            $t->string('from_stage')->nullable();
            $t->string('to_stage')->nullable();
            $t->text('note')->nullable();
            $t->timestamp('created_at')->useCurrent();
        });

        Schema::create('habits', function (Blueprint $t) {
            $t->id();
            $t->string('name');
            $t->foreignId('life_area_id')->constrained()->cascadeOnDelete();
            $t->unsignedSmallInteger('minutes')->default(30);
            $t->json('weekdays');
            $t->string('start_time', 5)->nullable();
            $t->string('minimal_title')->nullable();
            $t->unsignedSmallInteger('minimal_minutes')->nullable();
            $t->boolean('active')->default(true);
            $t->timestamps();
        });

        Schema::create('habit_logs', function (Blueprint $t) {
            $t->id();
            $t->foreignId('habit_id')->constrained()->cascadeOnDelete();
            $t->date('date');
            $t->string('status');
            $t->timestamps();
            $t->unique(['habit_id', 'date']);
        });

        Schema::create('blocks', function (Blueprint $t) {
            $t->id();
            $t->date('date')->index();
            $t->string('start_time', 5)->nullable();
            $t->unsignedSmallInteger('minutes');
            $t->foreignId('life_area_id')->nullable()->constrained()->nullOnDelete();
            $t->string('kind')->default('other');
            $t->string('title');
            $t->foreignId('task_id')->nullable()->constrained()->cascadeOnDelete();
            $t->foreignId('habit_id')->nullable()->constrained()->cascadeOnDelete();
            $t->boolean('fixed')->default(false);
            $t->timestamps();
        });

        Schema::create('diary_pages', function (Blueprint $t) {
            $t->id();
            $t->date('date')->unique();
            $t->timestamp('closed_at')->nullable();
            $t->timestamps();
        });

        Schema::create('diary_blocks', function (Blueprint $t) {
            $t->id();
            $t->foreignId('diary_page_id')->constrained()->cascadeOnDelete();
            $t->unsignedInteger('position')->default(0);
            $t->string('type')->default('text');
            $t->text('content')->nullable();
            $t->boolean('checked')->default(false);
            $t->foreignId('task_id')->nullable()->constrained()->nullOnDelete();
            $t->timestamps();
        });

        Schema::create('day_closures', function (Blueprint $t) {
            $t->id();
            $t->date('date')->unique();
            $t->timestamp('closed_at');
            $t->json('summary');
            $t->json('snapshot');
            $t->timestamps();
        });

        Schema::create('links', function (Blueprint $t) {
            $t->id();
            $t->string('title');
            $t->string('url');
            $t->string('group')->nullable();
            $t->unsignedSmallInteger('position')->default(0);
            $t->timestamps();
        });

        Schema::create('vault_entries', function (Blueprint $t) {
            $t->id();
            $t->string('title');
            $t->string('username')->nullable();
            $t->string('url')->nullable();
            $t->text('notes')->nullable();
            $t->text('secret');
            $t->timestamps();
        });
    }

    public function down(): void
    {
        foreach (['vault_entries', 'links', 'day_closures', 'diary_blocks', 'diary_pages', 'blocks', 'habit_logs', 'habits', 'task_events', 'tasks', 'agents', 'life_areas'] as $t) {
            Schema::dropIfExists($t);
        }
    }
};
