# Memasang konteks FoodWise ke VS Code / Codex

1. Extract paket ini.
2. Salin `AGENTS.md`, `PROJECT_CONTEXT.md`, `ROADMAP.md`, dan `DESIGN_GUIDE.md` ke root project FoodWise (selevel dengan `pubspec.yaml`).
3. Buat folder `design/figma/` di root project.
4. Isi link Figma di `DESIGN_GUIDE.md`.
5. Export frame/screenshot dari Figma ke `design/figma/`.
6. Buka root folder FoodWise di VS Code, lalu buka Codex.
7. Kirim prompt audit di bawah. Minta Codex tidak mengedit file dahulu.

## Prompt pertama untuk Codex

Baca AGENTS.md, PROJECT_CONTEXT.md, ROADMAP.md, dan DESIGN_GUIDE.md sampai selesai. Jangan mengubah file apa pun. Audit struktur project dan source code aktual, status Git, schema/version database, navigasi, theme, fitur yang sudah ada, serta referensi Figma. Bandingkan dengan dokumen konteks. Laporkan kondisi aktual, perbedaan/ketidakpastian, file penting, dan pertanyaan yang perlu saya jawab. Jangan mulai Malam 6 atau melakukan perubahan sebelum saya menyetujuinya.

## Penting
- Letakkan dokumen di root project, bukan hanya Downloads.
- Jangan commit secret/API key.
- Dokumen konteks bukan pengganti pemeriksaan source code aktual.
