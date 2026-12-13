# Roadmap FoodWise

Roadmap ini disusun ulang berdasarkan source code setelah initial commit dan 29 ekspor Figma yang tersedia. Estimasi satu malam adalah sekitar 4–6 jam; estimasi dapat berubah setelah pengujian dan keputusan eksternal tersedia. Malam 1–12 adalah target utama, sedangkan malam 13–15 merupakan buffer dan pengembangan lanjutan. Tidak semua fitur cloud dan AI dijanjikan selesai dalam 15 malam.

## Baseline dan keputusan yang berlaku

- FoodWise adalah aplikasi Flutter Android dengan SQLite/sqflite sebagai penyimpanan lokal offline-first. Schema SQLite aktual saat penyusunan roadmap adalah versi 3.
- Source sudah menyediakan CRUD makanan, pengelolaan batch, status kedaluwarsa di daftar/ringkasan, gunakan makanan, pencatatan sampah, riwayat sampah, dan statistik sampah. Malam terkait berfokus pada pengujian, perbaikan temuan, dan penyelarasan Figma; jangan membangun ulang fungsi yang sudah ada.
- Test, analisis, dan alur perangkat belum menjadi bukti bahwa fitur yang ada bebas bug. Test widget saat ini masih mengharapkan halaman pemeriksaan database lama.
- Dua puluh sembilan ekspor di `design/figma/` adalah acuan desain saat ini. Jika ekspor tidak menjelaskan interaksi, navigasi, atau state, minta konfirmasi pengguna sebelum mengimplementasikannya.
- Navigasi utama mengikuti Figma: Beranda, Kategori, Scan sebagai aksi utama di tengah, Stok, dan Statistik. Riwayat Sampah adalah layar sekunder. Pengaturan diakses lewat ikon pengaturan/profil, bukan bottom navigation.
- Nama kategori pada Figma digunakan untuk tampilan. Jangan langsung mengganti data kategori lama di SQLite; tentukan pemetaan dan migration aman lebih dahulu.
- Logout tidak menghapus data lokal secara otomatis. Isolasi data saat login, logout, atau berganti akun wajib dirancang agar data tidak bocor atau tercampur.
- Email/password adalah prioritas autentikasi awal. Google sign-in merupakan pengembangan berikutnya.
- Jadwal notifikasi awal: 3 hari sebelum, 1 hari sebelum, dan hari-H pukul 09.00. Pengguna dapat mengubah pengaturan tersebut.
- Gemini hanya menyampaikan informasi awal. Foto atau deskripsi tidak boleh dijadikan dasar untuk menjamin makanan aman atau tidak aman.

## Malam 1–12: target utama

