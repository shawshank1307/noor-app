import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:noor/app/constants.dart';
import 'package:noor/app/preview_mode_provider.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/features/auth/data/auth_repository.dart';
import 'package:noor/features/moments/data/image_compressor.dart';
import 'package:noor/features/moments/domain/moment_model.dart';
import 'package:noor/features/pairing/data/pairing_repository.dart';
import 'package:noor/features/settings/settings_controller.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

final previewBackendProvider = Provider<InMemoryMomentsBackend>((ref) {
  final backend = InMemoryMomentsBackend();
  backend.seedMoments(previewPairId, buildInitialPreviewMoments());
  return backend;
});

final momentsRepositoryProvider = Provider<MomentsRepository>((ref) {
  final isReady = ref.watch(firebaseReadyProvider);
  final inPreview = ref.watch(previewModeProvider);
  if (!isReady || inPreview) {
    return MomentsRepository(backend: ref.watch(previewBackendProvider));
  }
  return MomentsRepository(
    backend: FirestoreMomentsBackend(
      firestore: FirebaseFirestore.instance,
      storage: FirebaseStorage.instance,
    ),
  );
});

final momentsStreamProvider = StreamProvider<List<MomentModel>>((ref) {
  final inPreview = ref.watch(previewModeProvider);
  if (inPreview) {
    return ref.watch(momentsRepositoryProvider).watchMoments(previewPairId);
  }
  final pair = ref.watch(activePairProvider).value;
  if (pair == null) return Stream.value(const []);
  return ref.watch(momentsRepositoryProvider).watchMoments(pair.id);
});

/// Storage + Firestore backend interface enabling deterministic unit tests & preview mode.
abstract class MomentsBackend {
  Stream<List<MomentModel>> watchMoments(String pairId);

  Future<String> uploadMomentImage({
    required String pairId,
    required String momentId,
    required Uint8List bytes,
    required String contentType,
    required void Function(double progress) onProgress,
  });

  Future<void> saveMoment(MomentModel moment);

  Future<void> toggleReaction({
    required String pairId,
    required String momentId,
    required String userUid,
    required bool currentlyLiked,
  });

  Future<void> deleteMoment({
    required String pairId,
    required String momentId,
  });
}

class MomentsRepository {
  MomentsRepository({
    required MomentsBackend backend,
    ImageUploadCompressor? compressor,
    DateTime Function()? clock,
    String Function()? idGenerator,
    Duration Function(int attempt)? retryDelayForAttempt,
  }) : this._(
          backend,
          compressor ?? ImageUploadCompressor(),
          clock ?? DateTime.now,
          idGenerator ?? const Uuid().v4,
          retryDelayForAttempt ??
              ((attempt) => Duration(seconds: 2 * attempt * attempt)),
        );

  MomentsRepository._(
    this._backend,
    this._compressor,
    this._clock,
    this._idGenerator,
    this._retryDelayForAttempt,
  );

  final MomentsBackend _backend;
  final ImageUploadCompressor _compressor;
  final DateTime Function() _clock;
  final String Function() _idGenerator;
  final Duration Function(int attempt) _retryDelayForAttempt;

  Stream<List<MomentModel>> watchMoments(String pairId) =>
      _backend.watchMoments(pairId);

