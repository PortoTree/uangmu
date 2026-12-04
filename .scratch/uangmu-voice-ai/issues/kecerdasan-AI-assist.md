# Rencana Implementasi: +UangMu AI Financial Copilot

## Goal Description

Saat ini fitur asisten suara/teks di `+UangMu` hanya bertindak sebagai pencatat transaksi satu arah:
- [`_buildSystemPrompt`](file:///c:/project/uangmu/lib/features/voice/data/services/gemini_voice_service.dart#L148-L197) dan [`VoiceParsingContext`](file:///c:/project/uangmu/lib/features/voice/domain/models/voice_parsing_context.dart#L4-L14) hanya mengirim daftar nama dompet (tanpa saldo/target) dan nama kategori (tanpa data transaksi).
- [`VoiceIntent`](file:///c:/project/uangmu/lib/features/voice/domain/models/parsed_voice_result.dart#L3-L7) hanya memiliki `recordTransaction` dan `financialQuery`, dan `financialQuery` belum pernah dieksekusi ke database lokal sehingga AI tidak mengetahui kondisi keuangan nyata pengguna.
- Tidak ada memori percakapan (multi-turn), tidak ada aksi transfer/swap antar dompet, tidak ada koreksi/hapus transaksi lewat percakapan, dan tampilan balasan tanya/saran masih berupa teks polos.

Perubahan ini akan mentransformasi asisten AI menjadi **Teman & Asisten Keuangan (Financial Copilot)** yang:
1. **Grounded pada data nyata (Hybrid Snapshot + Query Lokal)**: Mengirim ringkasan saldo dompet, progres target tabungan, cashflow bulan ini vs bulan lalu, top kategori, serta 15 transaksi terakhir + memori 6–8 giliran obrolan di setiap prompt; serta mengeksekusi query lokal presisi ke Drift SQLite jika pengguna menanyakan rentang waktu/kata kunci di luar snapshot.
2. **Multi-Intent Copilot**: Mendukung pencatatan multi-transaksi, tanya data nyata (`financial_query`), konsultasi/simulasi/saran finansial (`financial_advice`), pemindahan saldo antar dompet (`transfer_wallet` berstatus **"Swap/Pindah"**), serta koreksi/hapus transaksi (`edit_transaction` / `delete_transaction`).
3. **3 Persona AI yang dapat dipilih**: `Teman Supportif & Cerdas` (default), `Asisten Profesional & Ringkas`, dan `Coach Keuangan Tegas (Anti-Boros)`.
4. **Rich Chat UI & Tetap di Obrolan**: Kartu visual interaktif (ringkasan saldo/cashflow, breakdown kategori, progres tabungan, kartu konfirmasi `Swap/Pindah` & edit/hapus) serta chip pertanyaan lanjutan (*follow-up chips*), tanpa menutup bottom sheet setelah menyimpan transaksi.

---

## User Review Required

> [!IMPORTANT]
> **Perubahan Skema Database (`AppDatabase` v2 → v3)**:
> Untuk mendukung riwayat **Swap/Pindah** antar dompet tanpa mengacaukan total pemasukan/pengeluaran bulanan, tabel [`Transactions`](file:///c:/project/uangmu/lib/core/database/tables.dart#L36-L52) akan ditambah kolom opsional `targetWalletId` (nullable) dan mendukung nilai `type = 'transfer'`. Migrasi `onUpgrade (from < 3)` akan menambahkan kolom secara aman tanpa menghapus data pengguna yang sudah ada.

> [!NOTE]
> **Keamanan Aksi Mutasi Data**:
> Sesuai kesepakatan desain, semua aksi yang mengubah saldo/database (`record_transaction`, `transfer_wallet`, `edit_transaction`, `delete_transaction`) **selalu** menampilkan kartu preview & tombol konfirmasi di chat sebelum dieksekusi, dan chat tetap terbuka setelah konfirmasi agar pengguna bisa langsung melanjutkan obrolan.

---

## Arsitektur Alur Cerdas (Hybrid Snapshot + Local Query)

```mermaid
flowchart TD
    U["User Input (Voice Audio / Text)"] --> Ctx["Bangun VoiceParsingContext<br/>• Active Persona + Chat History (6-8 turns)<br/>• Live Financial Snapshot (Wallets, Targets, Cashflow, Top Cats, 15 Tx)"]
    Ctx --> G1["Gemini Flash (JSON Structured Output)"]
    G1 --> Intent{"Klasifikasi Intent"}

    Intent -->|"record_transaction"| R1["Kartu Preview Catat Transaksi + Insight Singkat"]
    Intent -->|"transfer_wallet"| R2["Kartu Konfirmasi Swap/Pindah Antar Dompet"]
    Intent -->|"edit_transaction / delete_transaction"| R3["Resolve Target Tx + Kartu Konfirmasi Edit/Hapus"]
    Intent -->|"financial_advice"| R4["Teks Saran + Kartu Finansial (Cashflow/Tabungan) + Follow-up Chips"]
    Intent -->|"financial_query"| QCheck{"Data cukup di Snapshot?"}

    QCheck -->|"Ya (sufficient_from_snapshot: true)"| R5["Jawaban Angka Nyata + Rich Summary/Breakdown Card + Follow-up Chips"]
    QCheck -->|"Perlu Query Historis / Filter Spesifik"| LocalDB["FinancialQueryExecutor -> Drift SQLite<br/>(Hitung total, count, filter tanggal/dompet/kategori/keyword)"]
    LocalDB --> G2["Gemini Pass 2: Rangkum Hasil Eksak + Insight Sesuai Persona"]
    G2 --> R5
```

---

## Proposed Changes

### 1. Database & Transaction Layer (`Swap/Pindah`, Edit, & Query Historis)

Memperluas schema Drift dan repository agar mendukung transfer antar dompet (`type = 'transfer'`), edit transaksi secara atomik, dan query agregasi/pencarian lintas rentang tanggal.

#### [MODIFY] [tables.dart](file:///c:/project/uangmu/lib/core/database/tables.dart)
- Tambah kolom `TextColumn get targetWalletId => text().nullable().references(Wallets, #id)();` pada tabel `Transactions`.
- Dokumentasikan `type`: `income`, `expense`, `transfer` (ditampilkan sebagai `Swap/Pindah`).

#### [MODIFY] [app_database.dart](file:///c:/project/uangmu/lib/core/database/app_database.dart)
- Naikkan `schemaVersion => 3` dan tambahkan migrasi `if (from < 3) { await m.addColumn(transactions, transactions.targetWalletId); }`.
- Tambah method atomik:
  - `insertTransferAtomic({required String id, required String sourceWalletId, required String targetWalletId, required double amount, String? notes, required DateTime transactionDate, String? rawVoiceTranscript})`: mengurangi saldo `sourceWalletId`, menambah saldo `targetWalletId`, dan menyimpan 1 baris `Transactions` dengan `type = 'transfer'`.
  - `updateTransactionAtomic(...)`: membalik dampak saldo transaksi lama (expense/income/transfer) lalu menerapkan nilai/dompet/nominal baru dalam 1 transaksi SQLite.
  - Perbarui `deleteTransactionAtomic`: bila `tx.type == 'transfer'`, kembalikan saldo ke `tx.walletId` dan kurangi saldo dari `tx.targetWalletId`.
  - Tambah query historis fleksibel `queryTransactions({DateTime? startDate, DateTime? endDate, String? walletId, String? categoryId, String? type, String? keyword, int limit = 100})` dengan join ke `wallets` (termasuk `targetWallet`) dan `categories`.
- Regenerasi `app_database.g.dart` via `dart run build_runner build --delete-conflicting-outputs`.

#### [MODIFY] [transaction_model.dart](file:///c:/project/uangmu/lib/features/transaction/domain/models/transaction_model.dart)
- Tambah `transfer` pada enum `TransactionType` (`expense`, `income`, `transfer`) dengan helper `bool get isTransfer => this == TransactionType.transfer;`.
- Tambah `final String? targetWalletId;` dan `final WalletModel? targetWallet;` serta `bool get isTransfer => type == 'transfer';` pada `TransactionModel`.

#### [MODIFY] [transaction_repository.dart](file:///c:/project/uangmu/lib/features/transaction/domain/repositories/transaction_repository.dart) & [transaction_repository_impl.dart](file:///c:/project/uangmu/lib/features/transaction/data/repositories/transaction_repository_impl.dart)
- Tambah method `createTransfer(...)`, `updateTransaction(...)`, dan `queryTransactions(...)`.
- Tambah `TransactionBloc` event baru (`CreateTransferEvent`, `UpdateTransactionEvent`) di [transaction_event.dart](file:///c:/project/uangmu/lib/features/transaction/presentation/bloc/transaction_event.dart) dan [transaction_bloc.dart](file:///c:/project/uangmu/lib/features/transaction/presentation/bloc/transaction_bloc.dart).

#### [MODIFY] [transaction_list_item.dart](file:///c:/project/uangmu/lib/features/transaction/presentation/widgets/transaction_list_item.dart) & [statistics_screen.dart](file:///c:/project/uangmu/lib/features/analytics/presentation/screens/statistics_screen.dart)
- Pada `TransactionListItem`: jika `transaction.isTransfer`, tampilkan badge/status **"Swap/Pindah"**, ikon swap (`Icons.swap_horiz_rounded`), warna netral/biru (`AppColors.primary`), dan subtitle `"Dompet Asal → Dompet Tujuan"`.
- Pada `StatisticsScreen._showTransactionDetail`: dukung tampilan detail untuk `isTransfer` (`Swap/Pindah`, tampilkan sumber → tujuan) sambil menjaga agar grafik pengeluaran (`where((tx) => tx.type == 'expense')`) tetap mengecualikan transfer.

---

### 2. Settings & AI Persona Configuration

Menyediakan 3 kepribadian AI yang tersimpan di `SettingsRepository` dan dapat diubah baik lewat layar Pengaturan maupun langsung dari header asisten.

#### [NEW] [ai_persona.dart](file:///c:/project/uangmu/lib/features/voice/domain/models/ai_persona.dart)
- Enum `AiPersona`:
  1. `supportiveFriend` (**Teman Supportif & Cerdas** — default): santai, empatik, memakai kata "aku/kamu", memberi 1 insight positif/pengingat lembut yang relevan.
  2. `professionalConcise` (**Asisten Profesional & Ringkas**): formal-ringkas, fokus angka/poin penting tanpa basa-basi berlebih.
  3. `strictCoach` (**Coach Keuangan Tegas**): gaya blak-blakan ala teman anti-boros, langsung menyorot pemborosan kategori atau rasio pengeluaran harian berlebih.
- Helper `label`, `shortDescription`, `promptInstruction`, dan `fromKey`/`storageKey`.

#### [MODIFY] [settings_repository.dart](file:///c:/project/uangmu/lib/features/settings/domain/repositories/settings_repository.dart) & [settings_repository_impl.dart](file:///c:/project/uangmu/lib/features/settings/data/repositories/settings_repository_impl.dart)
- Tambah `Future<AiPersona> getAiPersona();` dan `Future<void> setAiPersona(AiPersona persona);` (disimpan di `SharedPreferences` dengan default `AiPersona.supportiveFriend`).

#### [MODIFY] [settings_screen.dart](file:///c:/project/uangmu/lib/features/settings/presentation/screens/settings_screen.dart)
- Tambah section **"Kepribadian Asisten AI"** dengan 3 pilihan kartu/radio (`Teman Supportif & Cerdas`, `Asisten Profesional & Ringkas`, `Coach Keuangan Tegas`).

---

### 3. AI Context, Financial Snapshot, Local Query Engine, & Multi-Intent NLU

Inti peningkatan kecerdasan AI agar setiap respons berbasis data nyata, memahami konteks obrolan sebelumnya, dan mendukung seluruh perintah Copilot.

#### [NEW] [financial_snapshot_builder.dart](file:///c:/project/uangmu/lib/features/voice/domain/services/financial_snapshot_builder.dart)
- Mengubah data `List<WalletModel>` + query `TransactionRepository` (bulan ini, bulan lalu, 15 transaksi terbaru) menjadi objek `FinancialSnapshot` ringkas:
  - Total saldo keseluruhan & rincian tiap dompet (nama, jenis, saldo, serta progres & kekurangan `targetAmount` untuk dompet `savings`).
  - Cashflow bulan ini (`income`, `expense`, `net`, rata-rata belanja harian, sisa hari bulan ini).
  - Cashflow bulan lalu (`income`, `expense`) untuk perbandingan cepat.
  - Top 5 kategori pengeluaran bulan ini beserta nominal & persentasenya.
  - 15 transaksi terakhir dengan `id`, tanggal, tipe, nominal, catatan, kategori, dan dompet (penting untuk referensi *"hapus transaksi kopi barusan"* atau *"edit yang barusan jadi 35rb"*).
- Menyediakan method `toPromptText()` yang ringkas dan hemat token.

#### [NEW] [financial_query_executor.dart](file:///c:/project/uangmu/lib/features/voice/domain/services/financial_query_executor.dart)
- Mengeksekusi `FinancialQueryParam` secara eksak terhadap `TransactionRepository` & daftar `WalletModel` ketika snapshot awal belum mencakup rentang/filter spesifik (misal: `"total jajan kopi bulan lalu"`, `"pengeluaran pakai GoPay minggu ini"`, `"cari transaksi indomaret"`).
- Menghasilkan `FinancialQueryResult` (total nominal, jumlah transaksi, perbandingan periode sebelumnya jika relevan, breakdown per kategori, daftar item teratas, serta `RichCardData` siap render di UI).

#### [MODIFY] [voice_parsing_context.dart](file:///c:/project/uangmu/lib/features/voice/domain/models/voice_parsing_context.dart)
- Perluas `VoiceParsingContext` untuk membawa:
  - `AiPersona persona` (default `AiPersona.supportiveFriend`)
  - `FinancialSnapshot? financialSnapshot`
  - `List<VoiceChatTurn> recentChatHistory` (6–8 pesan teks terakhir antara user & AI)
  - `List<TransactionModel> recentTransactions` (untuk resolusi `targetTransactionId` saat edit/hapus)

#### [MODIFY] [parsed_voice_result.dart](file:///c:/project/uangmu/lib/features/voice/domain/models/parsed_voice_result.dart)
- Perluas `VoiceIntent`:
  - `recordTransaction`
  - `financialQuery`
  - `financialAdvice`
  - `transferWallet`
  - `editTransaction`
  - `deleteTransaction`
  - `unknown`
- Tambah model terstruktur:
  - `ParsedTransferItem` (`sourceWalletHint`, `targetWalletHint`, `resolvedSourceWalletId`, `resolvedTargetWalletId`, `amount`, `notes`, `resolvedDate`)
  - `ParsedTransactionMutation` (`targetTransactionId`, `targetSummary`, `newAmount`, `newNotes`, `newCategoryHint`, `newWalletHint`, `resolvedCategoryId`, `resolvedWalletId`, `newDate`)
  - `FinancialQueryParam` diperluas dengan `startDate`, `endDate`, `keyword`, `needsLocalQuery` (`bool`).
  - `AiVisualCardData` (tipe kartu: `balanceSummary`, `cashflowSummary`, `categoryBreakdown`, `savingsProgress`, `transactionList`, dengan payload angka/list terstruktur untuk UI).
  - `List<String> suggestedFollowups` (maks. 2–3 chip saran pertanyaan lanjutan).

#### [MODIFY] [voice_parsing_service.dart](file:///c:/project/uangmu/lib/features/voice/domain/services/voice_parsing_service.dart)
- Tambah parsing JSON untuk semua intent baru (`financial_advice`, `transfer_wallet`, `edit_transaction`, `delete_transaction`), `visual_card`, `suggested_followups`, serta resolver dompet sumber/tujuan dan transaksi target (`_resolveTargetTransaction`).
- Pertahankan kompatibilitas penuh dengan struktur JSON `record_transaction` & `financial_query` yang lama agar test eksisting tetap aman.

#### [MODIFY] [gemini_voice_service.dart](file:///c:/project/uangmu/lib/features/voice/data/services/gemini_voice_service.dart)
- Perbarui `_buildSystemPrompt(VoiceParsingContext context)`:
  - Sisipkan instruksi `context.persona.promptInstruction`.
  - Sisipkan `context.financialSnapshot?.toPromptText()`.
  - Sisipkan riwayat percakapan ringkas (`context.recentChatHistory`) sebagai konteks multi-turn.
  - Definisikan skema JSON untuk 6 intent (`record_transaction`, `financial_query`, `financial_advice`, `transfer_wallet`, `edit_transaction`, `delete_transaction`) + `conversational_response` + optional `visual_card` + `suggested_followups`.
- Tambah method `synthesizeQueryAnswer(...)` untuk Pass 2 (opsional): saat `financial_query` membutuhkan data historis dari `FinancialQueryExecutor`, hasil eksak dari SQLite dikirim ke Gemini agar Gemini menyusun `conversational_response` + `suggested_followups` sesuai persona yang aktif tanpa mengarang angka.

#### [MODIFY] [voice_bloc.dart](file:///c:/project/uangmu/lib/features/voice/presentation/bloc/voice_bloc.dart), [voice_event.dart](file:///c:/project/uangmu/lib/features/voice/presentation/bloc/voice_event.dart), & [voice_state.dart](file:///c:/project/uangmu/lib/features/voice/presentation/bloc/voice_state.dart)
- `VoiceBloc` menerima `FinancialQueryExecutor` (opsional/injected dengan default agar test lama tidak rusak):
  - Jika Gemini mengembalikan `financialQuery` dengan `needsLocalQuery == true` (atau periode di luar snapshot), `VoiceBloc` menjalankan `FinancialQueryExecutor.execute(...)`, menggabungkan hasilnya ke `AiVisualCardData`, lalu memanggil `geminiVoiceService.synthesizeQueryAnswer(...)` (fallback ke ringkasan lokal yang rapi bila offline/timeout pada pass 2).

---

### 4. Rich Interactive Chat UI & Multi-Turn UX

Membuat tampilan chat terasa seperti asisten keuangan modern dengan kartu visual, konfirmasi Swap/Pindah, edit/hapus, quick persona switcher, dan chip tindak lanjut.

#### [MODIFY] [voice_chat_message.dart](file:///c:/project/uangmu/lib/features/voice/domain/models/voice_chat_message.dart)
- Tambah field persistable ke `VoiceChatMessage` (`toJson`/`fromJson`):
  - `ParsedTransferItem? transfer`
  - `ParsedTransactionMutation? mutation`
  - `AiVisualCardData? visualCard`
  - `List<String> suggestedFollowups`
  - `bool isCancelled` (untuk kartu aksi yang dibatalkan user)

#### [MODIFY] [voice_chat_storage.dart](file:///c:/project/uangmu/lib/features/voice/data/services/voice_chat_storage.dart)
- Perbarui `defaultShortcuts` agar mencerminkan kemampuan Copilot:
  - `'Cek kondisi keuanganku bulan ini'`
  - `'Makan siang 25rb pakai SeaBank'`
  - `'Pindahin 200rb dari BCA ke GoPay'`

#### [NEW] [voice_visual_cards.dart](file:///c:/project/uangmu/lib/features/voice/presentation/widgets/voice_visual_cards.dart)
- Widget modular untuk menjaga `voice_assistant_bottom_sheet.dart` tetap bersih:
  - `BalanceSummaryCard`: total saldo & daftar saldo tiap dompet.
  - `CashflowSummaryCard`: pemasukan, pengeluaran, net cashflow, serta indikator perbandingan bulan lalu.
  - `CategoryBreakdownCard`: daftar top kategori dengan progress bar proporsional & nominal eksak.
  - `SavingsProgressCard`: progres target tabungan untuk dompet bertipe `savings` + sisa target.
  - `TransferConfirmationCard`: kartu preview **Swap/Pindah** (`Dompet Asal → Dompet Tujuan`, nominal, catatan, tombol **Konfirmasi Swap/Pindah** & **Batal**).
  - `MutationConfirmationCard`: kartu preview **Edit / Hapus Transaksi** (detail transaksi yang ditargetkan + perubahan, tombol **Terapkan / Hapus** & **Batal**).

#### [MODIFY] [voice_assistant_bottom_sheet.dart](file:///c:/project/uangmu/lib/features/voice/presentation/widgets/voice_assistant_bottom_sheet.dart)
- Header: tambah pill pemilih persona aktif (tap untuk ganti cepat antara 3 persona tanpa harus keluar ke Pengaturan).
- `_buildParsingContext()`: bangun `FinancialSnapshot` dari `WalletBloc` + `TransactionRepository`, ambil 6–8 pesan non-error terakhir sebagai `recentChatHistory`, dan sertakan `recentTransactions` + `_activePersona`.
- `_saveMessageTransactions(...)`: **hapus `Navigator.of(context).pop()`** agar chat tetap terbuka; tampilkan status `"Tersimpan"`, perbarui bubble dengan badge sukses, dan beri feedback ringan.
- Tambah handler `_confirmTransfer(msgId)`, `_confirmMutation(msgId)`, `_cancelAction(msgId)` yang dispatch ke `TransactionBloc` & update state bubble.
- Render `AiVisualCardData` dan barisan `suggestedFollowups` chip yang dapat diketuk untuk langsung mengirim pertanyaan lanjutan.

---

## Verification Plan

### Automated Tests
Jalankan seluruh unit & widget test Flutter setelah implementasi selesai (dan periksa analyzer):
1. `flutter analyze` — memastikan 0 error/warning baru di seluruh `lib/` dan `test/`.
2. `flutter test` — memastikan semua 18 file test eksisting (termasuk [voice_parsing_service_test.dart](file:///c:/project/uangmu/test/voice_parsing_service_test.dart), [gemini_voice_service_test.dart](file:///c:/project/uangmu/test/gemini_voice_service_test.dart), [voice_bloc_test.dart](file:///c:/project/uangmu/test/voice_bloc_test.dart), [transaction_repository_test.dart](file:///c:/project/uangmu/test/transaction_repository_test.dart), [settings_repository_test.dart](file:///c:/project/uangmu/test/settings_repository_test.dart)) tetap lulus, ditambah test baru untuk:
   - **Unit test `FinancialSnapshotBuilder` & `FinancialQueryExecutor`**: verifikasi perhitungan saldo, cashflow, perbandingan bulan lalu, filter keyword/kategori/dompet/tanggal, dan pengecualian transaksi `transfer` (`Swap/Pindah`) dari total expense/income.
   - **Unit test `AppDatabase` & `TransactionRepositoryImpl`**: verifikasi migrasi v2 → v3, `insertTransferAtomic`, `updateTransactionAtomic`, dan rollback `deleteTransactionAtomic` untuk `transfer`.
   - **Unit test `VoiceParsingService` & `GeminiVoiceService`**: verifikasi parsing 6 intent (`record_transaction`, `financial_query`, `financial_advice`, `transfer_wallet`, `edit_transaction`, `delete_transaction`), injeksi 3 persona berbeda ke system prompt, dan injeksi `recentChatHistory` + `financialSnapshot`.
   - **Unit test `VoiceBloc`**: verifikasi alur 2-langkah saat `needsLocalQuery == true` (mock Gemini + local query executor).
   - **Widget test `VoiceAssistantBottomSheet` & `SettingsScreen`**: verifikasi pemilihan 3 persona, render kartu visual (`CashflowSummaryCard`, `TransferConfirmationCard` berlabel `Swap/Pindah`, `MutationConfirmationCard`), tap follow-up chip, dan chat tetap terbuka setelah simpan transaksi.

### Manual Verification
1. Buka **Pengaturan** atau klik pill persona di header chat AI → uji pergantian antara *Teman Supportif & Cerdas*, *Asisten Profesional & Ringkas*, dan *Coach Keuangan Tegas* lalu bandingkan gaya balasan AI.
2. Catat transaksi via suara & teks (mis. `"Beli kopi 28rb pakai GoPay"`), klik **Simpan** → pastikan chat tetap terbuka, badge tersimpan muncul, dan saldo GoPay berkurang.
3. Tanya kondisi keuangan nyata (mis. `"Sisa saldo aku berapa dan bulan ini paling boros di apa?"` dan `"Pengeluaran makan bulan lalu berapa?"`) → verifikasi angka persis sama dengan data di Dashboard/Statistik dan muncul kartu visual + follow-up chips.
4. Uji simulasi/saran (mis. `"Kalau aku beli sepatu 600rb akhir bulan ini aman gak?"`) → verifikasi AI menjawab memakai angka sisa cashflow & saldo aktual user.
5. Uji **Swap/Pindah** (mis. `"Pindahin 200rb dari BCA ke GoPay"`) → konfirmasi di chat → cek riwayat transaksi menampilkan status **"Swap/Pindah"** dan total pengeluaran bulanan di Statistik tidak bertambah.
6. Uji koreksi/hapus (mis. `"Hapus transaksi kopi yang barusan"`) → konfirmasi di chat → pastikan transaksi terhapus dan saldo kembali.
