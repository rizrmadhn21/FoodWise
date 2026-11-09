# Instruksi Codex — FoodWise

Baca file ini, `PROJECT_CONTEXT.md`, `ROADMAP.md`, dan `DESIGN_GUIDE.md` sebelum bekerja.

## Misi
Lanjutkan project FoodWise yang sudah ada. FoodWise adalah aplikasi Android Flutter untuk mengelola stok makanan rumah tangga, memantau kedaluwarsa, mengurangi food waste, dan menyediakan bantuan informasi berbasis AI. Jangan membuat ulang project atau mengganti arah produk.

## Persetujuan dan komunikasi (WAJIB)
- Komunikasi dengan pengguna dalam Bahasa Indonesia.
- Jangan mulai coding atau mengerjakan malam berikutnya tanpa persetujuan eksplisit pengguna, misalnya: "Oke, gas Malam 6".
- Sebelum perubahan yang berdampak pada arsitektur, database, UI utama, dependensi, navigasi, atau alur fitur: jelaskan rencana dan minta persetujuan.
- Jika permintaan ambigu atau keputusan penting belum jelas, berhenti dan tanyakan. Jangan menebak.
- Jangan menambahkan fitur, paket, refactor, abstraksi, atau desain baru atas inisiatif sendiri.
- Untuk perubahan kecil yang jelas dan sudah disetujui, kerjakan secukupnya. Jika menemukan kebutuhan di luar lingkup, berhenti dan minta izin.
- Sebelum mengedit, sebutkan file yang akan diubah dan alasannya. Sesudahnya, laporkan file yang berubah, hasil `flutter analyze`/test, dan hal yang belum selesai.
- Jangan mengklaim test/build berhasil jika belum dijalankan.

## Konsistensi kode
- Source code terbaru adalah acuan kondisi aktual. Dokumen konteks hanya ringkasan historis dan rencana.
- Pertahankan pola folder, penamaan, widget, theme, helper/repository, dan gaya implementasi yang sudah ada.
- Sebelum membuat class/file baru, cari apakah fungsi serupa sudah ada.
- Jangan rewrite fitur yang sudah berjalan jika perubahan kecil cukup.
- Jangan rename/hapus file, class, variabel, route, tabel, atau kolom tanpa persetujuan.
- Hindari refactor besar dan duplikasi logic.
- Jika dokumentasi bertentangan dengan kode, laporkan perbedaannya; jangan otomatis melakukan migrasi/perubahan besar.

## Stack yang disepakati
- Flutter/Dart, Android, workflow VS Code + Flutter SDK.
- Pengguna tidak menggunakan Android Studio; jangan jadikan Android Studio prasyarat.
- SQLite melalui sqflite sebagai penyimpanan lokal/offline-first.
- Supabase untuk Auth, PostgreSQL, RLS, dan cloud sync.
- Gemini API melalui backend/proxy yang aman.
- GitHub untuk version control.
Jangan mengganti stack tanpa izin.

## Database dan keamanan
- Periksa schema version dan `DatabaseHelper` aktual sebelum menyentuh database.
- Jangan drop/recreate database atau mengganti primary key/foreign key secara sepihak.
- Buat migration bertahap yang menjaga data lama.
- Pertahankan integer ID lokal jika memungkinkan; UUID sync identity dapat ditambahkan setelah desain disetujui.
- Pertimbangkan `user_id`, `updated_at`, tombstone/soft delete, retry queue, konflik sync, dan isolasi data antar-akun.
- Terapkan RLS di Supabase. Jangan mengandalkan filter UI.
- Jangan pernah memasukkan Supabase `service_role` key, secret Gemini, token, password, atau keystore ke Flutter client, Git, atau log.
- Pastikan data akun sebelumnya tidak terlihat setelah logout/pergantian akun.

## Figma adalah sumber kebenaran UI/UX
- Desain final wajib mengikuti Figma FoodWise yang disediakan pengguna.
- Periksa `DESIGN_GUIDE.md`, `design/figma/`, screenshot/export, dan link Figma sebelum mengubah UI.
- Jangan mengarang warna, ukuran, spacing, typography, ikon, layout, navigasi, atau interaksi bila referensi tersedia.
- Jangan mengganti desain dengan template Flutter generik atau Material default.
- Jika Figma belum tersedia/tidak dapat diakses/tidak jelas, minta link atau export. Jangan menebak.
- Jika UI existing berbeda dari Figma, laporkan dan minta keputusan sebelum mengubah.
- Jaga konsistensi seluruh halaman dan state: loading, empty, error, disabled, success, dialog, dan navigasi.

## Hirarki fitur dan navigasi
Navigasi utama yang direncanakan:
1. Beranda
2. Kategori
3. Scan (aksi utama di tengah)
4. Stok
5. Statistik

Pengaturan dan Riwayat Sampah adalah fitur pendukung; lokasi aksesnya mengikuti Figma.

Aksi cepat Beranda:
- Tambah Makanan
- Scan Makanan
- Gunakan Makanan
- Catat Sampah

Fitur utama:
- Pengelolaan stok dan batch.
- Pemantauan kedaluwarsa dan notifikasi.
- Pencatatan makanan terbuang.
- Statistik stok dan food waste.
- Akun dan sinkronisasi lokal-cloud.

Fitur pendukung:
- Kategori.
- Riwayat sampah.
- Pengaturan.
- Gemini AI: identifikasi makanan, saran penyimpanan, informasi awal dari deskripsi sensorik.

AI tidak boleh menjamin makanan aman/tidak aman hanya berdasarkan foto atau deskripsi.

## Alur kerja per malam
1. Baca roadmap dan periksa status kode/Git.
2. Pastikan target malam telah disetujui pengguna.
3. Sampaikan rencana dan file yang akan disentuh.
4. Implementasikan hanya target tersebut.
5. Jalankan `dart format` pada file terkait bila sesuai.
6. Jalankan `flutter analyze`, test relevan, dan uji emulator jika tersedia.
7. Perbaiki error yang disebabkan perubahan sesi.
8. Laporkan hasil. Jangan lanjut ke malam berikutnya tanpa izin.

Jangan menjalankan perintah destruktif seperti `flutter clean` sebagai rutinitas; jelaskan alasan dan minta izin bila berisiko.

## Audit pertama
Saat pertama membuka project, jangan edit apa pun. Periksa struktur folder, pubspec, entry point, theme, navigasi, database/schema, model, screen, service, status Git, dan referensi Figma. Bandingkan dengan dokumen konteks, lalu laporkan temuan dan pertanyaan. Tunggu persetujuan.
