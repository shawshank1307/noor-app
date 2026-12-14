import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/app/preview_mode_provider.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:noor/features/auth/domain/user_profile.dart';
import 'package:noor/features/pairing/domain/pair_model.dart';
import 'package:uuid/uuid.dart';

final inMemoryPairingBackendProvider = Provider<InMemoryPairingBackend>((ref) {
  final backend = InMemoryPairingBackend();
  backend.pairs[previewPairId] = previewPairModel;
  backend.seedUser(previewUserProfile);
  backend.seedUser(
    const UserProfile(
      uid: previewPartnerId,
      displayName: 'Her',
      pairId: previewPairId,
    ),
  );
  return backend;
});

final pairingRepositoryProvider = Provider<PairingRepository>((ref) {
  final isReady = ref.watch(firebaseReadyProvider);
  final inPreview = ref.watch(previewModeProvider);
  if (!isReady || inPreview) {
    return PairingRepository(backend: ref.watch(inMemoryPairingBackendProvider));
  }
  return PairingRepository(
    backend: FirestorePairingBackend(FirebaseFirestore.instance),
  );
});

final activePairProvider = StreamProvider<PairModel?>((ref) {
  final inPreview = ref.watch(previewModeProvider);
  if (inPreview) {
    return ref.watch(pairingRepositoryProvider).watchPair(previewPairId);
  }
  final isReady = ref.watch(firebaseReadyProvider);
  final profile = isReady
      ? ref.watch(currentUserProfileProvider).value
      : ref.watch(localSessionProvider);
  final pairId = profile?.pairId;
  if (pairId == null || pairId.isEmpty) return Stream.value(null);
  return ref.watch(pairingRepositoryProvider).watchPair(pairId);
});

/// Storage abstraction allowing deterministic unit tests & local preview mode.
abstract class PairingBackend {
  Future<UserProfile?> getUser(String uid);
  Future<InviteCode?> findActiveInviteByCreator(String uid, DateTime now);
  Future<InviteCode?> getInvite(String code);
  Future<void> saveInvite(InviteCode invite);
  Future<PairModel> redeemInviteTransaction({
    required String code,
    required String partnerUid,
    required String partnerName,
    required DateTime now,
    required String newPairId,
  });
  Stream<PairModel?> watchPair(String pairId);
  Future<void> updateMemberStatus({
    required String pairId,
    required String uid,
    required String emoji,
    required String statusText,
  });
  Future<void> sendNudge({
    required String pairId,
    required String uid,
    required DateTime sentAt,
  });
  Future<void> unpair(String pairId);
}

class PairingRepository {
  PairingRepository({
    required PairingBackend backend,
    DateTime Function()? clock,
    String Function()? idGenerator,
  }) : this._(
          backend,
          clock ?? DateTime.now,
          idGenerator ?? const Uuid().v4,
        );

  PairingRepository._(this._backend, this._clock, this._idGenerator);

  final PairingBackend _backend;
  final DateTime Function() _clock;
  final String Function() _idGenerator;

  /// Generates or reuses an unexpired 6-char invite code for an unpaired user.
  Future<InviteCode> generateInviteCode({
    required String uid,
    required String displayName,
    bool forceRefresh = false,
  }) async {
    final now = _clock();
    final user = await _backend.getUser(uid);
    if (user != null && user.isPaired) {
      throw const PairingFailure(
        'You are already paired. Step apart in Settings before creating a new key.',
      );
    }

    if (!forceRefresh) {
      final existing = await _backend.findActiveInviteByCreator(uid, now);
      if (existing != null && !existing.isUsed && !existing.isExpiredAt(now)) {
        return existing;
      }
    }

    // Generate collision-free 6-char code.
    String code = InviteCodeHelper.generate();
    for (var attempt = 0; attempt < 5; attempt++) {
      final collision = await _backend.getInvite(code);
      if (collision == null) break;
      code = InviteCodeHelper.generate();
    }

    final invite = InviteCode(
      code: code,
      creatorUid: uid,
      creatorName: displayName.trim().isEmpty ? 'Partner' : displayName.trim(),
      createdAt: now,
      expiresAt: now.add(NoorConstants.inviteCodeTtl),
    );
    await _backend.saveInvite(invite);
    return invite;
  }

