<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class LifeArea extends Model
{
    use HasFactory;

    protected $fillable = ['name', 'slug', 'color', 'position'];

    public function tasks(): HasMany
    {
        return $this->hasMany(Task::class);
    }
}