| Malam | Fokus dan tujuan | Ruang lingkup | Dependensi | Kriteria keberhasilan |
|---:|---|---|---|---|
| 1 | Stabilisasi baseline lokal | Uji alur makanan, kategori, batch, kedaluwarsa, gunakan, catat sampah, riwayat, dan statistik. Perbaiki hanya bug yang dapat direproduksi; selaraskan test lama dengan perilaku aplikasi yang disepakati. | Tidak ada; mulai dengan audit source, status Git, dan database aktual. | Test relevan dan `flutter analyze` selesai dengan hasil dilaporkan; alur utama lulus pada kasus normal dan batas yang diuji; tidak ada regresi data lokal. |
| 2 | Navigasi utama dan Beranda | Susun lima tujuan sesuai Figma, pindahkan Riwayat Sampah menjadi akses sekunder, dan selaraskan struktur Beranda serta aksi cepat yang memang terlihat pada ekspor. Sambungkan aksi Scan ketika screen Scan tersedia di Malam 11. | Hasil konfirmasi flow Figma jika interaksi/entry point tidak jelas; baseline Malam 1. | Urutan navigasi sesuai keputusan; Riwayat Sampah bukan tab; aksi Beranda yang tersedia menuju alur yang benar; tujuan Scan tersambung saat screen-nya selesai. |
| 3 | Kategori | Selaraskan daftar dan detail kategori. Gunakan label Figma pada tampilan tanpa mengganti nama/relasi data SQLite sebelum mapping dan migration disetujui. | Pemetaan kategori lama ke label Figma harus diputuskan sebelum perubahan yang menyentuh data. | Kategori dan jumlah item ditampilkan konsisten; data lama tetap dapat dibaca; mapping terdokumentasi dan tidak mengubah relasi secara diam-diam. |
| 4 | Stok dan detail makanan | Selaraskan daftar stok, pencarian/filter/status, ringkasan item, detail makanan, dan daftar batch dengan ekspor Figma. | Navigasi Malam 2 dan keputusan kategori Malam 3. | Daftar dan detail menampilkan stok/batch serta kedaluwarsa dengan benar; state kosong/error dan overflow diperiksa. |
| 5 | Form makanan dan batch | Sempurnakan form tambah/edit dan batch pertama, termasuk validasi, satuan, tanggal pembelian/kedaluwarsa, harga, serta catatan. Pertahankan perilaku CRUD yang sudah ada. | Keputusan mapping kategori; screen stok/detail Malam 4. | Data baru dan edit tersimpan dengan benar; validasi jumlah/tanggal bekerja; data lama tetap utuh. |
| 6 | Gunakan makanan dan catat sampah | Selaraskan dialog/alur Gunakan dan Catat Sampah. Verifikasi Batal, jumlah/satuan, stok tidak cukup, estimasi kerugian, dan konsistensi transaksi stok-log. | Baseline data/batch dari Malam 1 dan screen detail/form Malam 4–5. | Batal tidak mengubah data; konfirmasi memperbarui stok secara benar; log sampah dan pengurangan stok konsisten; error ditampilkan dengan jelas. |
| 7 | Riwayat dan statistik sampah | Selaraskan riwayat dan statistik yang sudah tersedia. Atur akses Riwayat Sampah sebagai layar sekunder dan cocokkan isi statistik dengan ekspor. | Pencatatan sampah stabil pada Malam 6; entry point sekunder mengikuti Figma/konfirmasi pengguna. | Riwayat dan agregat cocok dengan data tersimpan; filter periode, empty state, dan akses dari lokasi sekunder diuji. |
| 8 | Notifikasi kedaluwarsa | Implementasikan notifikasi lokal dan pengaturan aktif/nonaktif, jadwal 3 hari, 1 hari, hari-H pukul 09.00, izin OS, serta perubahan jadwal saat data batch berubah. | Tanggal kedaluwarsa dan status batch dari Malam 4; detail perilaku izin mengikuti Android dan Figma. | Notifikasi terjadwal pada waktu yang benar, dapat diubah/dinonaktifkan, dan diuji pada perangkat; kegagalan izin ditangani dengan jelas. |
| 9 | Onboarding dan UI akun | Selaraskan onboarding, profil/pengaturan, privasi, serta layar UI login/daftar/reset/logout sesuai ekspor. Pada tahap ini fokus pada UI dan flow; autentikasi nyata dikerjakan Malam 10. | Konfirmasi ekspor dan entry point profil/pengaturan; hasil navigasi Malam 2. | Screen dan navigasi mengikuti acuan; mode lokal dijelaskan; UI tidak mengklaim akun atau sinkronisasi aktif sebelum integrasi. |
| 10 | Integrasi autentikasi Supabase | Hubungkan email/password ke Supabase Auth, termasuk registrasi, login, logout, reset password, dan pengelolaan sesi. Google sign-in tidak termasuk target awal. | UI Malam 9; Supabase project/config dan aturan akun siap; kebijakan data lokal saat login/ganti akun disetujui. | Flow Auth dan error jaringan diuji; logout tidak menghapus data lokal; pergantian akun tidak menampilkan data akun lain. |
| 11 | Scan lokal dan riwayat scan | Implementasikan kamera/galeri, izin, preview, penyimpanan riwayat scan lokal, dan navigasi dari aksi Scan. Jangan menyatakan hasil AI tersedia sebelum backend/integrasi AI siap. | Screen Scan pada ekspor; keputusan penyimpanan, retensi, dan privasi foto; migration SQLite bertahap dari schema aktual. | Foto dapat diambil/dipilih dan preview berjalan; riwayat lokal konsisten setelah aplikasi dibuka ulang; penolakan izin dan error ditangani; tidak ada klaim keamanan pangan. |
| 12 | Persiapan cloud | Rancang skema cloud, ownership per akun, RLS, pemetaan ID lokal/cloud, serta strategi migration yang menjaga data lokal. Siapkan desain dan artefak yang disetujui; jangan memaksakan sinkronisasi penuh pada malam ini. | Auth Malam 10; keputusan tentang data lokal, kategori default/custom, dan pemetaan ID; Supabase project tersedia. | Skema dan kebijakan RLS ditinjau; akses lintas akun tertutup; strategi migration/rollback menjaga data; cakupan sync berikutnya dan aturan konflik disepakati. |