  static String sanitizeCaption(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length <= NoorConstants.maxCaptionLength) return trimmed;
    return trimmed.substring(0, NoorConstants.maxCaptionLength);
  }

  static String sanitizeTextMessage(String raw) {
    final trimmed = raw.trim();
    if (trimmed.length <= NoorConstants.maxTextMessageLength) return trimmed;
    return trimmed.substring(0, NoorConstants.maxTextMessageLength);
  }

  /// Sends a soft-bubble text note directly into the couple stream.
  Future<MomentModel> sendTextMessage({
    required String pairId,
    required String senderUid,
    required String senderName,
    required String text,
    String? themeId,
    String? replyToMomentId,
    String? replyPreview,
  }) async {
    final clean = sanitizeTextMessage(text);
    if (clean.isEmpty) {
      throw const StorageFailure('Message cannot be empty.');
    }
    final moment = MomentModel(
      id: _idGenerator(),
      pairId: pairId,
      senderUid: senderUid,
      senderName: senderName,
      imageUrl: '',
      caption: clean,
      type: MomentType.text,
      createdAt: _clock(),
      likedBy: const [],
      themeId: themeId,
      replyToMomentId: replyToMomentId,
      replyPreview: replyPreview,
    );
    try {
      await _backend.saveMoment(moment);
      return moment;
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  /// Compresses an image to <=1080px / <=~300KB, uploads it with progress,
  /// and automatically retries transient failures up to [maxRetries] times.
  Future<MomentModel> uploadMoment({
    required String pairId,
    required String senderUid,
    required String senderName,
    required Uint8List rawImageBytes,
    required String caption,
    required MomentType type,
    String? themeId,
    String? replyToMomentId,
    String? replyPreview,
    int maxRetries = NoorConstants.maxUploadAutoRetries,
    void Function(UploadStatus status, double progress, int attempt)? onStatus,
  }) async {
    final cleanCaption = sanitizeCaption(caption);
    final momentId = _idGenerator();

    onStatus?.call(UploadStatus.compressing, 0.08, 0);
    final compressed = await _compressor.compress(rawImageBytes);

    Object? lastError;
    for (var attempt = 1; attempt <= maxRetries + 1; attempt++) {
      try {
        onStatus?.call(
          attempt == 1 ? UploadStatus.uploading : UploadStatus.retrying,
          0.15,
          attempt,
        );

        final imageUrl = await _backend.uploadMomentImage(
          pairId: pairId,
          momentId: momentId,
          bytes: compressed.bytes,
          contentType: compressed.contentType,
          onProgress: (fraction) {
            final scaled = 0.15 + (fraction.clamp(0.0, 1.0) * 0.78);
            onStatus?.call(
              attempt == 1 ? UploadStatus.uploading : UploadStatus.retrying,
              scaled,
              attempt,
            );
          },
        );

        final moment = MomentModel(
          id: momentId,
          pairId: pairId,
          senderUid: senderUid,
          senderName: senderName,
          imageUrl: imageUrl,
          caption: cleanCaption,
          type: type,
          createdAt: _clock(),
          likedBy: const [],
          themeId: themeId,
          replyToMomentId: replyToMomentId,
          replyPreview: replyPreview,
        );
        await _backend.saveMoment(moment);
        onStatus?.call(UploadStatus.succeeded, 1.0, attempt);
        return moment;
      } catch (e) {
        lastError = e;
        if (attempt > maxRetries) break;
        onStatus?.call(UploadStatus.retrying, 0.15, attempt);
        await Future<void>.delayed(_retryDelayForAttempt(attempt));
      }
    }

    onStatus?.call(UploadStatus.failed, 0.0, maxRetries + 1);
    throw AppFailure.from(
      lastError ?? const StorageFailure('Upload failed after retries.'),
    );
  }

  Future<void> toggleReaction({
    required MomentModel moment,
    required String userUid,
  }) async {
    try {
      await _backend.toggleReaction(
        pairId: moment.pairId,
        momentId: moment.id,
        userUid: userUid,
        currentlyLiked: moment.isLikedBy(userUid),
      );
    } catch (e) {
      throw AppFailure.from(e);
    }
  }

  Future<void> deleteMoment(MomentModel moment) async {
    try {
      await _backend.deleteMoment(pairId: moment.pairId, momentId: moment.id);
    } catch (e) {
      throw AppFailure.from(e);
    }
  }
}

class FirestoreMomentsBackend implements MomentsBackend {
  FirestoreMomentsBackend({
    required FirebaseFirestore firestore,
    required FirebaseStorage storage,
  }) : this._(firestore, storage);

  FirestoreMomentsBackend._(this._firestore, this._storage);

  final FirebaseFirestore _firestore;
  final FirebaseStorage _storage;

  @override
  Stream<List<MomentModel>> watchMoments(String pairId) {
    return _firestore
        .collection('pairs')
        .doc(pairId)
        .collection('moments')
        .orderBy('createdAt', descending: true)
        .limit(60)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((doc) => MomentModel.fromMap(doc.id, pairId, doc.data()))
              .toList(),
        );
  }

  @override
  Future<String> uploadMomentImage({
    required String pairId,
    required String momentId,
    required Uint8List bytes,
    required String contentType,
    required void Function(double progress) onProgress,
  }) async {
    final ref = _storage.ref('pairs/$pairId/moments/$momentId.jpg');
    final uploadTask = ref.putData(
      bytes,
      SettableMetadata(contentType: contentType),
    );

    final sub = uploadTask.snapshotEvents.listen((snapshot) {
      if (snapshot.totalBytes > 0) {
        onProgress(snapshot.bytesTransferred / snapshot.totalBytes);
      }
    });

    try {
      final snapshot = await uploadTask;
      return await snapshot.ref.getDownloadURL();
    } finally {
      await sub.cancel();
    }
  }

  @override
  Future<void> saveMoment(MomentModel moment) async {
    final pairRef = _firestore.collection('pairs').doc(moment.pairId);
    final momentRef = pairRef.collection('moments').doc(moment.id);

    await momentRef.set(moment.toMap());
  }

  @override
  Future<void> toggleReaction({
    required String pairId,
    required String momentId,
    required String userUid,
    required bool currentlyLiked,
  }) async {
    final ref = _firestore
        .collection('pairs')
        .doc(pairId)
        .collection('moments')
        .doc(momentId);

    await ref.update({
      'likedBy': currentlyLiked
          ? FieldValue.arrayRemove([userUid])
          : FieldValue.arrayUnion([userUid]),
    });
  }

  @override
  Future<void> deleteMoment({
    required String pairId,
    required String momentId,
  }) async {
    await _firestore
        .collection('pairs')
        .doc(pairId)
        .collection('moments')
        .doc(momentId)
        .delete();
    try {
      await _storage.ref('pairs/$pairId/moments/$momentId.jpg').delete();
    } catch (_) {
      // Ignore missing blob when deleting firestore record.
    }
  }
}