  /// Atomically pairs two users using a QR URI or 6-character invite code.
  /// Enforces a strict 2-user lock and rejects expired, self-owned, or used codes.
  Future<PairModel> redeemInviteCode({
    required String rawCode,
    required String partnerUid,
    required String partnerName,
  }) async {
    final extracted = InviteCodeHelper.extractCode(rawCode);
    if (!InviteCodeHelper.isValidFormat(extracted)) {
      throw const PairingFailure(
        'Enter a valid 6-character key or scan a Noor QR pass.',
      );
    }

    try {
      return await _backend.redeemInviteTransaction(
        code: extracted,
        partnerUid: partnerUid,
        partnerName:
            partnerName.trim().isEmpty ? 'Partner' : partnerName.trim(),
        now: _clock(),
        newPairId: _idGenerator(),
      );
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  Stream<PairModel?> watchPair(String pairId) => _backend.watchPair(pairId);

  Future<void> updateStatus({
    required String pairId,
    required String uid,
    required String emoji,
    required String statusText,
  }) async {
    final cleanEmoji = emoji.trim();
    final cappedEmoji = cleanEmoji.length > 12
        ? cleanEmoji.substring(0, 12)
        : cleanEmoji;
    final cleanText = statusText.trim();
    final cappedText = cleanText.length > NoorConstants.maxStatusTextLength
        ? cleanText.substring(0, NoorConstants.maxStatusTextLength)
        : cleanText;
    try {
      await _backend.updateMemberStatus(
        pairId: pairId,
        uid: uid,
        emoji: cappedEmoji,
        statusText: cappedText,
      );
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  Future<void> sendNudge({
    required String pairId,
    required String uid,
  }) async {
    try {
      await _backend.sendNudge(
        pairId: pairId,
        uid: uid,
        sentAt: _clock(),
      );
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  Future<void> unpair(String pairId) async {
    try {
      await _backend.unpair(pairId);
    } catch (e) {
      throw AppFailure.from(e);
    }
  }
}

class FirestorePairingBackend implements PairingBackend {
  FirestorePairingBackend(this._firestore);

  final FirebaseFirestore _firestore;

  @override
  Future<UserProfile?> getUser(String uid) async {
    final snap = await _firestore.collection('users').doc(uid).get();
    if (!snap.exists || snap.data() == null) return null;
    return UserProfile.fromMap(snap.id, snap.data()!);
  }

  @override
  Future<InviteCode?> findActiveInviteByCreator(String uid, DateTime now) async {
    final query = await _firestore
        .collection('invites')
        .where('creatorUid', isEqualTo: uid)
        .where('usedByUid', isNull: true)
        .limit(5)
        .get();

    for (final doc in query.docs) {
      final invite = InviteCode.fromMap(doc.data());
      if (!invite.isExpiredAt(now)) return invite;
    }
    return null;
  }

  @override
  Future<InviteCode?> getInvite(String code) async {
    final snap = await _firestore.collection('invites').doc(code).get();
    if (!snap.exists || snap.data() == null) return null;
    return InviteCode.fromMap(snap.data()!);
  }

  @override
  Future<void> saveInvite(InviteCode invite) async {
    await _firestore.collection('invites').doc(invite.code).set(invite.toMap());
  }

  @override
  Future<PairModel> redeemInviteTransaction({
    required String code,
    required String partnerUid,
    required String partnerName,
    required DateTime now,
    required String newPairId,
  }) {
    return _firestore.runTransaction((tx) async {
      final inviteRef = _firestore.collection('invites').doc(code);
      final inviteSnap = await tx.get(inviteRef);
      if (!inviteSnap.exists || inviteSnap.data() == null) {
        throw const PairingFailure(
          'That key could not be found. Double-check the 6 characters.',
        );
      }

      final invite = InviteCode.fromMap(inviteSnap.data()!);
      if (invite.isUsed) {
        throw const PairingFailure('This key has already been paired.');
      }
      if (invite.isExpiredAt(now)) {
        throw const PairingFailure(
          'This key expired. Ask your partner to refresh their pass.',
        );
      }
      if (invite.creatorUid == partnerUid) {
        throw const PairingFailure('You cannot pair with your own key.');
      }

      final creatorLockRef =
          _firestore.collection('pairLocks').doc(invite.creatorUid);
      final partnerLockRef = _firestore.collection('pairLocks').doc(partnerUid);
      final creatorLockSnap = await tx.get(creatorLockRef);
      final partnerLockSnap = await tx.get(partnerLockRef);

      final creatorPairId = creatorLockSnap.data()?['pairId'] as String?;
      final partnerPairId = partnerLockSnap.data()?['pairId'] as String?;
      if ((creatorPairId != null && creatorPairId.isNotEmpty) ||
          (partnerPairId != null && partnerPairId.isNotEmpty)) {
        throw const PairingFailure(
          'One of these passes is already linked to another room.',
        );
      }

      final partnerUserSnap =
          await tx.get(_firestore.collection('users').doc(partnerUid));
      final partnerData = partnerUserSnap.data() ?? <String, dynamic>{};

      final members = {
        invite.creatorUid: PairMemberInfo(
          uid: invite.creatorUid,
          displayName: invite.creatorName,
        ),
        partnerUid: PairMemberInfo(
          uid: partnerUid,
          displayName: (partnerData['displayName'] as String?) ?? partnerName,
          photoUrl: partnerData['photoUrl'] as String?,
          fcmToken: partnerData['fcmToken'] as String?,
          platform: partnerData['platform'] as String?,
        ),
      };

      final pair = PairModel(
        id: newPairId,
        memberUids: [invite.creatorUid, partnerUid],
        members: members,
        createdAt: now,
        isActive: true,
        inviteCode: code,
      );

      final pairRef = _firestore.collection('pairs').doc(newPairId);
      final creatorRef = _firestore.collection('users').doc(invite.creatorUid);
      final partnerRef = _firestore.collection('users').doc(partnerUid);
      tx.set(pairRef, pair.toMap());
      tx.update(inviteRef, {
        'usedByUid': partnerUid,
        'pairId': newPairId,
      });
      tx.set(creatorLockRef, {'pairId': newPairId});
      tx.set(partnerLockRef, {'pairId': newPairId});
      tx.set(creatorRef, {'pairId': newPairId}, SetOptions(merge: true));
      tx.set(partnerRef, {'pairId': newPairId}, SetOptions(merge: true));

      return pair;
    });
  }

  @override
  Stream<PairModel?> watchPair(String pairId) {
    return _firestore.collection('pairs').doc(pairId).snapshots().map((snap) {
      final data = snap.data();
      if (!snap.exists || data == null) return null;
      return PairModel.fromMap(snap.id, data);
    });
  }

  @override
  Future<void> updateMemberStatus({
    required String pairId,
    required String uid,
    required String emoji,
    required String statusText,
  }) async {
    await _firestore.collection('pairs').doc(pairId).update({
      'members.$uid.statusEmoji': emoji,
      'members.$uid.statusText': statusText,
    });
  }

  @override
  Future<void> sendNudge({
    required String pairId,
    required String uid,
    required DateTime sentAt,
  }) async {
    await _firestore.collection('pairs').doc(pairId).update({
      'members.$uid.lastNudgeAt': Timestamp.fromDate(sentAt),
    });
  }

  @override
  Future<void> unpair(String pairId) async {
    final pairRef = _firestore.collection('pairs').doc(pairId);
    final pairSnap = await pairRef.get();
    if (!pairSnap.exists || pairSnap.data() == null) return;

    final pair = PairModel.fromMap(pairSnap.id, pairSnap.data()!);
    final batch = _firestore.batch();
    batch.update(pairRef, {'isActive': false});
    for (final uid in pair.memberUids) {
      batch.set(
        _firestore.collection('users').doc(uid),
        {'pairId': null},
        SetOptions(merge: true),
      );
      batch.set(
        _firestore.collection('pairLocks').doc(uid),
        {'pairId': null},
        SetOptions(merge: true),
      );
    }
    await batch.commit();
  }
}

/// Reactive in-memory backend for unit tests & offline/local interactive pairing.
class InMemoryPairingBackend implements PairingBackend {
  final Map<String, UserProfile> users = {};
  final Map<String, InviteCode> invites = {};
  final Map<String, PairModel> pairs = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();

  void seedUser(UserProfile user) {
    users[user.uid] = user;
  }

  @override
  Future<UserProfile?> getUser(String uid) async => users[uid];

  @override
  Future<InviteCode?> findActiveInviteByCreator(String uid, DateTime now) async {
    for (final invite in invites.values) {
      if (invite.creatorUid == uid &&
          !invite.isUsed &&
          !invite.isExpiredAt(now)) {
        return invite;
      }
    }
    return null;
  }

  @override
  Future<InviteCode?> getInvite(String code) async => invites[code];

  @override
  Future<void> saveInvite(InviteCode invite) async {
    invites[invite.code] = invite;
  }

  @override
  Future<PairModel> redeemInviteTransaction({
    required String code,
    required String partnerUid,
    required String partnerName,
    required DateTime now,
    required String newPairId,
  }) async {
    final invite = invites[code];
    if (invite == null) {
      throw const PairingFailure(
        'That key could not be found. Double-check the 6 characters.',
      );
    }
    if (invite.isUsed) {
      throw const PairingFailure('This key has already been paired.');
    }
    if (invite.isExpiredAt(now)) {
      throw const PairingFailure(
        'This key expired. Ask your partner to refresh their pass.',
      );
    }
    if (invite.creatorUid == partnerUid) {
      throw const PairingFailure('You cannot pair with your own key.');
    }

    final creator = users[invite.creatorUid];
    final partner = users[partnerUid];
    if ((creator?.isPaired ?? false) || (partner?.isPaired ?? false)) {
      throw const PairingFailure(
        'One of these passes is already linked to another room.',
      );
    }

    final pair = PairModel(
      id: newPairId,
      memberUids: [invite.creatorUid, partnerUid],
      members: {
        invite.creatorUid: PairMemberInfo(
          uid: invite.creatorUid,
          displayName: creator?.displayName ?? invite.creatorName,
        ),
        partnerUid: PairMemberInfo(
          uid: partnerUid,
          displayName: partner?.displayName ?? partnerName,
        ),
      },
      createdAt: now,
      isActive: true,
      inviteCode: code,
    );

    pairs[newPairId] = pair;
    invites[code] = InviteCode(
      code: invite.code,
      creatorUid: invite.creatorUid,
      creatorName: invite.creatorName,
      createdAt: invite.createdAt,
      expiresAt: invite.expiresAt,
      usedByUid: partnerUid,
      pairId: newPairId,
    );

    if (creator != null) {
      users[creator.uid] = creator.copyWith(pairId: newPairId);
    }
    users[partnerUid] = (partner ??
            UserProfile(uid: partnerUid, displayName: partnerName))
        .copyWith(pairId: newPairId);

    _changes.add(null);
    return pair;
  }

  @override
  Stream<PairModel?> watchPair(String pairId) async* {
    yield pairs[pairId];
    await for (final _ in _changes.stream) {
      yield pairs[pairId];
    }
  }

  @override
  Future<void> updateMemberStatus({
    required String pairId,
    required String uid,
    required String emoji,
    required String statusText,
  }) async {
    final pair = pairs[pairId];
    if (pair == null) return;
    final member = pair.members[uid];
    if (member == null) return;

    final nextMembers = Map<String, PairMemberInfo>.from(pair.members);
    nextMembers[uid] = member.copyWith(
      statusEmoji: emoji,
      statusText: statusText,
    );
    pairs[pairId] = PairModel(
      id: pair.id,
      memberUids: pair.memberUids,
      members: nextMembers,
      createdAt: pair.createdAt,
      isActive: pair.isActive,
    );
    _changes.add(null);
  }

  @override
  Future<void> sendNudge({
    required String pairId,
    required String uid,
    required DateTime sentAt,
  }) async {
    final pair = pairs[pairId];
    if (pair == null) return;
    final member = pair.members[uid];
    if (member == null) return;

    final nextMembers = Map<String, PairMemberInfo>.from(pair.members);
    nextMembers[uid] = member.copyWith(lastNudgeAt: sentAt);
    pairs[pairId] = PairModel(
      id: pair.id,
      memberUids: pair.memberUids,
      members: nextMembers,
      createdAt: pair.createdAt,
      isActive: pair.isActive,
    );
    _changes.add(null);
  }

  @override
  Future<void> unpair(String pairId) async {
    final pair = pairs[pairId];
    if (pair == null) return;
    pairs[pairId] = PairModel(
      id: pair.id,
      memberUids: pair.memberUids,
      members: pair.members,
      createdAt: pair.createdAt,
      isActive: false,
    );
    for (final uid in pair.memberUids) {
      final user = users[uid];
      if (user != null) {
        users[uid] = user.copyWith(clearPairId: true);
      }
    }
    _changes.add(null);
  }
}
