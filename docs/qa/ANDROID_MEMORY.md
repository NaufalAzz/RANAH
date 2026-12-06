# Gradle Android pada laptop RAM terbatas

Checkpoint 6 Desember 2026. Lingkup perubahan hanya konfigurasi build, audit konfigurasi dan dokumentasi. Source aplikasi, UI, database, dependency, fitur Suara, wrapper Gradle dan data HP tidak diubah pada tahap ini. Tidak reinstall Flutter, menghapus seluruh cache, atau push.

## Penyebab crash

`ranah_mobile/android/hs_err_pid1168.log` mencatat OpenJDK 25.0.3, Gradle 9.3.1, AMD Ryzen 5 5500U/12 logical CPU, fisik 7502 MiB. JVM gagal mengalokasikan native arena 1.092.440 byte pada C2 compiler thread; ini bukan laporan `Java heap space`.

Argumen crash: `-Xmx8G`, `-XX:MaxMetaspaceSize=4G`, code cache 512 MiB. Saat snapshot crash RAM bebas 508 MiB, total kapasitas commit/pagefile 23502 MiB dengan sisa 449 MiB, private commit proses sekitar 3164 MiB. Batas heap/metaspace adalah batas maksimum, bukan bukti semuanya telah dialokasikan. Konfigurasi terlalu besar mengurangi ruang untuk native memory, thread, Flutter/Dart, IDE dan OS. Menaikkan heap tidak menyelesaikan tekanan native/commit ini.

Pada awal pekerjaan, working tree sudah memiliki profil 1536/512/128 MiB, satu worker, parallel/daemon nonaktif dan Kotlin in-process. Profil itu dipertahankan; tahap ini menambahkan `ActiveProcessorCount=2`, memverifikasi parameter efektif dan menjalankan build bertahap. Perubahan wrapper berupa baris kosong yang sudah ada tidak disentuh.

## Konfigurasi proyek yang dipakai

File: `ranah_mobile/android/gradle.properties`.

```properties
org.gradle.jvmargs=-Xmx1536m -XX:MaxMetaspaceSize=512m -XX:ReservedCodeCacheSize=128m -XX:ActiveProcessorCount=2 -Dfile.encoding=UTF-8
org.gradle.parallel=false
org.gradle.workers.max=1
org.gradle.daemon=false
kotlin.compiler.execution.strategy=in-process
```

| Parameter | Alasan |
| --- | --- |
| Heap 1536 MiB | Menyisakan ruang di luar heap pada mesin sekitar 7,3 GiB RAM fisik |
| Metaspace 512 MiB | Membatasi metadata kelas tanpa batas 4 GiB sebelumnya |
| Code cache 128 MiB | Membatasi area JIT; tidak menonaktifkan JIT |
| ActiveProcessorCount 2 | JVM tidak menentukan default GC/compiler thread berdasarkan semua 12 logical CPU |
| Worker 1; parallel false | Menghindari task/modul Gradle berat berjalan bersamaan |
| Daemon false | Tidak mempertahankan daemon build RANAH setelah build selesai |
| Kotlin in-process | Kompilasi Kotlin memakai JVM Gradle, tanpa heap Kotlin daemon tambahan |

Gradle tetap dapat membuat **single-use daemon** untuk menjalankan JVM dengan argumen yang sesuai, lalu menghentikannya setelah build. Munculnya proses bernama GradleDaemon bukan bukti `daemon=false` diabaikan. Tidak menambahkan `kotlin.daemon.jvmargs` karena strategi in-process tidak memerlukan JVM Kotlin terpisah. Nilai `android.useAndroidX`, `android.newDsl` dan `android.builtInKotlin` yang ada dipertahankan.

## Audit konfigurasi global

