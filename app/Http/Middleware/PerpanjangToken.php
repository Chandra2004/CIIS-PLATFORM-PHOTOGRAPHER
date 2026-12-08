<?php

namespace App\Http\Middleware;

use Closure;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\Response;

/** Token berlaku 90 hari sejak terakhir dipakai: masa berlaku digeser paling sering sekali sehari (RULES 1). */
class PerpanjangToken
{
    public function handle(Request $request, Closure $next): Response
    {
        $token = $request->user()?->currentAccessToken();
        $hari = config('ciis.token_berlaku_hari');
        if ($token && method_exists($token, 'save') && $token->expires_at && $token->expires_at->lt(now()->addDays($hari - 1))) {
            $token->forceFill(['expires_at' => now()->addDays($hari)])->save();
            $request->user()->devices()->whereKey($token->device_id)->update(['last_active_at' => now()]);
        }

        return $next($request);
    }
}
