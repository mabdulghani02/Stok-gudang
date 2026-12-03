# Stok Gudang (Supabase + Vercel)

Struktur proyek:

```
public/index.html          aplikasi (satu file)
public/config.example.js   contoh konfigurasi untuk pengembangan lokal
build.js                   membuat config.js dari environment variable saat deploy
vercel.json                pengaturan build Vercel
supabase/schema.sql        skema database, aturan keamanan, fungsi stok
```

## 1. Siapkan Supabase
1. Buat proyek di Supabase, buka **SQL Editor**, tempel isi `supabase/schema.sql`, lalu jalankan.
2. Di **Authentication**, matikan pendaftaran mandiri (*Allow new users to sign up*). Setiap akun yang bisa login dianggap admin.
3. Buat pengguna admin secara manual (email dan password) dengan konfirmasi email otomatis.
4. Dari pengaturan **API**, catat **Project URL** dan kunci **anon / publishable**.

## 2. Unggah ke Git
```
git init
git add .
git commit -m "Stok gudang"
git remote add origin <URL-REPO-ANDA>
git push -u origin main
```
`public/config.js` sengaja masuk `.gitignore`, jadi kunci tidak ikut tersimpan di repo.

## 3. Deploy di Vercel
1. Di Vercel pilih **Add New Project**, lalu impor repo tadi. Biarkan preset **Other**; pengaturan build dibaca dari `vercel.json`.
2. Sebelum menekan Deploy, tambahkan dua environment variable:
   - `SUPABASE_URL` = Project URL Supabase
   - `SUPABASE_ANON_KEY` = kunci anon / publishable
3. Deploy. Setiap `git push` berikutnya otomatis memperbarui situs. Kalau environment variable diubah, lakukan Redeploy.

Bagikan link Vercel ke karyawan. Admin masuk lewat tombol kecil **Masuk admin** di bawah halaman.

## Pengembangan lokal
Salin `public/config.example.js` menjadi `public/config.js`, isi nilainya, lalu buka `public/index.html` lewat server lokal (misalnya `npx serve public`).

## Keamanan
- Kunci anon memang bersifat publik. Yang melindungi data adalah aturan RLS di `schema.sql`. Jangan pernah memakai kunci `service_role` di aplikasi ini.
- Karyawan (tanpa login) hanya bisa melihat daftar barang, divisi, dan karyawan, lalu mencatat pengambilan lewat fungsi `take_items`. Stok dikunci per barang, jadi pengambilan bersamaan tidak membuat stok minus.
- Ganti password admin lewat Supabase. Cadangan data lewat fitur backup Supabase atau ekspor tabel dari dashboard.
