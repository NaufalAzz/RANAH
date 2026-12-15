<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('berita', function (Blueprint $table) {
            // Bulletin archives know the event day but not the clock time, so
            // these stay separate from waktu_kejadian instead of faking midnight.
            $table->date('tanggal_kejadian')->nullable()->after('waktu_kejadian');
            $table->date('tanggal_kejadian_selesai')->nullable()->after('tanggal_kejadian');
        });

        $this->backfillFromBulletinBody();
    }

    public function down(): void
    {
        Schema::table('berita', function (Blueprint $table) {
            $table->dropColumn(['tanggal_kejadian', 'tanggal_kejadian_selesai']);
        });
    }

    private function backfillFromBulletinBody(): void
    {
        DB::table('berita')
            ->whereNull('tanggal_kejadian')
            ->select(['id', 'isi'])
            ->orderBy('id')
            ->chunkById(200, function ($rows): void {
                foreach ($rows as $row) {
                    $start = $this->bulletinDate($row->isi, 'Tanggal kejadian menurut buletin');
                    if ($start === null) {
                        continue;
                    }
                    DB::table('berita')->where('id', $row->id)->update([
                        'tanggal_kejadian' => $start,
                        'tanggal_kejadian_selesai' => $this->bulletinDate($row->isi, 'Tanggal akhir kejadian menurut buletin'),
                    ]);
                }
            });
    }

    private function bulletinDate(string $body, string $label): ?string
    {
        return preg_match('/'.$label.': (\d{4}-\d{2}-\d{2})/', $body, $match) === 1
            ? $match[1]
            : null;
    }
};
