import 'package:flutter_test/flutter_test.dart';
import 'package:uangmu/features/voice/domain/services/prompt_quota_policy.dart';

void main() {
  const policy = PromptQuotaPolicy();

  group('PromptQuotaPolicy', () {
    test('grants five prompts to guests and fifteen to verified accounts', () {
      expect(policy.dailyLimit(isEmailVerified: false), 5);
      expect(policy.dailyLimit(isEmailVerified: true), 15);
    });

    test('uses the Jakarta calendar day and calculates the next WIB reset', () {
      final beforeMidnightJakarta = DateTime.utc(2026, 12, 6, 16, 59, 59);
      final midnightJakarta = DateTime.utc(2026, 12, 6, 17);

      expect(policy.dayKey(beforeMidnightJakarta), '2026-12-06');
      expect(policy.dayKey(midnightJakarta), '2026-12-07');
      expect(
        policy.nextResetUtc(beforeMidnightJakarta),
        DateTime.utc(2026, 12, 6, 17),
      );
    });
  });
}
