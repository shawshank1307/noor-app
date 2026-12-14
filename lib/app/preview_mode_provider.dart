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

/// Initial demo state contains only a clean vector drawing preview (zero texting,
/// zero AI-generated photography). Users can draw or pick photos live.
List<MomentModel> buildInitialPreviewMoments({
  String myUid = previewUserId,
  String myName = 'You',
  String partnerName = 'Her',
}) {
  final now = DateTime.now();
  return [
    MomentModel(
      id: 'demo-sketch-1',
      pairId: previewPairId,
      senderUid: previewPartnerId,
      senderName: partnerName,
      imageUrl: 'sketch:preview_heart',
      caption: 'Pinned a little sketch to your widget',
      type: MomentType.drawing,
      createdAt: now.subtract(const Duration(minutes: 6)),
      likedBy: [myUid],
    ),
  ];
}
