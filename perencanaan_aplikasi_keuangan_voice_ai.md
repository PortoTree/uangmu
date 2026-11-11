# Dokumen Spesifikasi & Perencanaan Proyek: UangMu (Smart Voice AI Financial Assistant)

## 1. Ringkasan Eksekutif & Visi Produk
**UangMu** adalah aplikasi asisten keuangan pribadi modern berbasis *mobile* (Android & iOS) yang mengeliminasi friksi pencatatan keuangan manual melalui kecerdasan buatan berbasis suara (*Unified Voice Assistant*). 

Aplikasi ini tidak hanya mencatat transaksi sekali bicara secara otomatis (bahkan mendukung banyak transaksi sekaligus dalam satu kalimat), melainkan juga berfungsi sebagai **Penasihat Keuangan Interaktif (Voice Financial Copilot)** yang mampu menjawab pertanyaan kondisi keuangan pengguna secara langsung.

---

## 2. Pilihan Tech Stack & Arsitektur Sistem

| Komponen | Teknologi | Keterangan & Alasan Pemilihan |
| :--- | :--- | :--- |
| **Mobile App** | **Flutter (Dart)** | 1 codebase multiplatform performa tinggi, animasi audio visualizer lancar. |
| **State Management** | **Flutter BLoC / Cubit** | Pemisahan logika bisnis yang tegas, predictable state untuk audio, auth, dan transaksi. |
| **Local Database (Local-First)** | **Drift (SQLite ORM)** | Type-safe, reactive query, performa tinggi, mendukung sinkronisasi offline-first. |
| **Backend & Cloud DB** | **Supabase (PostgreSQL + Auth + Edge Functions)** | BaaS handal, Row Level Security (RLS), real-time sync, hosting function serverless. |
| **Speech-to-Text (STT)** | **Gemini 3.5 Transcribe Live API** | Transkripsi akurat untuk Bahasa Indonesia gaul, slang, bahasa daerah, dan bahasa campur. |
| **NLU, Intent & Data Extraction**| **Gemini Flash (JSON Structured Mode)** | Ekstraksi intent (catat vs tanya), deteksi dompet, kategori, multi-transaksi, dan kalkulasi tanggal relatif. |
| **Grafik & Data Viz** | **`fl_chart`** | Visualisasi tren pemasukan, pengeluaran, dan alokasi kategori interaktif. |
| **Audio Capture** | **`record`** | Perekaman audio PCM/WAV/AAC yang optimal di berbagai perangkat smartphone. |

---

## 3. Skema Basis Data (Database Schema)

Diterapkan identik antara **Drift (SQLite Lokal)** dan **Supabase (PostgreSQL Cloud)** dengan mekanisme sinkronisasi dua arah.

### A. Tabel `users`
- `id` (UUID, Primary Key)
- `email` (String, Unique)
- `name` (String, Optional)
- `created_at` (Timestamp with time zone)

### B. Tabel `wallets` (Sumber Dana / Akun Bank / E-Wallet)
- `id` (UUID, Primary Key)
- `user_id` (UUID, Foreign Key -> `users.id`)
- `name` (String) — Contoh: *BCA*, *Tunai*, *GoPay*, *ShopeePay*, *Mandiri*
- `type` (Enum/String: `cash`, `bank`, `ewallet`, `investment`)
- `balance` (Numeric / Decimal) — Saldo berjalan
- `is_default` (Boolean) — Akun utama jika voice tidak menyebutkan dompet spesifik
- `is_active` (Boolean)
- `created_at` (Timestamp)

### C. Tabel `categories`
- `id` (UUID, Primary Key)
- `user_id` (UUID, Nullable -> Jika null berarti Master Preset bawaan sistem)
- `name` (String) — Contoh: *Makanan & Minuman*, *Transportasi*, *Belanja*, *Tagihan*, *Gaji*
- `type` (Enum: `income`, `expense`)
- `icon` (String, Identifier icon)
- `created_at` (Timestamp)

