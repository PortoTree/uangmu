# 05: Voice Financial Query & Conversational Insight (Two-Way Voice Copilot)

**What to build:** Pengguna dapat menekan tombol mic yang sama untuk bertanya kondisi keuangannya (misal: "Berapa sisa uang makan bulan ini?"). Sistem mengenali intent query, mengambil data agregat dari database lokal Drift, dan memunculkan bottom sheet jawaban asisten (teks/audio ringkas dan kartu metrik visual).

**Blocked by:** 04: Zero-Friction Auto-Save UX with Undo/Edit Toast & Hybrid Category Prompt

**Status:** ready-for-agent

- [ ] Identifikasi intent `financial_query` saat pengguna menanyakan nominal atau kondisi saldo/kategori.
- [ ] Mesin agregasi lokal untuk menghitung total pengeluaran/pemasukan berdasarkan parameter query (periode, kategori, atau dompet).
- [ ] Gemini memformulasikan kalimat respon asisten yang natural dan ringkas.
- [ ] Bottom Sheet respon interaktif yang menampilkan jawaban asisten dan kartu metrik ringkasan.

