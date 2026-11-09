# FoodWise — Design Guide

## Sumber kebenaran
Figma FoodWise adalah sumber kebenaran UI/UX. Codex tidak boleh membuat interpretasi desain baru jika frame Figma tersedia.

- Link Figma file: `https://www.figma.com/design/Q0Y4yJlSLnG5JmPTOlIBJW/FoodWise?node-id=0-1&t=drL2egfwcgExGBjZ-1`
- Link prototype (jika ada): `TEMPELKAN_LINK_PROTOTYPE_DI_SINI`
- Folder export: `design/figma/`

Sertakan export/screenshot frame: Beranda, Kategori, Scan, Stok, detail stok, tambah/edit makanan, Gunakan Makanan, Catat Sampah, Riwayat Sampah, Statistik, Notifikasi, Pengaturan, Login/Registrasi, dialog/bottom sheet/snackbar, serta light/dark mode jika tersedia.

## Identitas visual yang diketahui
- Seed green: `#2E7D32`
- Background: `#F7F9F5`
- Material 3
- Gaya sederhana, tidak terlalu banyak warna.
Verifikasi nilai final dari Figma; jangan anggap catatan ini menggantikan token desain yang lebih baru.

## Navigasi yang direncanakan
Bottom navigation:
1. Beranda
2. Kategori
3. Scan — aksi utama di tengah
4. Stok
5. Statistik

Pengaturan dan Riwayat Sampah adalah fitur pendukung; lokasi akses harus mengikuti Figma.

## Aksi cepat Beranda
- Tambah Makanan
- Scan Makanan
- Gunakan Makanan
- Catat Sampah

## Hirarki fitur
Fitur utama: stok/batch; kedaluwarsa dan notifikasi; pencatatan sampah; statistik; akun dan sinkronisasi.
Fitur pendukung: kategori; riwayat sampah; pengaturan; AI helper.

## Aturan UI
- Cocokkan setiap screen dengan frame Figma sebelum coding.
- Pertahankan layout, hierarchy, spacing, typography, warna, ikon, radius, elevation, ukuran, dan interaksi.
- Jangan menambahkan dekorasi/animasi/warna atau memindahkan fitur tanpa persetujuan.
- Periksa loading, empty, error, disabled, success, dialog, keyboard, inset, dan overflow.
- Jika Figma tidak dapat diakses atau referensi kurang, minta link/export. Jangan menebak.
- Jika implementasi existing berbeda dari Figma, laporkan dan minta keputusan sebelum mengubah.

Dokumen ini belum memiliki ukuran pixel, font final, token spacing, atau screenshot karena harus diambil dari Figma sebenarnya. Codex dilarang mengarang detail tersebut.
