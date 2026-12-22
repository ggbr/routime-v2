<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class VaultEntry extends Model
{
    protected $fillable = ['title', 'username', 'url', 'notes', 'secret'];

    protected $hidden = ['secret'];

    protected function casts(): array
    {
        return ['secret' => 'encrypted'];
    }
}