### D. Tabel `transactions`
- `id` (UUID, Primary Key)
- `user_id` (UUID, Foreign Key -> `users.id`)
- `wallet_id` (UUID, Foreign Key -> `wallets.id`)
- `category_id` (UUID, Nullable, Foreign Key -> `categories.id`)
- `type` (Enum: `income`, `expense`)
- `amount` (Numeric / Decimal)
- `notes` (Text) — Rincian catatan (misal: "makan pecel lele")
- `transaction_date` (Timestamp with time zone) — Tanggal transaksi aktual (mendukung tanggal relatif lampau)
- `sync_status` (Enum: `synced`, `pending_sync`, `pending_delete`) — Kolom khusus Drift lokal
- `raw_voice_transcript` (Text, Nullable) — Teks suara asal transaksi
- `created_at` (Timestamp)

### E. Tabel `offline_voice_queue` (Antrean Rekaman Suara Offline)
- `id` (UUID, Primary Key)
- `local_audio_path` (String)
- `recorded_at` (Timestamp)
- `status` (Enum: `pending`, `processing`, `failed`)

---

## 4. Alur Kerja Cerdas (Smart Unified Voice Flow)

Pengguna hanya menekan **1 Tombol Mikrofon Utama** di Dashboard. Sistem secara cerdas mendeteksi arah kebutuhan pengguna.

```text
               [User Tekan & Bicara di Tombol Mic]
                                │
                                ▼
         [Rekam Audio via Flutter (Local-First Guard)]
                                │
                                ▼
           [Cek Koneksi Internet & Pengaturan API Key]
            ┌───────────────────┴───────────────────┐
      [BYOK Mode]                             [Server Default]
   (Pakai Key User)                    (Panggil Supabase Edge Function)
            └───────────────────┬───────────────────┘
                                ▼
             [Gemini 3.5 Transcribe Live (STT)]
                                │
                                ▼
                   Menghasilkan Teks Ucapan
                                │
                                ▼
            [Gemini Flash NLU (Intent & Entity Parsing)]
                                │
            ┌───────────────────┴───────────────────┐
            ▼                                       ▼
  {intent: "record_transaction"}              {intent: "financial_query"}
            │                                       │
            ▼                                       ▼
 1. Batch Array Processing            1. Ekstrak Parameter Pertanyaan
 2. Resolusi Tanggal Relatif          2. Hitung agregat dari Local DB (Drift)
 3. Resolusi Wallet (Fallback Default)3. Kirim data ringkasan ke Gemini
 4. Resolusi Kategori:                4. Tampilkan Bottom Sheet Jawaban:
    - Cocok -> Pakai                     - Jawaban Teks / Audio Sintesis
    - Belum ada -> Popup Hybrid:         - Mini Chart relevan
      [Buat Kategori] / [Lainnya]
            │
            ▼
 5. Auto-Save ke Drift SQLite
 6. Push Update ke Supabase (Sync)
 7. Tampilkan Snackbar Instan:
    "3 Transaksi berhasil disimpan [Undo / Edit]"
```

---

## 5. Spesifikasi JSON Schema (Gemini Flash Output)

Gemini Flash diwajibkan mengembalikan data terstruktur dalam format JSON murni:

### Skenario A: Input Transaksi (Multi-Item & Single Item)
```json
{
  "intent": "record_transaction",
  "transactions": [
    {
      "type": "expense",
      "amount": 25000,
      "notes": "Makan siang pecel lele",
      "category_hint": "makanan",
      "wallet_hint": "gopay",
      "relative_date": "today"
    },
    {
      "type": "expense",
      "amount": 2000,
      "notes": "Parkir motor",
      "category_hint": "transportasi",
      "wallet_hint": "tunai",
      "relative_date": "today"
    },
    {
      "type": "expense",
      "amount": 150000,
      "notes": "Bayar token listrik",
      "category_hint": "tagihan",
      "wallet_hint": "bca",
      "relative_date": "yesterday"
    }
  ]
}
```

### Skenario B: Pertanyaan Keuangan (Financial Query)
```json
{
  "intent": "financial_query",
  "query_parameters": {
    "metric": "total_expense",
    "category": "makanan",
    "period": "current_month",
    "wallet": null
  },
  "conversational_response": "Bulan ini kamu sudah menghabiskan Rp 850.000 untuk kategori makanan."
}
```

---