/// Manages active/failed upload queue so users see live progress & can manually retry.
class PendingUploadRequest {
  const PendingUploadRequest({
    required this.localId,
    required this.pairId,
    required this.senderUid,
    required this.senderName,
    required this.rawBytes,
    required this.caption,
    required this.type,
    required this.themeId,
    this.replyToMomentId,
    this.replyPreview,
  });

  final String localId;
  final String pairId;
  final String senderUid;
  final String senderName;
  final Uint8List rawBytes;
  final String caption;
  final MomentType type;
  final String themeId;
  final String? replyToMomentId;
  final String? replyPreview;
}

class MomentUploadNotifier extends Notifier<PendingMomentUpload?> {
  PendingUploadRequest? _lastRequest;

  @override
  PendingMomentUpload? build() => null;

  Future<MomentModel?> send({
    required String pairId,
    required String senderUid,
    required String senderName,
    required Uint8List rawBytes,
    required String caption,
    required MomentType type,
    String? replyToMomentId,
    String? replyPreview,
  }) async {
    final themeId = ref.read(settingsControllerProvider).themeId.id;
    final request = PendingUploadRequest(
      localId: const Uuid().v4(),
      pairId: pairId,
      senderUid: senderUid,
      senderName: senderName,
      rawBytes: rawBytes,
      caption: caption,
      type: type,
      themeId: themeId,
      replyToMomentId: replyToMomentId,
      replyPreview: replyPreview,
    );
    _lastRequest = request;
    return _execute(request);
  }

  Future<MomentModel?> retryLast() async {
    final req = _lastRequest;
    if (req == null) return null;
    return _execute(req);
  }

  void dismiss() {
    _lastRequest = null;
    state = null;
  }

