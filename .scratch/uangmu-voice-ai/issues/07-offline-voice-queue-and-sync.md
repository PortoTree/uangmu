# 07: Offline Queue & Background Sync Resilience

**What to build:** Pengguna tetap dapat merekam suara saat smartphone tidak memiliki sinyal atau offline. Rekaman audio disimpan ke penyimpanan lokal dan dimasukkan ke antrean `offline_voice_queue`, lalu secara otomatis diproses ketika koneksi internet kembali aktif.

**Blocked by:** 04: Zero-Friction Auto-Save UX with Undo/Edit Toast & Hybrid Category Prompt

**Status:** ready-for-agent

- [ ] Tabel `offline_voice_queue` di Drift lokal untuk mencatat file rekaman suara tertunda.
- [ ] Deteksi status koneksi internet (`connectivity_plus`) saat user menekan mic.
- [ ] Handler penyimpanan audio lokal dan pendaftaran antrean saat offline.
- [ ] Background listener yang mengeksekusi antrean saat jaringan pulih dan memunculkan notifikasi hasil pencatatan.

