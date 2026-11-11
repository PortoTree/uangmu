# 04: Zero-Friction Auto-Save UX with Undo/Edit Toast & Hybrid Category Prompt

**What to build:** Pengguna yang selesai berbicara langsung melihat transaksinya otomatis tersimpan ke database dan saldo terpotong seketika (zero-friction). Muncul Snackbar notifikasi selama 6 detik dengan aksi Undo dan Edit. Jika ucapan mengandung kategori baru yang belum pernah ada, muncul dialog hybrid: buat kategori baru atau masukkan ke 'Lainnya'.

**Blocked by:** 03: Unified Voice Capture & Multi-Item Audio Pipeline (STT -> Structured JSON)

**Status:** ready-for-agent

- [ ] Transaksi hasil parsing suara langsung otomatis disimpan ke database lokal tanpa perlu review modal bertingkat.
- [ ] Tampilkan Snackbar floating dengan info ringkas (misal: "2 transaksi berhasil dicatat") disertai tombol [Batal / Undo] dan [Edit].
- [ ] Aksi [Batal] me-rollback saldo dompet dan menghapus transaksi terkait.
- [ ] Logika Hybrid Category: jika `category_hint` tidak cocok dengan kategori yang ada, munculkan prompt pilihan: [Buat Kategori Baru] atau [Lainnya].

