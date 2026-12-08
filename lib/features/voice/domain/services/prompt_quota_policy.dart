class PromptQuotaPolicy {
  static const Duration _jakartaOffset = Duration(hours: 7);

  const PromptQuotaPolicy();

  int dailyLimit({required bool isEmailVerified}) => isEmailVerified ? 15 : 5;

  String dayKey(DateTime instant) {
    final jakartaTime = instant.toUtc().add(_jakartaOffset);
    final year = jakartaTime.year.toString().padLeft(4, '0');
    final month = jakartaTime.month.toString().padLeft(2, '0');
    final day = jakartaTime.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  DateTime nextResetUtc(DateTime instant) {
    final jakartaTime = instant.toUtc().add(_jakartaOffset);
    final nextJakartaMidnight = DateTime.utc(
      jakartaTime.year,
      jakartaTime.month,
      jakartaTime.day + 1,
    );
    return nextJakartaMidnight.subtract(_jakartaOffset);
  }
}
