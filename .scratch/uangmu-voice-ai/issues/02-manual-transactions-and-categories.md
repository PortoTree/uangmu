# 02: Manual Single & Batch Transaction with Instant Balance Update

**What to build:** Pengguna dapat mencatat transaksi (pemasukan/pengeluaran) secara manual dengan memilih dompet dan kategori preset, di mana saldo dompet terkait langsung bertambah/berkurang secara atomik dan riwayat harian langsung tampil di layar.

**Blocked by:** 01: Multi-Wallet Foundation & Direct CRUD (Offline-First)

**Status:** ready-for-agent

- [x] Buat tabel dan DAO `categories` dan `transactions` di Drift lokal serta skema Supabase.
- [x] Buat data preset kategori awal (Makanan, Transportasi, Belanja, Tagihan, Gaji, dll).
- [x] Implementasikan form pencatatan transaksi manual (tipe, nominal, dompet, kategori, catatan, tanggal).
- [x] Pengurangan / penambahan saldo dompet terjadi secara atomik saat transaksi dicatat atau dihapus.
- [x] Daftar transaksi harian tampil realtime di dashboard.

