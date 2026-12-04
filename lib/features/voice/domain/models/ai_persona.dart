enum AiPersona {
  supportiveFriend,
  professionalConcise,
  strictCoach;

  String get storageKey => name;

  String get label {
    switch (this) {
      case AiPersona.supportiveFriend:
        return 'Teman Supportif & Cerdas';
      case AiPersona.professionalConcise:
        return 'Asisten Profesional & Ringkas';
      case AiPersona.strictCoach:
        return 'Coach Keuangan Tegas';
    }
  }

  String get shortLabel {
    switch (this) {
      case AiPersona.supportiveFriend:
        return 'Teman Cerdas';
      case AiPersona.professionalConcise:
        return 'Profesional';
      case AiPersona.strictCoach:
        return 'Coach Tegas';
    }
  }

  String get shortDescription {
    switch (this) {
      case AiPersona.supportiveFriend:
        return 'Hangat, akrab (aku/kamu), dan memberi insight lembut yang relevan.';
      case AiPersona.professionalConcise:
        return 'Sopan, objektif, dan langsung ke poin angka tanpa basa-basi.';
      case AiPersona.strictCoach:
        return 'Blak-blakan, anti-boros, dan tegas mengingatkan pengeluaran berlebih.';
    }
  }

  String get promptInstruction {
    switch (this) {
      case AiPersona.supportiveFriend:
        return 'Gaya bahasa: Teman Supportif & Cerdas (akrab pakai aku/kamu, hangat, empatik, tidak menghakimi, beri 1 insight praktis yang membantu jika relevan).';
      case AiPersona.professionalConcise:
        return 'Gaya bahasa: Asisten Profesional & Ringkas (sopan, netral, terstruktur, langsung ke inti angka dan fakta, hemat kata).';
      case AiPersona.strictCoach:
        return 'Gaya bahasa: Coach Keuangan Tegas / Anti-Boros (blak-blakan ala sahabat yang peduli, langsung tegur halus tapi tegas jika ada pos pengeluaran bengkak atau keinginan konsumtif yang mengancam cashflow/tabungan, beri saran aksi nyata).';
    }
  }

  static AiPersona fromStorageKey(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return AiPersona.supportiveFriend;
    }
    return AiPersona.values.firstWhere(
      (p) => p.name == raw.trim(),
      orElse: () => AiPersona.supportiveFriend,
    );
  }
}
