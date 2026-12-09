<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Category;
use App\Models\City;
use Illuminate\Http\JsonResponse;

/** Kategori, jenis foto, kota dengan status Segera hadir, dan kecamatan (API.md bagian 3: GET /catalog). */
class KatalogController extends Controller
{
    public function __invoke(): JsonResponse
    {
        return response()->json(['data' => [
            'categories' => Category::where('is_active', true)->orderBy('sort')->with('photoTypes:id,category_id,name,requires_flash,requires_backup')->get(['id', 'name', 'icon']),
            'cities' => City::orderBy('name')->with('districts:id,city_id,name')->get(['id', 'name', 'status']),
        ]]);
    }
}
