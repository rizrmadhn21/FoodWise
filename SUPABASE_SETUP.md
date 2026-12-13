# Konfigurasi Supabase FoodWise

1. Salin `supabase_config.example.json` menjadi `supabase_config.json`.
2. Isi `SUPABASE_URL` dengan Project URL dan `SUPABASE_PUBLISHABLE_KEY` dengan anon/publishable key dari Supabase Dashboard.
3. Jalankan dari root project:

   ```powershell
   flutter run --dart-define-from-file=supabase_config.json
   ```

File `supabase_config.json` diabaikan Git. Jangan pernah mengisi file ini dengan `service_role` atau secret key. Publishable key tetap merupakan konfigurasi client dan harus dilindungi oleh kebijakan akses Supabase.

Di Supabase Dashboard, tambahkan URL berikut ke **Authentication → URL Configuration → Redirect URLs**:

```text
foodwise://auth-callback
```

Email/password harus aktif di Authentication Providers. Pengiriman email dan verifikasi pendaftaran juga mengikuti konfigurasi SMTP/Auth project.

## Foto profil lintas perangkat

Foto profil menggunakan bucket privat `profile-avatars`. Migration
`supabase/migrations/20261206000000_profile_avatars.sql` membuat bucket dengan
batas 5 MB dan policy RLS yang membatasi setiap akun ke folder UID miliknya.
Flutter mengunggah foto memakai sesi pengguna aktif dan menampilkannya lewat
signed URL; aplikasi tidak memakai `service_role`.

Terapkan migration ke project Supabase sebelum mencoba menyimpan foto:

```powershell
supabase login
supabase link --project-ref PROJECT_REF
supabase db push
```

Ganti `PROJECT_REF` dengan reference ID dari Supabase Dashboard. Setelah
migration berhasil, jalankan ulang aplikasi. Nama profil disimpan di metadata
akun Supabase, sedangkan file foto disimpan di Storage.
