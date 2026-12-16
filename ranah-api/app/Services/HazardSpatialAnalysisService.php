<?php

namespace App\Services;

use Illuminate\Http\Client\ConnectionException;
use Illuminate\Http\Client\RequestException;
use Illuminate\Support\Facades\Http;
use UnexpectedValueException;

class HazardSpatialAnalysisService
{
    private const string QUERY_URL = 'https://kspservices.big.go.id/satupeta/rest/services/PUBLIK/SUMBER_DAYA_ALAM_DAN_LINGKUNGAN/MapServer/11/query';

    private const string SOURCE_NAME = 'Badan Informasi Geospasial (BIG), Satu Peta';

    private const string SOURCE_URL = 'https://kspservices.big.go.id/satupeta/rest/services/PUBLIK/SUMBER_DAYA_ALAM_DAN_LINGKUNGAN/MapServer/11';

    public function __construct(private readonly InaRiskRasterAnalysisService $inaRisk) {}

    /**
     * Check a WGS84 point against the source feature geometry. Coordinates are
     * sent at their original precision; no location history or cache is kept.
     *
     * @return array<string, mixed>
     */
    public function analyze(float $latitude, float $longitude): array
    {
        $analyzedAt = now()->toIso8601String();

        return [
            'waktu_analisis' => $analyzedAt,
            'sistem_koordinat' => 'EPSG:4326',
            'bahaya' => [
                'tsunami' => $this->inaRisk->analyze('tsunami', $latitude, $longitude),
                'banjir' => $this->inaRisk->analyze('banjir', $latitude, $longitude),
                'gempa_bumi' => $this->inaRisk->analyze('gempa_bumi', $latitude, $longitude),
                'letusan_gunung_api' => $this->analyzeVolcanoKrb($latitude, $longitude),
            ],
        ];
    }

    /** @return array<string, mixed> */
    private function analyzeVolcanoKrb(float $latitude, float $longitude): array
    {
        if (! $this->insideServiceExtent($latitude, $longitude)) {
            return $this->volcanoStatus(
                'di_luar_cakupan_layer',
                'Titik berada di luar extent layanan KRB BIG yang diperiksa. Ini bukan penilaian bahwa lokasi aman dari bahaya lain.',
            );
        }

        try {
            $response = Http::connectTimeout(5)
                ->timeout(12)
                ->acceptJson()
                ->get(self::QUERY_URL, [
                    'f' => 'json',
                    'geometry' => json_encode([
                        'x' => $longitude,
                        'y' => $latitude,
                        'spatialReference' => ['wkid' => 4326],
                    ], JSON_THROW_ON_ERROR),
                    'geometryType' => 'esriGeometryPoint',
                    'inSR' => 4326,
                    'outSR' => 4326,
                    'spatialRel' => 'esriSpatialRelIntersects',
                    'outFields' => 'objectid,namobj,indga,thterbit,metadata,remark',
                    'returnGeometry' => 'true',
                ]);

            $response->throw();
            $payload = $response->json();
            if (! is_array($payload) || isset($payload['error']) || ! is_array($payload['features'] ?? null)) {
                throw new UnexpectedValueException('BIG returned an unrecognized feature response.');
            }
            if (($payload['exceededTransferLimit'] ?? false) === true) {
                throw new UnexpectedValueException('BIG feature response exceeded its transfer limit.');
            }

            $matches = array_map(
                fn (mixed $feature): array => $this->parseFeature($feature, $latitude, $longitude),
                $payload['features'],
            );
        } catch (ConnectionException|RequestException $exception) {
            return $this->volcanoStatus(
                'layanan_gagal',
                'Layanan geospasial BIG tidak dapat memberikan hasil yang dapat divalidasi saat ini.',
            );
        } catch (UnexpectedValueException) {
            return $this->volcanoStatus(
                'analisis_tidak_dapat_ditentukan',
                'Respons geospasial BIG tidak dapat divalidasi.',
            );
        } catch (\JsonException) {
            return $this->volcanoStatus(
                'analisis_tidak_dapat_ditentukan',
                'Koordinat tidak dapat disiapkan untuk pemeriksaan spasial.',
            );
        } catch (\Throwable) {
            return $this->volcanoStatus(
                'analisis_tidak_dapat_ditentukan',
                'Respons geospasial BIG tidak dapat divalidasi.',
            );
        }

        if ($matches === []) {
            return $this->volcanoStatus(
                'no_data',
                'Tidak ditemukan fitur KRB yang beririsan pada layer BIG ini. Data yang tidak ditemukan bukan bukti bahwa lokasi aman.',
            );
        }

        return [
            'status' => 'hasil_tersedia',
            'penjelasan' => 'Titik beririsan dengan fitur Kawasan Rawan Bencana gunung api pada layer BIG yang diperiksa.',
            'metode' => 'Query spasial point-intersects pada geometri sumber BIG; koordinat EPSG:4326 dikirim tanpa pembulatan.',
            'sumber' => self::SOURCE_NAME,
            'url_sumber' => self::SOURCE_URL,
            'fitur' => $matches,
            'keterbatasan' => $this->limitations(),
        ];
    }