## Malam 13–15: buffer dan pengembangan lanjutan

| Malam | Fokus dan tujuan | Ruang lingkup | Dependensi | Kriteria keberhasilan |
|---:|---|---|---|---|
| 13 | Sinkronisasi offline-first bertahap | Implementasikan vertical slice sync berdasarkan skema yang disetujui: antrean perubahan lokal, retry, deduplikasi, upload/download untuk cakupan data yang dipilih, dan kebijakan konflik awal. Pertahankan SQLite sebagai sumber kerja offline. | Malam 12; RLS tervalidasi; ownership, ID, timestamp/tombstone, konflik, dan perilaku ganti akun disetujui. | Putus-sambung jaringan tidak menghilangkan perubahan; retry tidak membuat duplikat; data tetap terisolasi; konflik tercatat dan ditangani sesuai kebijakan. Perluasan semua tabel dapat dilanjutkan di luar buffer. |
| 14 | Gemini melalui backend aman | Siapkan atau integrasikan backend/proxy Gemini untuk use case yang diprioritaskan, seperti asisten penyimpanan atau informasi awal dari deskripsi. Jangan menyimpan secret Gemini di aplikasi Flutter. | Keputusan platform/deployment backend, konfigurasi secret, privasi dan retensi data; UI AI pada ekspor. | Permintaan AI melewati backend; secret tidak ada di client/log/repository; timeout/error ditangani; respons menyatakan AI bukan penentu keamanan pangan. |
| 15 | Integrasi lanjutan dan pengujian akhir | Hubungkan hasil AI ke flow scan/riwayat bila dependensi siap; jalankan regresi lokal, akun, notifikasi, sync, privasi, keamanan konfigurasi, dan build Android untuk cakupan yang benar-benar selesai. | Malam 1–14 sesuai fitur yang masuk rilis; perangkat dan layanan eksternal tersedia. | Hasil test/build dilaporkan apa adanya; isu blocker diperbaiki atau dicatat; rilis hanya direkomendasikan bila alur dan keamanan yang disepakati lulus. Pekerjaan yang belum aman dilanjutkan setelah Malam 15. |

## Ketergantungan dan keputusan yang harus dikonfirmasi

- Sebelum Malam 3, sepakati mapping label Figma ke kategori lama serta apakah kategori default dan buatan pengguna memiliki perlakuan berbeda.
- Sebelum Malam 2/7/9, konfirmasi interaksi atau state yang tidak dapat dipastikan dari 29 ekspor, termasuk entry point sekunder Riwayat Sampah dan Pengaturan/profil.
- Sebelum Malam 10/12/13, sepakati bagaimana data lokal diperlakukan saat login pertama, logout, dan pergantian akun; logout tidak menghapus data lokal otomatis.
- Sebelum Malam 11, sepakati penyimpanan foto, lokasi file, retensi/penghapusan, dan perilaku riwayat scan.
- Sebelum Malam 12/13, sepakati skema ownership, kategori default/custom, identitas sync, tombstone, retry, konflik, dan isolasi akun. Jangan mengubah schema lokal tanpa migration yang disetujui.
- Sebelum Malam 14, tentukan platform backend/proxy, konfigurasi deployment, serta data yang boleh dikirim ke Gemini.
- Jika keputusan desain/teknis tersebut belum jelas, hentikan pekerjaan yang bergantung padanya dan tanyakan kepada pengguna; jangan menebak.

## Cara memulai setiap malam

Setiap malam coding memerlukan persetujuan eksplisit pengguna, misalnya “Oke, gas Malam 6”. Sebelum mulai, audit source dan Git terbaru, jelaskan rencana serta file yang akan disentuh, lalu kerjakan hanya ruang lingkup malam yang disetujui. Jalankan format, `flutter analyze`, test relevan, dan uji perangkat bila tersedia; laporkan hasil serta hal yang belum selesai. Jangan otomatis melanjutkan ke malam berikutnya.

GitHub/remote dan push tidak termasuk roadmap ini; tindakan tersebut memerlukan instruksi tersendiri. Jangan commit secret, token, password, service role key, keystore, atau file lokal.
