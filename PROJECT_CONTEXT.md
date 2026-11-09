# FoodWise — Konteks Project

> Ringkasan keputusan dan riwayat. Source code terbaru tetap menjadi bukti kondisi aktual; verifikasi sebelum mengubah kode.

## Identitas dan tujuan
FoodWise adalah aplikasi Android Flutter untuk masyarakat umum dalam mengelola persediaan makanan rumah tangga, memantau kedaluwarsa, mengurangi makanan terbuang, dan mendapatkan bantuan informasi makanan. Penginputan manual penting. Aplikasi dirancang offline-first. FoodWise adalah project terpisah dari Homely; jangan menimpa atau menggabungkan keduanya.

## Stack dan arsitektur yang dipilih
- Flutter/Dart, Android, VS Code.
- SQLite/sqflite sebagai penyimpanan lokal dan sumber data operasional offline-first.
- Supabase Auth + PostgreSQL + Row Level Security untuk akun dan cloud.
- Custom repository/sync service untuk sinkronisasi dua arah.
- Gemini API melalui backend/proxy aman.
- GitHub untuk version control.
- Local notifications untuk pengingat.
Pengguna tidak menggunakan Android Studio.

Alur konseptual: UI → Repository → SQLite lokal. Sync Service mengirim perubahan lokal ke Supabase dan menarik perubahan cloud. AI Service berkomunikasi dengan backend aman yang meneruskan permintaan ke Gemini. Detail implementasi harus diperiksa dan disepakati sebelum coding.

## Database — catatan historis, wajib diverifikasi
- Database lokal pernah bernama `foodwise.db`, akses melalui `DatabaseHelper.instance`, menggunakan sqflite.
- Foreign keys pernah diaktifkan dengan `PRAGMA foreign_keys = ON`.
- Schema version pernah v2, kemudian v3 disebut pada diskusi. Versi aktual belum diketahui.
- Tabel yang pernah ada/dibahas: `food_categories`, `food_items`, `food_batches`, `waste_records`; pastikan kondisi aktual.
- Batch aktif pernah menggunakan `is_archived = 0`.
- Unit yang pernah digunakan: pcs, butir, bungkus, botol, kaleng, kg, g, liter, ml.
- Delapan kategori awal pernah disediakan.
Jangan menganggap ini schema final. Baca file aktual, model, migration, query, dan pemanggilnya.

Rencana sync yang perlu dirancang: pertahankan integer ID lokal bila memungkinkan; tambahkan UUID sync identity jika disetujui; ownership `user_id`; timestamp update; tombstone untuk delete; antrean sync; kebijakan konflik; retry; dan isolasi data antar-akun. Kategori default dan kategori buatan pengguna perlu dibedakan. Jangan sampai data akun lain terlihat setelah logout.

## UI/UX dan desain
Catatan tema sebelumnya: seed `#2E7D32`, background `#F7F9F5`, Material 3, tampilan sederhana dan tidak terlalu banyak warna. Verifikasi token final di Figma.
Figma FoodWise adalah sumber kebenaran desain final. Lihat `DESIGN_GUIDE.md` dan folder `design/figma/`. Jangan mengarang layout atau mengganti desain dengan template generik.

Navigasi utama yang direncanakan: Beranda, Kategori, Scan (aksi tengah), Stok, Statistik. Pengaturan dan Riwayat Sampah merupakan akses pendukung sesuai Figma.
Aksi cepat Beranda: Tambah Makanan, Scan Makanan, Gunakan Makanan, Catat Sampah.

## Fitur
Fitur utama:
1. Manajemen stok makanan dan batch.
2. Pemantauan kedaluwarsa/rekomendasi konsumsi dan pengingat.
3. Catat sampah: jumlah, satuan, alasan, estimasi harga/kerugian.
4. Statistik stok dan food waste.
5. Akun dan sinkronisasi lokal-cloud.

Fitur pendukung:
- Kategori.
- Riwayat sampah.
- Pengaturan.
- Gemini AI: identifikasi makanan dari gambar, rekomendasi penyimpanan, informasi awal dari deskripsi bau/tekstur/tampilan pengguna.
AI hanya memberi informasi awal, bukan jaminan keamanan pangan.

## Milestone yang diketahui
- Malam 2: CRUD tambah/edit/hapus makanan dan perilaku batch stok pernah dinyatakan selesai.
- Malam 4: ringkasan stok Beranda (Makanan Terdaftar, Makanan dengan Stok, Perlu Perhatian) pernah dinyatakan selesai; overflow pernah diperbaiki.
- Malam 5: Gunakan Makanan mulai dikerjakan; tombol disabled saat quantity <= 0 dan fungsi `_gunakanBatch` pernah dibuat. Pernah ada laporan log/error setelah Batal/Gunakan meski aksi tampak berhasil; stack trace aktual belum dikonfirmasi.
- Status Malam 1 dan 3 serta semua kondisi terbaru wajib diverifikasi dari source code.

## Lingkungan yang pernah digunakan (verifikasi)
Windows 11 25H2; laptop Axioo Hype 7 AMD X8; Flutter 3.47.5; Dart 3.13.4; Flutter SDK `C:\src\flutter`; Android SDK `C:\Android\Sdk`; JDK 17 Eclipse Adoptium; emulator `FoodWise_Pixel`, Android 16 API 36, device `emulator-5554`. Versi dan path dapat berubah. Workflow VS Code, tanpa Android Studio.

## Cara berkolaborasi
Pengguna ingin pengerjaan bertahap dan konsisten. Jangan memulai malam berikutnya tanpa persetujuan eksplisit. Jangan mengubah arsitektur, desain, atau pola kode sepihak. Jelaskan file dan alasan perubahan. Jika ada bug, selesaikan dahulu. Jangan sering meminta screenshot jika tidak diperlukan. Tanyakan sebelum mengambil inisiatif yang mengubah arah.

## Hal yang belum dilengkapi
- Link Figma final dan akses.
- Export/screenshot semua halaman dan komponen.
- Struktur folder dan kondisi source code aktual.
- Schema SQLite dan versi aktual.
- Fitur yang benar-benar selesai.
- Flow auth, kebijakan data lokal saat logout, dan konflik sync.
- Backend/proxy Gemini dan deployment.
