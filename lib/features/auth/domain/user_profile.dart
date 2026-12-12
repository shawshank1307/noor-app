import 'package:cloud_firestore/cloud_firestore.dart';

/// Authenticated user record stored in `users/{uid}`.
class UserProfile {
  const UserProfile({
    required this.uid,
    required this.displayName,
    this.email,
    this.phoneNumber,
    this.photoUrl,
    this.pairId,
    this.fcmToken,
    this.platform,
    this.createdAt,
  });

  final String uid;
  final String displayName;
  final String? email;
  final String? phoneNumber;
  final String? photoUrl;
  final String? pairId;
  final String? fcmToken;
  final String? platform;
  final DateTime? createdAt;

  bool get isPaired => pairId != null && pairId!.isNotEmpty;

  UserProfile copyWith({
    String? displayName,
    String? email,
    String? phoneNumber,
    String? photoUrl,
    String? pairId,
    bool clearPairId = false,
    String? fcmToken,
    String? platform,
  }) {
    return UserProfile(
      uid: uid,
      displayName: displayName ?? this.displayName,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      photoUrl: photoUrl ?? this.photoUrl,
      pairId: clearPairId ? null : (pairId ?? this.pairId),
      fcmToken: fcmToken ?? this.fcmToken,
      platform: platform ?? this.platform,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'displayName': displayName,
      'email': email,
      'phoneNumber': phoneNumber,
      'photoUrl': photoUrl,
      'pairId': pairId,
      'fcmToken': fcmToken,
      'platform': platform,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
    };
  }

  factory UserProfile.fromMap(String uid, Map<String, dynamic> data) {
    final created = data['createdAt'];
    return UserProfile(
      uid: uid,
      displayName: (data['displayName'] as String?)?.trim().isNotEmpty == true
          ? (data['displayName'] as String).trim()
          : 'Partner',
      email: data['email'] as String?,
      phoneNumber: data['phoneNumber'] as String?,
      photoUrl: data['photoUrl'] as String?,
      pairId: data['pairId'] as String?,
      fcmToken: data['fcmToken'] as String?,
      platform: data['platform'] as String?,
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }
}