## 6. Desain UX & Penanganan Edge Cases

1. **Auto-save dengan Toast / Undo (Zero Friction UX)**:
   * Selesai memproses suara, transaksi langsung masuk ke database lokal, saldo langsung terpotong, dan animasi angka terupdate.
   * Floating Snackbar muncul selama 6 detik: *"2 Pengeluaran tersimpan (Total Rp 27.000) [Batal / Edit]"*.
   * Mengklik *Batal* akan mengembalikan saldo secara otomatis. Mengklik *Edit* membuka panel pengeditan cepat.

2. **Kategori Baru (Hybrid Category Decision)**:
   * Jika AI mendeteksi `category_hint` yang belum pernah dibuat oleh pengguna (misal: "Beli pakan kucing"):
   * Muncul dialog elegan non-intrusif:
     > *"Kategori **'Peliharaan'** belum ada. Ingin buat kategori baru atau masukkan ke 'Lainnya'?"*
     > `[+ Buat Kategori Baru]` `[Ke 'Lainnya']`

3. **Hybrid API Key (Serverless vs BYOK)**:
   * **Default**: Bebas repot, aplikasi menggunakan Supabase Edge Function yang mengamankan API key pengembang.
   * **Settings -> Developer / BYOK Mode**: Input form `Gemini API Key`. Jika terisi, aplikasi beralih memanggil endpoint Google Generative AI langsung dari perangkat pengguna (kuota pribadi gratis tak terbatas).

4. **Local-First & Offline Resilience**:
   * Seluruh query pencarian dashboard, grafik bulanan, dan histori membaca dari Drift SQLite lokal (Loading time 0ms).
   * Perekaman audio saat offline otomatis disimpan ke `offline_voice_queue` dan diproses otomatis saat `connectivity_plus` mendeteksi jaringan kembali aktif.

---

## 7. Rencana Tahapan Eksekusi (Implementation Roadmap)

### **Milestone 1: Fondasi Arsitektur & Offline-First DB (Minggu 1)**
- [ ] Inisialisasi Flutter project dengan struktur folder modular (Clean Architecture / Feature-first).
- [ ] Setup Drift SQLite lokal (Tables: `wallets`, `categories`, `transactions`, `offline_voice_queue`).
- [ ] Setup Supabase (Schema migration, Auth, Row-Level-Security).
- [ ] Implementasi Sinkronisasi Drift <-> Supabase (Sync Bloc/Repository).
- [ ] CRUD Dompet & Kategori dasar.

### **Milestone 2: Unified Voice Engine & Gemini Integration (Minggu 2)**
- [ ] Setup modul audio capture (`record`) dengan permission handling yang mulus.
- [ ] Setup Supabase Edge Function untuk proxy Gemini API + Mode BYOK switcher di Settings.
- [ ] Integrasi Gemini 3.5 Transcribe Live & Gemini Flash Structured JSON Extraction.
- [ ] Implementasi Intent Classifier (`record_transaction` vs `financial_query`).
- [ ] Parsing Multi-Item Array & Kalkulasi tanggal relatif.

### **Milestone 3: Frictionless UX, Voice Query & Dashboard Viz (Minggu 3)**
- [ ] Implementasi Auto-save Toast dengan fitur **Undo / Edit**.
- [ ] Dialog interaktif Hybrid Kategori Baru (*Buat Baru* vs *Lainnya*).
- [ ] Implementasi Voice Query Sheet (Jawaban suara/teks + mini chart).
- [ ] Pembuatan Dashboard utama:
  - Kartu saldo per dompet (BCA, GoPay, Tunai, dll).
  - Grafik `fl_chart` (Pie chart kategori & Bar chart perbandingan bulan).
  - List transaksi harian terkini.

### **Milestone 4: Pengujian, Offline Queue & Polish (Minggu 4)**
- [ ] Pengujian offline queue rekaman suara.
- [ ] Pengujian ragam aksen dan dialek bahasa Indonesia (slang/gaul, campuran inggris).
- [ ] Haptic feedback dan sound effect saat tombol mic ditekan & transaksi tersimpan.
- [ ] Build release Android (`.apk`/`.aab`) dan iOS (`.ipa`).
