# 01: Multi-Wallet Foundation & Direct CRUD (Offline-First)

**What to build:** Pengguna dapat membuat, melihat daftar dompet/akun (misal: BCA, GoPay, Tunai), menentukan dompet default, dan melihat saldo berjalan yang tersimpan di local SQLite (Drift) dan tersinkronisasi ke Supabase.

**Blocked by:** None (can start immediately)

**Status:** ready-for-agent

- [x] Setup dependensi Drift, Supabase, dan Flutter BLoC.
- [x] Buat tabel dan DAO `wallets` di Drift lokal dengan dukungan offline-first.
- [x] Siapkan skema tabel `wallets` dan integrasi Supabase.
- [x] Pengguna dapat menambah dompet baru dan menetapkan salah satu dompet sebagai default.
- [x] Ringkasan daftar dompet dan total saldo tampil di Dashboard.

