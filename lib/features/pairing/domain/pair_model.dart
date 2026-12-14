import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:noor/app/constants.dart';

/// Helper functions for generating, normalizing, extracting, and validating 6-char invite codes.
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

  /// Extracts a valid 6-character code from a `noor://pair?code=...` URI or
  /// plain typed/pasted 6-char key; returns empty string if invalid or untrusted URL.
  static String extractCode(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';

    final uri = Uri.tryParse(trimmed);
    if (uri != null && uri.hasScheme) {
      final isAllowedUri = (uri.scheme == NoorConstants.pairDeepLinkScheme &&
              uri.host == NoorConstants.pairDeepLinkHost) ||
          (uri.scheme == 'https' && uri.host == 'noor.app');
      if (!isAllowedUri) return '';

      final queryCode = uri.queryParameters['code'];
      if (queryCode != null && isValidFormat(queryCode)) {
        return normalize(queryCode);
      }
      if (uri.pathSegments.isNotEmpty) {
        final lastSeg = uri.pathSegments.last;
        if (isValidFormat(lastSeg)) {
          return normalize(lastSeg);
        }
      }
      return '';
    }

    final normalized = normalize(trimmed);
    if (isValidFormat(normalized)) return normalized;

    final match = RegExp(
      '([${NoorConstants.inviteCodeAlphabet}]{${NoorConstants.inviteCodeLength}})',
      caseSensitive: false,
    ).firstMatch(normalized);
    if (match != null && trimmed.length <= 40) {
      final candidate = normalize(match.group(1) ?? '');
      if (isValidFormat(candidate)) return candidate;
    }

    return '';
  }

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

  String get shareUri => NoorConstants.buildPairLink(code);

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

/// Basic partner metadata & live presence mirrored inside `pairs/{pairId}.members`.
class PairMemberInfo {
  const PairMemberInfo({
    required this.uid,
    required this.displayName,
    this.photoUrl,
    this.fcmToken,
    this.platform,
    this.statusEmoji,
    this.statusText,
    this.lastNudgeAt,
  });

  final String uid;
  final String displayName;
  final String? photoUrl;
  final String? fcmToken;
  final String? platform;
  final String? statusEmoji;
  final String? statusText;
  final DateTime? lastNudgeAt;

  bool get hasStatus =>
      (statusText != null && statusText!.trim().isNotEmpty) ||
      (statusEmoji != null && statusEmoji!.trim().isNotEmpty);

  PairMemberInfo copyWith({
    String? displayName,
    String? photoUrl,
    String? fcmToken,
    String? platform,
    String? statusEmoji,
    String? statusText,
    DateTime? lastNudgeAt,
    bool clearStatus = false,
  }) {
    return PairMemberInfo(
      uid: uid,
      displayName: displayName ?? this.displayName,
      photoUrl: photoUrl ?? this.photoUrl,
      fcmToken: fcmToken ?? this.fcmToken,
      platform: platform ?? this.platform,
      statusEmoji: clearStatus ? null : (statusEmoji ?? this.statusEmoji),
      statusText: clearStatus ? null : (statusText ?? this.statusText),
      lastNudgeAt: lastNudgeAt ?? this.lastNudgeAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'uid': uid,
        'displayName': displayName,
        if (photoUrl != null) 'photoUrl': photoUrl,
        if (fcmToken != null) 'fcmToken': fcmToken,
        if (platform != null) 'platform': platform,
        if (statusEmoji != null) 'statusEmoji': statusEmoji,
        if (statusText != null) 'statusText': statusText,
        if (lastNudgeAt != null) 'lastNudgeAt': Timestamp.fromDate(lastNudgeAt!),
      };

  factory PairMemberInfo.fromMap(String uid, Map<String, dynamic> data) {
    final rawNudge = data['lastNudgeAt'];
    return PairMemberInfo(
      uid: uid,
      displayName: (data['displayName'] as String?)?.trim().isNotEmpty == true
          ? (data['displayName'] as String).trim()
          : 'Partner',
      photoUrl: data['photoUrl'] as String?,
      fcmToken: data['fcmToken'] as String?,
      platform: data['platform'] as String?,
      statusEmoji: data['statusEmoji'] as String?,
      statusText: data['statusText'] as String?,
      lastNudgeAt: rawNudge is Timestamp ? rawNudge.toDate() : null,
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
    this.inviteCode,
  });

  final String id;
  final List<String> memberUids;
  final Map<String, PairMemberInfo> members;
  final DateTime createdAt;
  final bool isActive;
  final String? inviteCode;

  PairMemberInfo? meFor(String currentUid) => members[currentUid];

  PairMemberInfo? partnerFor(String currentUid) {
    for (final entry in members.entries) {
      if (entry.key != currentUid) return entry.value;
    }
    return null;
  }

  int daysTogether([DateTime? now]) {
    final ref = now ?? DateTime.now();
    final diff = DateTime(ref.year, ref.month, ref.day)
        .difference(DateTime(createdAt.year, createdAt.month, createdAt.day))
        .inDays;
    return diff < 0 ? 1 : diff + 1;
  }

  Map<String, dynamic> toMap() => {
        'memberUids': memberUids,
        'members': members.map((k, v) => MapEntry(k, v.toMap())),
        'createdAt': Timestamp.fromDate(createdAt),
        'isActive': isActive,
        if (inviteCode != null && inviteCode!.isNotEmpty) 'inviteCode': inviteCode,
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
      inviteCode: data['inviteCode'] as String?,
    );
  }
}
