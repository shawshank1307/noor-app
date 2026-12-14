import 'package:flutter_test/flutter_test.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/features/auth/domain/user_profile.dart';
import 'package:noor/features/pairing/data/pairing_repository.dart';
import 'package:noor/features/pairing/domain/pair_model.dart';

void main() {
  group('InviteCodeHelper', () {
    test('generates 6-character code using unambiguous alphabet', () {
      for (var i = 0; i < 40; i++) {
        final code = InviteCodeHelper.generate();
        expect(code.length, NoorConstants.inviteCodeLength);
        expect(InviteCodeHelper.isValidFormat(code), isTrue);
        expect(code.contains('0'), isFalse);
        expect(code.contains('O'), isFalse);
        expect(code.contains('1'), isFalse);
        expect(code.contains('I'), isFalse);
      }
    });

    test('normalizes whitespace, dashes, and lowercase', () {
      expect(InviteCodeHelper.normalize(' k8p-2wr '), 'K8P2WR');
      expect(InviteCodeHelper.isValidFormat(' k8p-2wr '), isTrue);
      expect(InviteCodeHelper.isValidFormat('ABC'), isFalse);
      expect(InviteCodeHelper.isValidFormat('O01IAB'), isFalse);
    });

    test('extracts valid 6-char keys from noor://pair QR deep links & raw text',
        () {
      expect(InviteCodeHelper.extractCode('noor://pair?code=K8P2WR'), 'K8P2WR');
      expect(
        InviteCodeHelper.extractCode('https://noor.app/pair?code=k8p-2wr'),
        'K8P2WR',
      );
      expect(InviteCodeHelper.extractCode('Join with key: k8p 2wr'), 'K8P2WR');
      expect(InviteCodeHelper.extractCode('https://evil.example/K8P2WR'), '');
      expect(InviteCodeHelper.extractCode('not-a-noor-qr'), '');
      expect(InviteCodeHelper.extractCode('noor://pair?code=O01IAB'), '');
    });
  });

  group('PairingRepository', () {
    late InMemoryPairingBackend backend;
    late DateTime now;
    late PairingRepository repo;

    setUp(() {
      backend = InMemoryPairingBackend();
      now = DateTime(2026, 12, 12, 20, 0);
      backend.seedUser(
        const UserProfile(uid: 'user-a', displayName: 'Shashank'),
      );
      backend.seedUser(
        const UserProfile(uid: 'user-b', displayName: 'Her'),
      );
      backend.seedUser(
        const UserProfile(uid: 'user-c', displayName: 'Intruder'),
      );
      repo = PairingRepository(
        backend: backend,
        clock: () => now,
        idGenerator: () => 'pair-123',
      );
    });

    test('generates and reuses active invite code for unpaired user', () async {
      final first = await repo.generateInviteCode(
        uid: 'user-a',
        displayName: 'Shashank',
      );
      final second = await repo.generateInviteCode(
        uid: 'user-a',
        displayName: 'Shashank',
      );
      expect(first.code, second.code);
      expect(first.creatorUid, 'user-a');
      expect(first.isUsed, isFalse);

      final refreshed = await repo.generateInviteCode(
        uid: 'user-a',
        displayName: 'Shashank',
        forceRefresh: true,
      );
      expect(refreshed.code.length, 6);
    });

    test('pairs exactly two users atomically and blocks any third user', () async {
      final invite = await repo.generateInviteCode(
        uid: 'user-a',
        displayName: 'Shashank',
      );

      final pair = await repo.redeemInviteCode(
        rawCode: invite.code.toLowerCase(),
        partnerUid: 'user-b',
        partnerName: 'Her',
      );

      expect(pair.id, 'pair-123');
      expect(pair.memberUids, equals(['user-a', 'user-b']));
      expect(pair.memberUids.length, 2);
      expect(pair.partnerFor('user-a')?.displayName, 'Her');
      expect(pair.partnerFor('user-b')?.displayName, 'Shashank');

      // Third user cannot reuse the invite code.
      await expectLater(
        () => repo.redeemInviteCode(
          rawCode: invite.code,
          partnerUid: 'user-c',
          partnerName: 'Intruder',
        ),
        throwsA(isA<PairingFailure>()),
      );

      // Already-paired user cannot generate a new invite code.
      await expectLater(
        () => repo.generateInviteCode(
          uid: 'user-a',
          displayName: 'Shashank',
        ),
        throwsA(isA<PairingFailure>()),
      );
    });

    test('rejects self-pairing, invalid format, unknown, and expired codes', () async {
      final invite = await repo.generateInviteCode(
        uid: 'user-a',
        displayName: 'Shashank',
      );

      await expectLater(
        () => repo.redeemInviteCode(
          rawCode: invite.code,
          partnerUid: 'user-a',
          partnerName: 'Shashank',
        ),
        throwsA(isA<PairingFailure>()),
      );

      await expectLater(
        () => repo.redeemInviteCode(
          rawCode: 'BAD',
          partnerUid: 'user-b',
          partnerName: 'Her',
        ),
        throwsA(isA<PairingFailure>()),
      );

      await expectLater(
        () => repo.redeemInviteCode(
          rawCode: 'ZZZZZZ',
          partnerUid: 'user-b',
          partnerName: 'Her',
        ),
        throwsA(isA<PairingFailure>()),
      );

      // Advance clock beyond 24h TTL.
      now = now.add(const Duration(hours: 25));
      await expectLater(
        () => repo.redeemInviteCode(
          rawCode: invite.code,
          partnerUid: 'user-b',
          partnerName: 'Her',
        ),
        throwsA(isA<PairingFailure>()),
      );
    });

    test('unpair clears pair lock for both users', () async {
      final invite = await repo.generateInviteCode(
        uid: 'user-a',
        displayName: 'Shashank',
      );
      await repo.redeemInviteCode(
        rawCode: invite.code,
        partnerUid: 'user-b',
        partnerName: 'Her',
      );

      await repo.unpair('pair-123');
      expect((await backend.getUser('user-a'))?.isPaired, isFalse);
      expect((await backend.getUser('user-b'))?.isPaired, isFalse);
    });

    test('updates member mood status, records nudge timestamp, and computes days together',
        () async {
      final invite = await repo.generateInviteCode(
        uid: 'user-a',
        displayName: 'Shashank',
      );
      final pair = await repo.redeemInviteCode(
        rawCode: 'noor://pair?code=${invite.code}',
        partnerUid: 'user-b',
        partnerName: 'Her',
      );

      expect(pair.daysTogether(now), 1);
      expect(pair.daysTogether(now.add(const Duration(days: 6))), 7);

      await repo.updateStatus(
        pairId: pair.id,
        uid: 'user-a',
        emoji: '🤍',
        statusText: 'Missing you',
      );
      await repo.sendNudge(pairId: pair.id, uid: 'user-b');

      final updated = await backend.watchPair(pair.id).first;
      expect(updated?.meFor('user-a')?.statusEmoji, '🤍');
      expect(updated?.meFor('user-a')?.statusText, 'Missing you');
      expect(updated?.meFor('user-b')?.lastNudgeAt, now);
    });
  });
}
