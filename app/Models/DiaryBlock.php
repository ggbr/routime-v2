<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class DiaryBlock extends Model
{
    protected $fillable = ['diary_page_id', 'position', 'type', 'content', 'checked', 'task_id'];

    protected function casts(): array
    {
        return ['checked' => 'boolean'];
    }

    public function page(): BelongsTo
    {
        return $this->belongsTo(DiaryPage::class, 'diary_page_id');
    }
}