- Gradle User Home aktif: `C:\Users\user\.gradle`; tidak ditemukan `gradle.properties`, `init.gradle`, `init.gradle.kts`, atau script `init.d` di lokasi tersebut pada pemeriksaan.
- Tidak ditemukan `gradle.properties` instalasi pada distribusi wrapper 9.3.1 yang diperiksa, maupun daemon JVM criteria di proyek.
- Pemeriksaan environment process/user/machine untuk `JAVA_HOME`, `GRADLE_USER_HOME`, `JAVA_OPTS`, `GRADLE_OPTS`, `JAVA_TOOL_OPTIONS`, `JDK_JAVA_OPTIONS`, `_JAVA_OPTIONS` tidak menemukan override memori. `JAVA_HOME` ditetapkan hanya untuk sesi verifikasi ke JBR Android Studio, bukan konfigurasi global Windows.
- JDK build terverifikasi: `C:\Program Files\Android\Android Studio\jbr`, OpenJDK **25.0.3**. Wrapper tetap **9.3.1**, AGP/dependency tidak diubah.
- `gradlew --status` sebelum build: tidak ada daemon 9.3.1 aktif. Sejumlah daemon Gradle versi lain diluncurkan ekstensi Java VS Code dengan JDK terpisah; tidak dihentikan karena mungkin milik workspace lain. Proses tersebut dapat tetap memakai RAM, tetapi bukan override konfigurasi build RANAH.

