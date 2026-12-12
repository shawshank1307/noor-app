import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:noor/app/constants.dart';

/// Helper functions for generating, normalizing, and validating 6-char invite codes.
class InviteCodeHelper {
  const InviteCodeHelper._();

  static String generate({Random? random}) {
    final rng = random ?? Random.secure();
    const alphabet = NoorConstants.inviteCodeAlphabet;
    return List.generate(
      NoorConstants.inviteCodeLength,
      (_) => alphabet[rng.nextInt(alphabet.length)],
    ).join();
  }

  static String normalize(String raw) =>
      raw.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();

  static bool isValidFormat(String raw) {
    final normalized = normalize(raw);
    if (normalized.length != NoorConstants.inviteCodeLength) return false;
    for (final codeUnit in normalized.codeUnits) {
      final char = String.fromCharCode(codeUnit);
      if (!NoorConstants.inviteCodeAlphabet.contains(char)) {
        return false;
      }
    }
    return true;
  }
}

/// Invite record stored in `invites/{code}`.
class InviteCode {
  const InviteCode({
    required this.code,
    required this.creatorUid,
    required this.creatorName,
    required this.createdAt,
    required this.expiresAt,
    this.usedByUid,
    this.pairId,
  });

  final String code;
  final String creatorUid;
  final String creatorName;
  final DateTime createdAt;
  final DateTime expiresAt;
  final String? usedByUid;
  final String? pairId;

  bool get isUsed => usedByUid != null && usedByUid!.isNotEmpty;

  bool isExpiredAt(DateTime now) => now.isAfter(expiresAt);

  Map<String, dynamic> toMap() => {
        'code': code,
        'creatorUid': creatorUid,
        'creatorName': creatorName,
        'createdAt': Timestamp.fromDate(createdAt),
        'expiresAt': Timestamp.fromDate(expiresAt),
        'usedByUid': usedByUid,
        'pairId': pairId,
      };

  factory InviteCode.fromMap(Map<String, dynamic> data) {
    final created = data['createdAt'];
    final expires = data['expiresAt'];
    return InviteCode(
      code: data['code'] as String? ?? '',
      creatorUid: data['creatorUid'] as String? ?? '',
      creatorName: data['creatorName'] as String? ?? 'Partner',
      createdAt: created is Timestamp ? created.toDate() : DateTime.now(),
      expiresAt: expires is Timestamp
          ? expires.toDate()
          : DateTime.now().add(NoorConstants.inviteCodeTtl),
      usedByUid: data['usedByUid'] as String?,
      pairId: data['pairId'] as String?,
    );
  }
}

/// Basic partner metadata mirrored inside `pairs/{pairId}.members`.
class PairMemberInfo {
  const PairMemberInfo({
    required this.uid,
    required this.displayName,
    this.photoUrl,
    this.fcmToken,
    this.platform,
  });

  final String uid;
  final String displayName;
  final String? photoUrl;
  final String? fcmToken;
  final String? platform;

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'displayName': displayName,
        if (photoUrl != null) 'photoUrl': photoUrl,
        if (fcmToken != null) 'fcmToken': fcmToken,
        if (platform != null) 'platform': platform,
      };

  factory PairMemberInfo.fromMap(String uid, Map<String, dynamic> data) {
    return PairMemberInfo(
      uid: uid,
      displayName: (data['displayName'] as String?)?.trim().isNotEmpty == true
          ? (data['displayName'] as String).trim()
          : 'Partner',
      photoUrl: data['photoUrl'] as String?,
      fcmToken: data['fcmToken'] as String?,
      platform: data['platform'] as String?,
    );
  }
}

/// Locked 2-person couple room stored in `pairs/{pairId}`.
class PairModel {
  const PairModel({
    required this.id,
    required this.memberUids,
    required this.members,
    required this.createdAt,
    this.isActive = true,
  });

  final String id;
  final List<String> memberUids;
  final Map<String, PairMemberInfo> members;
  final DateTime createdAt;
  final bool isActive;

  PairMemberInfo? partnerFor(String currentUid) {
    for (final entry in members.entries) {
      if (entry.key != currentUid) return entry.value;
    }
    return null;
  }

  Map<String, dynamic> toMap() => {
        'memberUids': memberUids,
        'members': members.map((k, v) => MapEntry(k, v.toMap())),
        'createdAt': Timestamp.fromDate(createdAt),
        'isActive': isActive,
      };

  factory PairModel.fromMap(String id, Map<String, dynamic> data) {
    final rawMembers =
        (data['members'] as Map<String, dynamic>?) ?? <String, dynamic>{};
    final parsedMembers = rawMembers.map(
      (k, v) => MapEntry(
        k,
        PairMemberInfo.fromMap(k, Map<String, dynamic>.from(v as Map)),
      ),
    );
    final rawUids = (data['memberUids'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    final created = data['createdAt'];

    return PairModel(
      id: id,
      memberUids: rawUids,
      members: parsedMembers,
      createdAt: created is Timestamp ? created.toDate() : DateTime.now(),
      isActive: data['isActive'] as bool? ?? true,
    );
  }
}
