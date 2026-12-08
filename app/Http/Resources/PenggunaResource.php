<?php

namespace App\Http\Resources;

use App\Models\User;
use App\Support\NomorHp;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin User */
class PenggunaResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $fotografer = $this->photographer;

        return [
            'id' => $this->id,
            'phone' => $this->phone,
            'phone_display' => $this->phone ? NomorHp::tampil($this->phone) : null,
            'name' => $this->name,
            'email' => $this->email,
            'email_verified' => $this->email_verified_at !== null,
            'avatar_url' => $this->avatar_path,
            'profile_complete' => $this->name !== null && $this->email !== null,
            'photographer' => $fotografer ? [
                'id' => $fotografer->id,
                'application_status' => $fotografer->application_status->value,
                'is_pro' => $fotografer->isPro(),
            ] : null,
        ];
    }
}
