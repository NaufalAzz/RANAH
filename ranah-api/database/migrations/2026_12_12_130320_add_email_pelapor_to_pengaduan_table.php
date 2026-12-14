<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('pengaduan', function (Blueprint $table) {
            $table->string('nomor_telepon', 30)->nullable()->change();
            $table->string('email_pelapor', 254)->nullable();
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        if (DB::table('pengaduan')->whereNotNull('email_pelapor')->exists()) {
            throw new RuntimeException('Rollback akan menghapus email pelapor. Gunakan perbaikan maju atau pulihkan cadangan.');
        }
        Schema::table('pengaduan', function (Blueprint $table) {
            $table->string('nomor_telepon', 30)->nullable(false)->change();
            $table->dropColumn('email_pelapor');
        });
    }
};