  Future<MomentModel?> _execute(PendingUploadRequest req) async {
    state = PendingMomentUpload(
      localId: req.localId,
      pairId: req.pairId,
      senderUid: req.senderUid,
      senderName: req.senderName,
      rawBytesLength: req.rawBytes.length,
      caption: req.caption,
      type: req.type,
      status: UploadStatus.compressing,
      progress: 0.05,
      attempts: 0,
    );

    try {
      final moment = await ref.read(momentsRepositoryProvider).uploadMoment(
            pairId: req.pairId,
            senderUid: req.senderUid,
            senderName: req.senderName,
            rawImageBytes: req.rawBytes,
            caption: req.caption,
            type: req.type,
            themeId: req.themeId,
            replyToMomentId: req.replyToMomentId,
            replyPreview: req.replyPreview,
            onStatus: (status, progress, attempt) {
              state = state?.copyWith(
                status: status,
                progress: progress,
                attempts: attempt,
                clearError: true,
              );
            },
          );
      _lastRequest = null;
      state = null;
      return moment;
    } catch (e) {
      state = state?.copyWith(
        status: UploadStatus.failed,
        progress: 0.0,
        errorMessage: AppFailure.from(e).message,
      );
      return null;
    }
  }
}

final momentUploadControllerProvider =
    NotifierProvider<MomentUploadNotifier, PendingMomentUpload?>(
  MomentUploadNotifier.new,
);

/// Pure in-memory moments backend for deterministic unit tests & live interactive preview.
class InMemoryMomentsBackend implements MomentsBackend {
  final Map<String, List<MomentModel>> _momentsByPair = {};
  final Map<String, Uint8List> uploadedBlobs = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();

  int remainingFailuresBeforeSuccess = 0;

  void seedMoments(String pairId, List<MomentModel> initial) {
    _momentsByPair[pairId] = List<MomentModel>.from(initial);
  }

  @override
  Stream<List<MomentModel>> watchMoments(String pairId) async* {
    yield List.unmodifiable(_momentsByPair[pairId] ?? const []);
    await for (final _ in _changes.stream) {
      yield List.unmodifiable(_momentsByPair[pairId] ?? const []);
    }
  }

  @override
  Future<String> uploadMomentImage({
    required String pairId,
    required String momentId,
    required Uint8List bytes,
    required String contentType,
    required void Function(double progress) onProgress,
  }) async {
    onProgress(0.25);
    if (remainingFailuresBeforeSuccess > 0) {
      remainingFailuresBeforeSuccess -= 1;
      throw const NetworkFailure('Simulated transient upload error');
    }
    onProgress(0.75);
    uploadedBlobs['$pairId/$momentId'] = bytes;
    onProgress(1.0);

    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/noor_preview_$momentId.jpg');
      await file.writeAsBytes(bytes, flush: true);
      return Uri.file(file.path).toString();
    } catch (_) {
      return 'https://example.invalid/$pairId/$momentId.jpg';
    }
  }

  @override
  Future<void> saveMoment(MomentModel moment) async {
    final list = _momentsByPair.putIfAbsent(moment.pairId, () => []);
    list.insert(0, moment);
    _changes.add(null);
  }

  @override
  Future<void> toggleReaction({
    required String pairId,
    required String momentId,
    required String userUid,
    required bool currentlyLiked,
  }) async {
    final list = _momentsByPair[pairId];
    if (list == null) return;
    final idx = list.indexWhere((m) => m.id == momentId);
    if (idx == -1) return;
    final existing = list[idx];
    final nextLikes = List<String>.from(existing.likedBy);
    if (currentlyLiked) {
      nextLikes.remove(userUid);
    } else if (!nextLikes.contains(userUid)) {
      nextLikes.add(userUid);
    }
    list[idx] = existing.copyWith(likedBy: nextLikes);
    _changes.add(null);
  }

  @override
  Future<void> deleteMoment({
    required String pairId,
    required String momentId,
  }) async {
    _momentsByPair[pairId]?.removeWhere((m) => m.id == momentId);
    uploadedBlobs.remove('$pairId/$momentId');
    _changes.add(null);
  }
}
