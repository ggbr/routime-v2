<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\HasMany;

class DiaryPage extends Model
{
    protected $fillable = ['date', 'closed_at'];

    protected function casts(): array
    {
        return ['date' => 'date:Y-m-d', 'closed_at' => 'datetime'];
    }

    public function blocks(): HasMany
    {
        return $this->hasMany(DiaryBlock::class)->orderBy('position')->orderBy('id');
    }
}
