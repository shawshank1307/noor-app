import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:noor/app/constants.dart';
import 'package:noor/core/errors/app_failure.dart';
import 'package:noor/features/moments/data/image_compressor.dart';
import 'package:noor/features/moments/data/moments_repository.dart';
import 'package:noor/features/moments/domain/moment_model.dart';

Uint8List _createSyntheticNoisyPng({
  required int width,
  required int height,
}) {
  final image = img.Image(width: width, height: height);
  final rng = math.Random(42);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      image.setPixelRgb(
        x,
        y,
        (x * 7 + rng.nextInt(90)) % 256,
        (y * 5 + rng.nextInt(90)) % 256,
        ((x + y) * 3 + rng.nextInt(90)) % 256,
      );
    }
  }
  return Uint8List.fromList(img.encodePng(image));
}

void main() {
  group('ImageUploadCompressor', () {
    test('resizes oversized photo to max 1080px and compresses under 300KB', () async {
      final raw = _createSyntheticNoisyPng(width: 2400, height: 1800);
      final compressor = ImageUploadCompressor(
        driver: const DartImageCompressDriver(),
      );

      final result = await compressor.compress(raw);

      expect(result.width, lessThanOrEqualTo(NoorConstants.maxImageDimension));
      expect(result.height, lessThanOrEqualTo(NoorConstants.maxImageDimension));
      expect(result.width / result.height, closeTo(4 / 3, 0.05));
      expect(result.sizeBytes, lessThanOrEqualTo(NoorConstants.targetMaxImageBytes));
      expect(result.contentType, 'image/jpeg');
    });

    test('rejects empty image payload with StorageFailure', () async {
      final compressor = ImageUploadCompressor(
        driver: const DartImageCompressDriver(),
      );
      await expectLater(
        () => compressor.compress(Uint8List(0)),
        throwsA(isA<StorageFailure>()),
      );
    });
  });

  group('MomentsRepository upload pipeline', () {
    late InMemoryMomentsBackend backend;
    late MomentsRepository repo;
    late Uint8List sampleImage;

    setUp(() {
      backend = InMemoryMomentsBackend();
      repo = MomentsRepository(
        backend: backend,
        compressor: ImageUploadCompressor(
          driver: const DartImageCompressDriver(),
        ),
        clock: () => DateTime(2026, 12, 12, 20, 30),
        idGenerator: () => 'moment-001',
        retryDelayForAttempt: (_) => const Duration(milliseconds: 1),
      );
      sampleImage = _createSyntheticNoisyPng(width: 1200, height: 1200);
    });

    test('compresses, uploads with progress, and clamps caption to 60 chars', () async {
      final statuses = <UploadStatus>[];
      final progresses = <double>[];

      final longCaption =
          'A' * 75; // Exceeds 60-char limit and must be clamped cleanly.

      final moment = await repo.uploadMoment(
        pairId: 'pair-1',
        senderUid: 'user-a',
        senderName: 'Shashank',
        rawImageBytes: sampleImage,
        caption: '  $longCaption  ',
        type: MomentType.photo,
        onStatus: (status, progress, _) {
          statuses.add(status);
          progresses.add(progress);
        },
      );

      expect(moment.id, 'moment-001');
      expect(moment.caption.length, NoorConstants.maxCaptionLength);
      expect(statuses.first, UploadStatus.compressing);
      expect(statuses, contains(UploadStatus.uploading));
      expect(statuses.last, UploadStatus.succeeded);
      expect(progresses.last, 1.0);
      expect(
        backend.uploadedBlobs['pair-1/moment-001']!.length,
        lessThanOrEqualTo(NoorConstants.targetMaxImageBytes),
      );
    });

    test('automatically retries transient upload failures and succeeds', () async {
      backend.remainingFailuresBeforeSuccess = 2;
      final statuses = <UploadStatus>[];

      final moment = await repo.uploadMoment(
        pairId: 'pair-1',
        senderUid: 'user-a',
        senderName: 'Shashank',
        rawImageBytes: sampleImage,
        caption: 'Late night tea',
        type: MomentType.photo,
        maxRetries: 3,
        onStatus: (status, _, _) => statuses.add(status),
      );

      expect(moment.id, 'moment-001');
      expect(statuses, contains(UploadStatus.retrying));
      expect(statuses.last, UploadStatus.succeeded);
    });

    test('fails cleanly after exhausting max retries', () async {
      backend.remainingFailuresBeforeSuccess = 10;
      final statuses = <UploadStatus>[];

      await expectLater(
        () => repo.uploadMoment(
          pairId: 'pair-1',
          senderUid: 'user-a',
          senderName: 'Shashank',
          rawImageBytes: sampleImage,
          caption: 'Offline test',
          type: MomentType.photo,
          maxRetries: 2,
          onStatus: (status, _, _) => statuses.add(status),
        ),
        throwsA(isA<NetworkFailure>()),
      );

      expect(statuses.last, UploadStatus.failed);
    });

    test('toggles heart reaction for partner moment', () async {
      final moment = await repo.uploadMoment(
        pairId: 'pair-1',
        senderUid: 'user-a',
        senderName: 'Shashank',
        rawImageBytes: sampleImage,
        caption: 'Heart test',
        type: MomentType.photo,
      );

      await repo.toggleReaction(moment: moment, userUid: 'user-b');
      final afterLike = await repo.watchMoments('pair-1').first;
      expect(afterLike.first.likedBy, contains('user-b'));

      await repo.toggleReaction(moment: afterLike.first, userUid: 'user-b');
      final afterUnlike = await repo.watchMoments('pair-1').first;
      expect(afterUnlike.first.likedBy, isEmpty);
    });
  });
}
