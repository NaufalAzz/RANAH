<?php

namespace App\Http\Controllers;

use App\Models\Berita;
use Carbon\CarbonInterface;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\StreamedResponse;

class BeritaController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $query = $this->publishedQuery()
            ->orderByDesc('waktu_publikasi')
            ->orderByDesc('id');
        $cutoff = now()->subDays(30);

        $response = [
            'success' => true,
            'message' => 'Daftar berita berhasil diambil.',
        ];

        if (! $request->hasAny(['edisi', 'per_page', 'page', 'q', 'kategori', 'wilayah', 'mulai', 'selesai'])) {
            $response['data'] = $query->get()->map(fn (Berita $item) => $this->serialize($item, $cutoff));

            return response()->json($response);
        }

        $filters = $request->validate([
            'edisi' => ['sometimes', 'required', 'in:terbaru,arsip,peringatan,semua'],
            'per_page' => ['sometimes', 'required', 'integer', 'between:1,50'],
            'page' => ['sometimes', 'required', 'integer', 'between:1,10000'],
            'q' => ['sometimes', 'nullable', 'string', 'max:100'],
            'kategori' => ['sometimes', 'nullable', 'string', 'max:100'],
            'wilayah' => ['sometimes', 'nullable', 'string', 'max:100'],
            'mulai' => ['sometimes', 'nullable', 'date'],
            'selesai' => ['sometimes', 'nullable', 'date'],
        ]);
        $edition = $filters['edisi'] ?? 'terbaru';

        if ($edition === 'peringatan') {
            $query->where('jenis_konten', 'peringatan');
        } else {
            $query->where('jenis_konten', '!=', 'peringatan');

            // shortcut: legacy bulletin imports only mark provenance in the body; replace once explicit archive metadata is stored.
            if ($edition === 'arsip') {
                $query->where(fn (Builder $scope) => $scope->where('waktu_publikasi', '<', $cutoff)
                    ->orWhere(fn (Builder $bulletin) => $bulletin->whereLike('sumber', 'BNPB%')
                        ->where(fn (Builder $archive) => $archive
                            ->whereLike('isi', '%ID kurasi internal:%')
                            ->orWhereNotNull('tanggal_kejadian'))));
            } elseif ($edition === 'terbaru') {
                $query->where('waktu_publikasi', '>=', $cutoff)
                    ->where(fn (Builder $scope) => $scope
                        ->whereNull('sumber')
                        ->orWhereNotLike('sumber', '%BNPB%')
                        ->orWhere(fn (Builder $bulletin) => $bulletin
                            ->whereLike('sumber', '%BNPB%')
                            ->whereNotLike('isi', '%ID kurasi internal:%')
                            ->whereNull('tanggal_kejadian')));
            }
        }

        $this->applyFilters($query, $filters);

        $items = $query->simplePaginate((int) ($filters['per_page'] ?? 20), ['*'], 'page', (int) ($filters['page'] ?? 1));

        return response()->json($response + [
            'data' => $items->getCollection()->map(fn (Berita $item) => $this->serialize($item, $cutoff, summary: true)),
            'meta' => [
                'edisi' => $edition,
                'current_page' => $items->currentPage(),
                'per_page' => $items->perPage(),
                'has_more' => $items->hasMorePages(),
            ],
        ]);
    }

    public function show(int $id): JsonResponse
    {
        $item = $this->publishedQuery()->find($id);

        if ($item === null) {
            return response()->json([
                'success' => false,
                'message' => 'Berita tidak ditemukan atau belum dipublikasikan.',
                'data' => null,
            ], 404);
        }

        return response()->json([
            'success' => true,
            'message' => 'Detail berita berhasil diambil.',
            'data' => $this->serialize($item, now()->subDays(30)),
        ]);
    }

    private function publishedQuery(): Builder
    {
        return Berita::query()
            ->where('status_publikasi', 'published')
            ->whereNotNull('waktu_publikasi')
            ->where('waktu_publikasi', '<=', now())
            ->where(function (Builder $query): void {
                $query->where('jenis_konten', '!=', 'peringatan')
                    ->orWhere(function (Builder $warningQuery): void {
                        $warningQuery->whereNotNull('waktu_berakhir')
                            ->where('waktu_berakhir', '>', now());
                    });
            });
    }

    /** @return array<string, mixed> */
    private function serialize(Berita $item, CarbonInterface $cutoff, bool $summary = false): array
    {
        $edition = match (true) {
            $item->jenis_konten === 'peringatan' => 'peringatan',
            $item->waktu_publikasi->lt($cutoff)
                || (Str::contains(Str::upper($item->sumber ?? ''), 'BNPB')
                    && (Str::contains($item->isi, 'ID kurasi internal:', ignoreCase: true)
                        || $item->tanggal_kejadian !== null)) => 'arsip',
            default => 'terbaru',
        };

        return [
            'id' => $item->id,
            'judul' => $item->judul,
            'kategori' => $item->kategori,
            'jenis_konten' => $item->jenis_konten,
            'edisi' => $edition,
            ...($summary
                ? ['ringkasan' => Str::limit(Str::squish($item->isi), 180)]
                : ['isi' => $item->isi]),
            'gambar' => $this->publicImageUrl($item->gambar, $item->id),
            'sumber' => $item->sumber,
            'sumber_id' => $item->sumber_id,
            'tingkat_kepentingan' => $item->tingkat_kepentingan,
            'url_sumber' => $item->url_sumber,
            'wilayah' => $item->wilayah,
            'waktu_publikasi' => $item->waktu_publikasi,
            'waktu_kejadian' => $item->waktu_kejadian,
            'tanggal_kejadian' => $item->tanggal_kejadian?->toDateString(),
            'tanggal_kejadian_selesai' => $item->tanggal_kejadian_selesai?->toDateString(),
            'waktu_berakhir' => $item->waktu_berakhir,
            'waktu_pengambilan' => $item->waktu_pengambilan,
            'status_publikasi' => $item->status_publikasi,
        ];
    }

    public function image(int $id): StreamedResponse
    {
        $item = $this->publishedQuery()->find($id);
        if ($item === null) {
            abort(404);
        }

        $path = $this->localImagePath($item->gambar);
        if ($path === null) {
            abort(404);
        }

        $disk = Storage::disk('public');
        if (! $disk->exists($path)) {
            abort(404);
        }

        $mimeType = $disk->mimeType($path);
        if (! in_array($mimeType, [
            'image/avif',
            'image/bmp',
            'image/gif',
            'image/jpeg',
            'image/png',
            'image/webp',
        ], true)) {
            abort(404);
        }

        return $disk->response(
            $path,
            null,
            ['X-Content-Type-Options' => 'nosniff'],
            'inline',
        );
    }

    /** @param array<string, mixed> $filters */
    private function applyFilters(Builder $query, array $filters): void
    {
        $search = trim((string) ($filters['q'] ?? ''));
        if ($search !== '') {
            $query->where(fn (Builder $scope) => $scope
                ->whereLike('judul', "%{$search}%")
                ->orWhereLike('isi', "%{$search}%")
                ->orWhereLike('kategori', "%{$search}%")
                ->orWhereLike('sumber', "%{$search}%")
                ->orWhereLike('wilayah', "%{$search}%"));
        }

        $category = trim((string) ($filters['kategori'] ?? ''));
        if ($category !== '') {
            $query->where('kategori', $category);
        }

        $region = trim((string) ($filters['wilayah'] ?? ''));
        if ($region !== '') {
            $this->applyRegionFilter($query, $region);
        }

        $from = trim((string) ($filters['mulai'] ?? ''));
        $to = trim((string) ($filters['selesai'] ?? ''));
        if ($from === '' && $to === '') {
            return;
        }

        $start = Carbon::parse($from !== '' ? $from : $to)->startOfDay();
        $end = Carbon::parse($to !== '' ? $to : $from)->endOfDay();
        if ($end->lt($start)) {
            [$start, $end] = [$end->copy()->startOfDay(), $start->copy()->endOfDay()];
        }

        $query->where(function (Builder $scope) use ($start, $end): void {
            $scope->whereBetween('waktu_kejadian', [$start, $end])
                ->orWhere(function (Builder $archive) use ($start, $end): void {
                    // Bulletin archives know only the event day, so match the
                    // overlap between the stored day range and the filter.
                    $archive->whereNotNull('tanggal_kejadian')
                        ->whereDate('tanggal_kejadian', '<=', $end->toDateString())
                        ->where(fn (Builder $days) => $days
                            ->where(fn (Builder $single) => $single
                                ->whereNull('tanggal_kejadian_selesai')
                                ->whereDate('tanggal_kejadian', '>=', $start->toDateString()))
                            ->orWhereDate('tanggal_kejadian_selesai', '>=', $start->toDateString()));
                });
        });
    }

    private function applyRegionFilter(Builder $query, string $region): void
    {
        $bare = trim((string) preg_replace('/^(kabupaten|kota|kecamatan)\s+/i', '', $region));
        $names = array_unique(array_filter([
            $region,
            $bare,
            "Kota {$bare}",
            "Kabupaten {$bare}",
            "Kecamatan {$bare}",
        ]));

        // Match whole region segments, like the shared client filter, so
        // "Padang" cannot match "Kabupaten Padang Pariaman".
        $query->where(function (Builder $scope) use ($names): void {
            foreach ($names as $index => $name) {
                $match = fn (Builder $part) => $part
                    ->whereLike('wilayah', $name)
                    ->orWhereLike('wilayah', "{$name},%")
                    ->orWhereLike('wilayah', "%, {$name}")
                    ->orWhereLike('wilayah', "%, {$name},%");

                $index === 0 ? $scope->where($match) : $scope->orWhere($match);
            }
        });
    }

    private function publicImageUrl(?string $image, int $id): ?string
    {
        $image = trim((string) $image);
        if ($image === '') {
            return null;
        }

        if (preg_match('/^[a-z][a-z0-9+.-]*:\/\//i', $image) === 1) {
            $scheme = strtolower((string) parse_url($image, PHP_URL_SCHEME));

            return in_array($scheme, ['http', 'https'], true) ? $image : null;
        }

        if ($this->localImagePath($image) === null) {
            return null;
        }

        return route('api.berita.image', ['id' => $id]);
    }

    private function localImagePath(?string $image): ?string
    {
        $image = trim((string) $image);
        if ($image === '' || preg_match('/^[a-z][a-z0-9+.-]*:\/\//i', $image) === 1) {
            return null;
        }

        $path = ltrim($image, '/');
        if (str_starts_with($path, 'storage/')) {
            $path = substr($path, strlen('storage/'));
        }

        $segments = explode('/', $path);
        foreach ($segments as $segment) {
            if ($segment === '' || $segment === '.' || $segment === '..'
                || preg_match('/^[A-Za-z0-9._-]+$/', $segment) !== 1) {
                return null;
            }
        }

        return implode('/', $segments);
    }
}
