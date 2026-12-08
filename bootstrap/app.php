<?php

use App\Http\Middleware\AdminMasuk;
use App\Http\Middleware\HandleInertiaRequests;
use Illuminate\Auth\AuthenticationException;
use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Auth;
use Illuminate\Validation\ValidationException;
use Inertia\Inertia;
use Symfony\Component\HttpKernel\Exception\HttpException;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
        health: '/up',
    )
    ->withMiddleware(function (Middleware $middleware): void {
        $middleware->web(append: [HandleInertiaRequests::class]);
        $middleware->alias(['admin' => AdminMasuk::class]);
    })
    ->withExceptions(function (Exceptions $exceptions): void {
        $exceptions->shouldRenderJsonWhen(
            fn (Request $request) => $request->is('api/*') || $request->expectsJson(),
        );

        // Semua galat API memakai format API.md bagian 1, dengan kalimat yang bisa langsung ditampilkan aplikasi.
        $exceptions->render(function (ValidationException $e, Request $request) {
            if ($request->is('api/*')) {
                return response()->json(['error' => ['code' => 'isian_salah', 'message' => collect($e->errors())->flatten()->first(), 'fields' => $e->errors()]], 422);
            }
        });
        $exceptions->render(function (AuthenticationException $e, Request $request) {
            if ($request->is('api/*')) {
                return response()->json(['error' => ['code' => 'perlu_masuk', 'message' => 'Silakan masuk lagi.', 'fields' => (object) []]], 401);
            }
        });
        // Halaman admin di luar hak akses: layar A045 403 Tidak punya akses.
        $exceptions->render(function (HttpException $e, Request $request) {
            if ($e->getStatusCode() === 403 && $request->is('admin', 'admin/*') && ! $request->expectsJson()) {
                $admin = Auth::guard('admin')->user();

                return Inertia::render('Admin/TidakPunyaAkses', ['peran' => $admin?->role?->label])->toResponse($request)->setStatusCode(403);
            }
        });
        // Data yang dicari tidak ada (fotografer dihapus, dibekukan, atau link salah): layar C106.
        $exceptions->render(function (NotFoundHttpException $e, Request $request) {
            if ($request->is('api/*')) {
                return response()->json(['error' => ['code' => 'tidak_ditemukan', 'message' => 'Data tidak ditemukan.', 'fields' => (object) []]], 404);
            }
        });
    })->create();
