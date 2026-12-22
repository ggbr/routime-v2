<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class LifeArea extends Model
{
    protected $fillable = ['name', 'slug', 'color', 'position', 'archived'];

    protected function casts(): array
    {
        return ['archived' => 'boolean'];
    }

    public function tasks(): HasMany
    {
        return $this->hasMany(Task::class);
    }
}
