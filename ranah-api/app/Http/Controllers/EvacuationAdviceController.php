<?php

namespace App\Http\Controllers;

use App\Services\EvacuationAdviceService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\ValidationException;

class EvacuationAdviceController extends Controller
{
    /** Names from the clients' MAGMA reference, never arbitrary prompt text. */
    private const VOLCANOES = 'Agung,Ambang,Anak Krakatau,Anak Ranakah,Arjuno Welirang,Awu,Banda Api,Batur,Batutara,Bromo,Bur Ni Telong,Ciremai,Colo,Dempo,Dieng,Dukono,Ebulobo,Egon,Galunggung,Gamalama,Gamkonora,Gede,Guntur,Hobal,Ibu,Ijen,Ile Werung,Ili Boleng,Ili Lewotolok,Inielika,Inierie,Iya,Kaba,Karangetang,Kelimutu,Kelud,Kerinci,Kie Besi,Lamongan,Lereboleng,Lewotobi Laki-laki,Lewotobi Perempuan,Lokon,Mahawu,Marapi,Merapi,Papandayan,Peut Sague,Raung,Rinjani,Rokatenda,Ruang,Salak,Sangeangapi,Semeru,Seulawah Agam,Sinabung,Sirung,Slamet,Soputan,Sorikmarapi,Sumbing,Sundoro,Talang,Tambora,Tandikat,Tangkoko,Tangkuban Parahu,Wurlali';

    public function store(Request $request, EvacuationAdviceService $advisor): JsonResponse
    {
        $rules = [
            'latitude' => ['required', 'numeric:strict', 'between:-90,90'],
            'longitude' => ['required', 'numeric:strict', 'between:-180,180'],
            'volcano_name' => ['required', 'string', 'max:80', 'in:'.self::VOLCANOES],
            'alert_level' => ['required', 'integer:strict', 'between:1,4'],
            'alert_label' => ['required', 'string', 'max:40'],
            'in_krb' => ['required', 'boolean:strict'],
            'krb_zone' => ['nullable', 'string', 'in:KRB I,KRB II,KRB III'],
            'distance_to_summit_km' => ['nullable', 'numeric:strict', 'between:0,20100'],
            'radius_rekomendasi_km' => ['nullable', 'numeric:strict', 'gt:0', 'max:30'],
            'is_simulation' => ['required', 'boolean:strict'],
            'weather_summary' => ['nullable', 'string', 'max:120', 'regex:/\A(?:Cerah(?: Berawan)?|Berawan|Kabut|Gerimis|Hujan (?:Ringan|Sedang|Lebat|Beku|Petir))(?:, angin \d{1,3} km\/jam \d{1,3}°)?\z/u'],
            'candidate_routes' => ['nullable', 'array', 'list', 'max:3'],
            'candidate_routes.*' => ['array:id,destination_name,corridor_hint,distance_km,duration_minutes,exits_krb'],
            'candidate_routes.*.id' => ['required', 'distinct:strict', 'string', 'regex:/\A[a-zA-Z0-9_-]{1,32}\z/'],
            'candidate_routes.*.destination_name' => ['required', 'string', 'max:80', 'regex:/\A[\pL\d .-]+\z/u'],
            'candidate_routes.*.corridor_hint' => ['nullable', 'string', 'max:100', 'regex:/\A[\pL\d .–-]+\z/u'],
            'candidate_routes.*.distance_km' => ['required', 'numeric:strict', 'gt:0', 'max:500'],
            'candidate_routes.*.duration_minutes' => ['required', 'numeric:strict', 'gt:0', 'max:1440'],
            'candidate_routes.*.exits_krb' => ['required', 'boolean:strict'],
        ];
        $fields = array_filter(array_keys($rules), fn (string $key): bool => ! str_contains($key, '.'));
        if (! $request->isJson() || array_diff(array_keys($request->all()), $fields) || $request->query()) {
            throw ValidationException::withMessages(['payload' => 'Hanya data analisis JSON yang diterima.']);
        }
        $data = $request->validate($rules);
        $labels = [1 => 'Normal', 'Waspada', 'Siaga', 'Awas'];
        $level = $data['alert_level'];
        $name = $labels[$level];
        $label = 'Level '.['', 'I', 'II', 'III', 'IV'][$level]." ($name)";
        if (! in_array($data['alert_label'], [$name, $label], true)) {
            throw ValidationException::withMessages(['alert_label' => 'Label tidak sesuai dengan tingkat aktivitas.']);
        }
        $data['alert_label'] = $label;

        return response()->json($advisor->recommend($data));
    }
}