    /** @return array<string, mixed> */
    private function parseFeature(mixed $feature, float $latitude, float $longitude): array
    {
        $attributes = is_array($feature) ? ($feature['attributes'] ?? null) : null;
        if (! is_array($attributes)) {
            throw new UnexpectedValueException('BIG feature attributes are missing.');
        }

        $sourceId = filter_var($attributes['objectid'] ?? null, FILTER_VALIDATE_INT);
        $name = trim((string) ($attributes['namobj'] ?? ''));
        $zone = filter_var($attributes['indga'] ?? null, FILTER_VALIDATE_INT);
        $yearValue = $attributes['thterbit'] ?? null;
        $year = $yearValue === null || $yearValue === ''
            ? null
            : filter_var($yearValue, FILTER_VALIDATE_INT);
        $metadata = trim((string) ($attributes['metadata'] ?? ''));

        if ($sourceId === false || $name === '' || ! in_array($zone, [1, 2, 3], true)
            || ($yearValue !== null && $yearValue !== '' && $year === false)
            || ($metadata !== '' && $metadata !== 'IGT58_KAWASANRAWANBENCANAGUNUNGAPI_AR')) {
            throw new UnexpectedValueException('BIG feature attributes failed validation.');
        }

        $rings = $this->polygonRings($feature);

        return [
            'nama_gunung' => $name,
            'zona_krb' => 'KRB '.['I', 'II', 'III'][$zone - 1],
            'indga' => $zone,
            'tahun_peta' => $year,
            'id_fitur_sumber' => $sourceId,
            'keterangan_bahaya' => is_string($attributes['remark'] ?? null) ? trim($attributes['remark']) : null,
            'jarak_batas_meter' => $rings === null
                ? null
                : round($this->distanceToBoundaryMeters($latitude, $longitude, $rings)),
            'arah_keluar_derajat' => $rings === null
                ? null
                : $this->exitBearingDegrees($latitude, $longitude, $rings),
        ];
    }

    /**
     * Reads polygon rings from an ArcGIS feature without trusting their shape.
     * A malformed geometry only disables the exit hint; zone matching stays valid.
     *
     * @return list<list<array{0: float, 1: float}>>|null
     */
    private function polygonRings(mixed $feature): ?array
    {
        $rings = is_array($feature) ? ($feature['geometry']['rings'] ?? null) : null;
        if (! is_array($rings) || $rings === []) {
            return null;
        }
        $validated = [];
        foreach ($rings as $ring) {
            if (! is_array($ring) || count($ring) < 3) {
                return null;
            }
            $points = [];
            foreach ($ring as $point) {
                if (! is_array($point) || count($point) < 2) {
                    return null;
                }
                $longitude = filter_var($point[0], FILTER_VALIDATE_FLOAT);
                $latitude = filter_var($point[1], FILTER_VALIDATE_FLOAT);
                if ($longitude === false || $latitude === false
                    || $longitude < -180 || $longitude > 180
                    || $latitude < -90 || $latitude > 90) {
                    return null;
                }
                $points[] = [(float) $longitude, (float) $latitude];
            }
            $validated[] = $points;
        }

        return $validated;
    }

    /** @param list<list<array{0: float, 1: float}>> $rings */
    private function distanceToBoundaryMeters(float $latitude, float $longitude, array $rings): float
    {
        $nearest = PHP_FLOAT_MAX;
        foreach ($rings as $ring) {
            $count = count($ring);
            for ($index = 0, $previous = $count - 1; $index < $count; $previous = $index++) {
                $nearest = min($nearest, $this->segmentDistanceMeters(
                    $latitude,
                    $longitude,
                    $ring[$previous],
                    $ring[$index],
                ));
            }
        }

        return $nearest;
    }

