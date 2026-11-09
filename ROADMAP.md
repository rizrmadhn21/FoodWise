# Roadmap FoodWise

Target perencanaan: sekitar 12 malam utama + malam 13–15 sebagai buffer/finalisasi. Satu malam sekitar 4–6 jam. Perencanaan tidak dihitung sebagai malam coding. Status berikut adalah catatan awal dan harus diverifikasi terhadap source code.

| Malam | Target | Catatan status |
|---|---|---|
| 1 | Setup project dan fondasi Flutter | Verifikasi |
| 2 | CRUD makanan dan batch stok | Pernah dinyatakan selesai |
| 3 | Status kedaluwarsa per batch | Verifikasi |
| 4 | Ringkasan stok Beranda | Pernah dinyatakan selesai |
| 5 | Gunakan Makanan | Pernah dikerjakan; cek log/error |
| 6 | Catat Sampah Makanan | Target berikutnya |
| 7 | Riwayat Sampah | Belum |
| 8 | Statistik stok dan food waste | Belum |
| 9 | Notifikasi kedaluwarsa | Belum |
| 10 | Supabase Auth: registrasi, login, logout, sesi | Belum |
| 11 | Supabase PostgreSQL + RLS + ownership | Belum |
| 12 | Persiapan sync: repository, sync ID, queue, migration | Belum |
| 13 | Sinkronisasi dua arah, retry, konflik, multi-device/offline test | Buffer |
| 14 | Gemini AI: scan, saran penyimpanan, informasi awal | Buffer |
| 15 | Finalisasi, pengujian, keamanan, dokumentasi/rilis | Buffer |

## GitHub dan laporan
Siapkan GitHub bertahap saat milestone stabil. Periksa `.gitignore`; jangan commit API key, service role key, token, password, keystore, atau rahasia. Buat README dan commit per milestone yang sudah diuji.
Dokumentasi laporan: Bab III berisi lingkungan pengembangan, implementasi fitur, database, AI, notifikasi, pengujian, dan repositori. Bab IV berisi kesimpulan dan saran. Simpan screenshot hasil aktual setelah fitur selesai.

## Protokol memulai malam
Pengguna harus memberi persetujuan eksplisit, misalnya "Oke, gas Malam 6". Setelah itu audit kondisi terbaru, jelaskan rencana dan file yang akan disentuh, implementasikan target itu saja, jalankan pemeriksaan, lalu laporkan. Jangan otomatis lanjut.
