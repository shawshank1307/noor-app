import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noor/features/auth/domain/user_profile.dart';
import 'package:noor/features/moments/domain/moment_model.dart';
import 'package:noor/features/pairing/domain/pair_model.dart';

/// Enables an interactive offline/demo session when Firebase config files
/// (`google-services.json` / `GoogleService-Info.plist`) are not yet attached.
class PreviewModeNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void enter() => state = true;
  void exit() => state = false;
}

final previewModeProvider = NotifierProvider<PreviewModeNotifier, bool>(
  PreviewModeNotifier.new,
);

const localUserId = 'local-you';
const previewUserId = 'preview-you';
const previewPartnerId = 'preview-partner';
const previewPairId = 'preview-pair';

const previewUserProfile = UserProfile(
  uid: previewUserId,
  displayName: 'You',
  pairId: previewPairId,
);

PairModel buildPreviewPairModel({
  String myUid = previewUserId,
  String myName = 'You',
  String partnerName = 'Her',
}) {
  final now = DateTime.now();
  return PairModel(
    id: previewPairId,
    memberUids: [myUid, previewPartnerId],
    members: {
      myUid: PairMemberInfo(
        uid: myUid,
        displayName: myName.trim().isEmpty ? 'You' : myName.trim(),
        statusEmoji: 'coffee',
        statusText: 'Calm',
      ),
      previewPartnerId: PairMemberInfo(
        uid: previewPartnerId,
        displayName: partnerName.trim().isEmpty ? 'Her' : partnerName.trim(),
        statusEmoji: 'heart',
        statusText: 'Missing you',
        lastNudgeAt: now.subtract(const Duration(minutes: 12)),
      ),
    },
    createdAt: now.subtract(const Duration(days: 42)),
  );
}

final previewPairModel = buildPreviewPairModel();

List<MomentModel> buildInitialPreviewMoments({
  String myUid = previewUserId,
  String myName = 'You',
  String partnerName = 'Her',
}) {
  final now = DateTime.now();
  return [
    MomentModel(
      id: 'demo-4',
      pairId: previewPairId,
      senderUid: previewPartnerId,
      senderName: partnerName,
      imageUrl: 'asset:assets/branding/sample_moment.jpg',
      caption: 'Saved you a warm cup by the window',
      type: MomentType.photo,
      createdAt: now.subtract(const Duration(minutes: 4)),
      likedBy: [myUid],
    ),
    MomentModel(
      id: 'demo-3',
      pairId: previewPairId,
      senderUid: myUid,
      senderName: myName,
      imageUrl: '',
      caption: 'Be right there in 10 minutes',
      type: MomentType.text,
      createdAt: now.subtract(const Duration(minutes: 7)),
      replyToMomentId: 'demo-1',
      replyPreview: 'Just finished putting up the lights!',
    ),
    MomentModel(
      id: 'demo-2',
      pairId: previewPairId,
      senderUid: myUid,
      senderName: myName,
      imageUrl: '',
      caption: 'Bringing cinnamon cookies too',
      type: MomentType.text,
      createdAt: now.subtract(const Duration(minutes: 8)),
    ),
    MomentModel(
      id: 'demo-1',
      pairId: previewPairId,
      senderUid: previewPartnerId,
      senderName: partnerName,
      imageUrl: '',
      caption: 'Just finished putting up the lights!',
      type: MomentType.text,
      createdAt: now.subtract(const Duration(days: 1, minutes: 15)),
    ),
  ];
}