    /**
     * Direction toward the closest boundary segment. It is an exit hint from
     * the mapped hazard polygon, not a checked or official evacuation route.
     *
     * @param  list<list<array{0: float, 1: float}>>  $rings
     */
    private function exitBearingDegrees(float $latitude, float $longitude, array $rings): ?float
    {
        $bestDistance = PHP_FLOAT_MAX;
        $bestPoint = null;
        foreach ($rings as $ring) {
            $count = count($ring);
            for ($index = 0, $previous = $count - 1; $index < $count; $previous = $index++) {
                [$distance, $point] = $this->closestPointOnSegment(
                    $latitude,
                    $longitude,
                    $ring[$previous],
                    $ring[$index],
                );
                if ($distance < $bestDistance) {
                    $bestDistance = $distance;
                    $bestPoint = $point;
                }
            }
        }
        if ($bestPoint === null) {
            return null;
        }
        $latitudeRadians = deg2rad($latitude);
        $deltaLongitude = deg2rad($bestPoint[0] - $longitude);
        $targetLatitude = deg2rad($bestPoint[1]);
        $bearing = atan2(
            sin($deltaLongitude) * cos($targetLatitude),
            cos($latitudeRadians) * sin($targetLatitude)
                - sin($latitudeRadians) * cos($targetLatitude) * cos($deltaLongitude),
        );

        return round(fmod(rad2deg($bearing) + 360, 360), 1);
    }

    /** @param array{0: float, 1: float} $from @param array{0: float, 1: float} $to */
    private function segmentDistanceMeters(float $latitude, float $longitude, array $from, array $to): float
    {
        return $this->closestPointOnSegment($latitude, $longitude, $from, $to)[0];
    }

    /**
     * Local equirectangular projection is accurate enough for a few kilometres
     * around the point, which is the only scale of these exit hints.
     *
     * @param  array{0: float, 1: float}  $from
     * @param  array{0: float, 1: float}  $to
     * @return array{0: float, 1: array{0: float, 1: float}}
     */
    private function closestPointOnSegment(float $latitude, float $longitude, array $from, array $to): array
    {
        $metersPerDegree = 111_320.0;
        $scaleX = $metersPerDegree * cos(deg2rad($latitude));
        $fromX = ($from[0] - $longitude) * $scaleX;
        $fromY = ($from[1] - $latitude) * $metersPerDegree;
        $toX = ($to[0] - $longitude) * $scaleX;
        $toY = ($to[1] - $latitude) * $metersPerDegree;
        $deltaX = $toX - $fromX;
        $deltaY = $toY - $fromY;
        $lengthSquared = $deltaX * $deltaX + $deltaY * $deltaY;
        $t = $lengthSquared === 0.0
            ? 0.0
            : max(0.0, min(1.0, -($fromX * $deltaX + $fromY * $deltaY) / $lengthSquared));
        $closestX = $fromX + $t * $deltaX;
        $closestY = $fromY + $t * $deltaY;

        return [
            sqrt($closestX * $closestX + $closestY * $closestY),
            [$longitude + $closestX / $scaleX, $latitude + $closestY / $metersPerDegree],
        ];
    }

    private function insideServiceExtent(float $latitude, float $longitude): bool
    {
        return $longitude >= 95.287544646 && $longitude <= 129.916699233
            && $latitude >= -8.959987406 && $latitude <= 5.839659686;
    }

    /** @return array<string, mixed> */
    private function volcanoStatus(string $status, string $explanation): array
    {
        return [
            'status' => $status,
            'penjelasan' => $explanation,
            'metode' => 'Query spasial point-intersects terhadap layer poligon BIG.',
            'sumber' => self::SOURCE_NAME,
            'url_sumber' => self::SOURCE_URL,
            'fitur' => [],
            'keterbatasan' => $this->limitations(),
        ];
    }

    private function limitations(): string
    {
        return 'Tahun peta berbeda antarfitur dan dapat lama. Hasil hanya menyatakan kecocokan pada layer ini, bukan status aktivitas MAGMA, prediksi erupsi, atau panduan evakuasi. Tidak ditemukannya fitur bukan berarti aman; ikuti informasi dan arahan terbaru PVMBG/BPBD.';
    }
}
