import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:noor/app/constants.dart';

enum MomentType {
  text('text'),
  photo('photo'),
  drawing('drawing');

  const MomentType(this.value);
  final String value;

  static MomentType fromValue(String? raw) {
    return switch (raw) {
      'text' => MomentType.text,
      'drawing' => MomentType.drawing,
      _ => MomentType.photo,
    };
  }
}

/// Shared text note, photo, or drawing moment stored in `pairs/{pairId}/moments/{momentId}`.
class MomentModel {
  const MomentModel({
    required this.id,
    required this.pairId,
    required this.senderUid,
    required this.senderName,
    required this.imageUrl,
    required this.caption,
    required this.type,
    required this.createdAt,
    this.likedBy = const [],
    this.themeId,
    this.replyToMomentId,
    this.replyPreview,
  });

  final String id;
  final String pairId;
  final String senderUid;
  final String senderName;
  final String imageUrl;
  final String caption;
  final MomentType type;
  final DateTime createdAt;
  final List<String> likedBy;
  final String? themeId;
  final String? replyToMomentId;
  final String? replyPreview;

  bool get isTextOnly => type == MomentType.text || imageUrl.isEmpty;
  bool get hasMedia => !isTextOnly && imageUrl.isNotEmpty;
  bool get hasReply =>
      replyToMomentId != null &&
      replyToMomentId!.isNotEmpty &&
      replyPreview != null &&
      replyPreview!.trim().isNotEmpty;

  bool isLikedBy(String uid) => likedBy.contains(uid);

  bool isFromPartner(String myUid) => senderUid != myUid;

  MomentModel copyWith({
    List<String>? likedBy,
  }) {
    return MomentModel(
      id: id,
      pairId: pairId,
      senderUid: senderUid,
      senderName: senderName,
      imageUrl: imageUrl,
      caption: caption,
      type: type,
      createdAt: createdAt,
      likedBy: likedBy ?? this.likedBy,
      themeId: themeId,
      replyToMomentId: replyToMomentId,
      replyPreview: replyPreview,
    );
  }

  Map<String, dynamic> toMap() {
    final maxLen = isTextOnly
        ? NoorConstants.maxTextMessageLength
        : NoorConstants.maxCaptionLength;
    final cleanReplyPreview = replyPreview?.trim();
    final cappedReplyPreview = cleanReplyPreview == null
        ? null
        : cleanReplyPreview.length > NoorConstants.maxReplyPreviewLength
            ? cleanReplyPreview.substring(0, NoorConstants.maxReplyPreviewLength)
            : cleanReplyPreview;

    return {
      'pairId': pairId,
      'senderUid': senderUid,
      'senderName': senderName,
      'imageUrl': imageUrl,
      'caption':
          caption.length > maxLen ? caption.substring(0, maxLen) : caption,
      'type': type.value,
      'likedBy': likedBy,
      if (themeId != null) 'themeId': themeId,
      if (replyToMomentId != null && replyToMomentId!.isNotEmpty)
        'replyToMomentId': replyToMomentId,
      if (cappedReplyPreview != null && cappedReplyPreview.isNotEmpty)
        'replyPreview': cappedReplyPreview,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory MomentModel.fromMap(
    String id,
    String pairId,
    Map<String, dynamic> data,
  ) {
    final created = data['createdAt'];
    final rawLikes = (data['likedBy'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    return MomentModel(
      id: id,
      pairId: data['pairId'] as String? ?? pairId,
      senderUid: data['senderUid'] as String? ?? '',
      senderName: (data['senderName'] as String?)?.trim().isNotEmpty == true
          ? (data['senderName'] as String).trim()
          : 'Partner',
      imageUrl: data['imageUrl'] as String? ?? '',
      caption: data['caption'] as String? ?? '',
      type: MomentType.fromValue(data['type'] as String?),
      createdAt: created is Timestamp ? created.toDate() : DateTime.now(),
      likedBy: rawLikes,
      themeId: data['themeId'] as String?,
      replyToMomentId: data['replyToMomentId'] as String?,
      replyPreview: data['replyPreview'] as String?,
    );
  }
}

enum UploadStatus {
  compressing,
  uploading,
  retrying,
  failed,
  succeeded,
}

/// Tracks active/retrying moment upload state for resilient UI feedback.
class PendingMomentUpload {
  const PendingMomentUpload({
    required this.localId,
    required this.pairId,
    required this.senderUid,
    required this.senderName,
    required this.rawBytesLength,
    required this.caption,
    required this.type,
    required this.status,
    required this.progress,
    required this.attempts,
    this.errorMessage,
  });

  final String localId;
  final String pairId;
  final String senderUid;
  final String senderName;
  final int rawBytesLength;
  final String caption;
  final MomentType type;
  final UploadStatus status;
  final double progress;
  final int attempts;
  final String? errorMessage;

  PendingMomentUpload copyWith({
    UploadStatus? status,
    double? progress,
    int? attempts,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PendingMomentUpload(
      localId: localId,
      pairId: pairId,
      senderUid: senderUid,
      senderName: senderName,
      rawBytesLength: rawBytesLength,
      caption: caption,
      type: type,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      attempts: attempts ?? this.attempts,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
