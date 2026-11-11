# 03: Unified Voice Capture & Multi-Item Audio Pipeline (STT -> Structured JSON)

**What to build:** Pengguna dapat menekan tombol mikrofon dan berbicara bebas. Suara direkam, dikirim ke Gemini STT untuk ditranskripsi, lalu diekstrak oleh Gemini Flash menjadi array transaksi terstruktur dengan deteksi dompet dan tanggal relatif. Mendukung konfigurasi API key Server Proxy dan BYOK.

**Blocked by:** 02: Manual Single & Batch Transaction with Instant Balance Update

**Status:** closed

- [x] Implementasikan modul perekaman audio dengan izin mikrofon (`record`, `permission_handler`).
- [x] Layar pengaturan (Settings) untuk memasukkan Gemini API Key pribadi (BYOK) dengan penyimpanan aman (`flutter_secure_storage`).
- [x] Pipeline integrasi Two-Step: Audio -> Gemini STT (Speech-to-Text) -> Gemini Flash NLU JSON.
- [x] Deteksi intent ucapan: membedakan antara mencatat transaksi (`record_transaction`) atau bertanya (`financial_query`).
- [x] Ekstraksi multi-transaksi dalam bentuk array JSON, termasuk pencocokan kata dompet dan tanggal relatif (hari ini, kemarin, lusa).