Properti pada Gradle User Home memiliki prioritas di atas file proyek; CLI/system property juga dapat mengubah konfigurasi. Periksa lagi setelah mengganti terminal/IDE, Gradle User Home atau opsi peluncuran. Rujukan: [Gradle build environment](https://docs.gradle.org/9.3.1/userguide/build_environment.html), [Gradle daemon](https://docs.gradle.org/9.3.1/userguide/gradle_daemon.html), [Kotlin execution strategy](https://kotlinlang.org/docs/compiler-execution-strategy.html).

## Build bertahap dan audit

Tutup build berat lain sebelum mulai. Jangan menjalankan Gradle, build web, seluruh suite Flutter dan browser testing bersamaan pada laptop ini. Tidak perlu `flutter clean`, uninstall aplikasi atau menghapus cache untuk memakai properti baru.

```powershell
cd C:\laragon\www\RANAH\ranah_mobile\android
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
.\gradlew.bat --status

# Tahap 1: properti proyek diperiksa dari dalam JVM build, tanpa override heap CLI
.\gradlew.bat :app:compileDebugKotlin --offline `
  --init-script ..\..\scripts\gradle-memory-audit.init.gradle --info

# Tunggu tahap 1 selesai sebelum tahap 2
cd ..
flutter build apk --debug --no-pub --target-platform android-arm64 `
  --dart-define=RANAH_API_BASE_URL=http://127.0.0.1:8000/api --verbose
```

`--offline` memerlukan cache dependency yang sudah tersedia. `--no-pub` memakai resolusi dependency yang ada; jika checkout baru belum disiapkan, jalankan `flutter pub get` dahulu, secara terpisah. Jangan menyalin override lama `-Dorg.gradle.jvmargs=-Xmx8G` ke perintah build.

`scripts/gradle-memory-audit.init.gradle` mencetak hanya flag memori dan konfigurasi build yang relevan dengan awalan `RANAH_MEMORY`, lalu menolak profil yang tidak sesuai. Audit dibatasi pada root Android RANAH agar included build SDK Flutter tidak salah dianggap memiliki properti proyek aplikasi. Audit tidak mengubah argumen JVM, task aplikasi atau nilai properti.

Tahap 1 aktual **BUILD SUCCESSFUL dalam 1m51s**, 117 task (6 dieksekusi/111 up-to-date), termasuk `:app:compileDebugKotlin` dieksekusi. Profil terkonfirmasi di JVM: max heap 1536 MiB, processor 2, worker 1, parallel false, daemon property false dan Kotlin in-process. Log `qa-results/memory-kotlin.log`. Percobaan audit pertama berhenti karena pemeriksaan juga mengenai included build SDK yang tidak memiliki properti aplikasi; scope diperbaiki, log awal tetap di `memory-audit-initial.log`. Kegagalan audit itu bukan hasil build yang dihitung PASS.

Tahap 2 melalui Flutter: proses Gradle PID 9652 teramati memakai `-Xmx1536m -XX:MaxMetaspaceSize=512m -XX:ReservedCodeCacheSize=128m -XX:ActiveProcessorCount=2`. `jcmd VM.flags` mengonfirmasi heap **1610612736**, metaspace **536870912**, code cache **134217728** byte. Bukti `qa-results/memory-flutter-jvm-process.json` dan `memory-flutter-vm-flags.log`. Tidak memakai `-Dorg.gradle.jvmargs`, `--max-workers` atau override batas lain pada CLI untuk memaksakan hasil.

Tahap 2 aktual **BUILD SUCCESSFUL dalam 2m4s**, 387 task (19 dieksekusi/368 up-to-date); Flutter selesai 127,011 detik dengan exit code 0. APK `ranah_mobile/build/app/outputs/flutter-apk/app-debug.apk` berukuran **99.027.741 byte**, timestamp 6 Desember 2026 **17:47:19 WIB**, SHA-256 `4395DA3FD18D9A075CD324A88D19E389EA8B46F778B431C7C3DBFE7F86F5C322`. Bukti `qa-results/memory-flutter-apk.log` dan `memory-apk.json`. Ini build incremental memakai cache yang dipertahankan, bukan benchmark clean build atau perbandingan kecepatan dengan build sebelumnya.

Log tahap 1 juga mencatat `Finished executing kotlin compiler using IN_PROCESS strategy`, sehingga strategi Kotlin bukan hanya nilai properti. Proses single-use Gradle PID 9652 sudah berakhir setelah build. Tidak terjadi native/heap OOM pada dua tahap yang berhasil. Warning Kotlin/AGP dan Gradle deprecated tetap dicatat, tidak disembunyikan atau diperbaiki dengan pergantian dependency.

File yang diubah pada tahap ini: `ranah_mobile/android/gradle.properties`, helper baru `scripts/gradle-memory-audit.init.gradle`, dokumen ini, petunjuk `RUNNING_TESTS.md`, `BUILD_WARNINGS.md`, serta perintah build dalam `docs/voice/ANDROID_STT_FIX.md` agar tidak menimpa batas proyek melalui CLI. Pemeriksaan whitespace pada file tahap ini bersih. `git diff --check` seluruh working tree masih mendeteksi baris kosong EOF pada wrapper yang sudah ada sebelum pekerjaan ini; wrapper tidak disentuh.

## Menjalankan pada HP

Setelah build berhasil, jalankan normal dengan profil proyek yang sama. USB reverse dipakai hanya jika API laptop memang mendengarkan port 8000:

```powershell
cd C:\laragon\www\RANAH\ranah_mobile
$env:JAVA_HOME = 'C:\Program Files\Android\Android Studio\jbr'
$adb = "$env:LOCALAPPDATA\Android\sdk\platform-tools\adb.exe"
& $adb devices
& $adb reverse tcp:8000 tcp:8000
$ranahDevice = 'ID_DARI_ADB_DEVICES'
flutter run -d $ranahDevice --no-pub `
  --dart-define=RANAH_API_BASE_URL=http://127.0.0.1:8000/api
```

Ganti ID perangkat. Restart penuh proses Flutter setelah perubahan konfigurasi build; hot reload/restart aplikasi saja bukan verifikasi argumen JVM Gradle baru. Tahap optimasi ini tidak menginstal/menghapus aplikasi atau menguji ucapan/panggilan nyata. Tidak mengubah pagefile Windows. Tutup workspace/build IDE yang tidak digunakan bila tekanan RAM/commit masih tinggi; profil ini bukan jaminan bebas OOM untuk semua beban sistem.

## Baseline QA

Baseline terakhir tetap **629 PASS, 0 FAIL, 10 SKIP** pada [TEST_RESULTS](TEST_RESULTS.md) dan [hasil Suara](VOICE_TEST_RESULTS.md). Tidak ada perubahan source aplikasi/test atau dependency pada tahap memori ini. Suite 629 kasus tidak dinyatakan telah dijalankan ulang: verifikasi tahap ini adalah kompilasi, build APK, dan parameter JVM efektif. Tidak menghapus tes atau mengubah SKIP menjadi PASS.
