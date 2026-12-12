import 'dart:isolate';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image/image.dart' as img;
import 'package:noor/app/constants.dart';
import 'package:noor/core/errors/app_failure.dart';

/// Output of the client-side compression pipeline.
class CompressedImageResult {
  const CompressedImageResult({
    required this.bytes,
    required this.width,
    required this.height,
    required this.contentType,
  });

  final Uint8List bytes;
  final int width;
  final int height;
  final String contentType;

  int get sizeBytes => bytes.length;
}

/// Abstracts native vs pure-Dart image resizing/encoding so unit tests
/// run identically without platform channels.
abstract class ImageCompressDriver {
  Future<Uint8List> resizeAndEncodeJpeg({
    required Uint8List inputBytes,
    required int targetMaxDimension,
    required int quality,
  });
}

/// Pure-Dart image driver executing inside an isolate to avoid UI frame drops.
class DartImageCompressDriver implements ImageCompressDriver {
  const DartImageCompressDriver();

  @override
  Future<Uint8List> resizeAndEncodeJpeg({
    required Uint8List inputBytes,
    required int targetMaxDimension,
    required int quality,
  }) {
    return Isolate.run(() {
      final decoded = img.decodeImage(inputBytes);
      if (decoded == null) {
        throw const StorageFailure('Could not read the selected image file.');
      }

      final oriented = img.bakeOrientation(decoded);
      final maxSide = math.max(oriented.width, oriented.height);

      final img.Image resized;
      if (maxSide > targetMaxDimension) {
        if (oriented.width >= oriented.height) {
          resized = img.copyResize(
            oriented,
            width: targetMaxDimension,
            interpolation: img.Interpolation.average,
          );
        } else {
          resized = img.copyResize(
            oriented,
            height: targetMaxDimension,
            interpolation: img.Interpolation.average,
          );
        }
      } else {
        resized = oriented;
      }

      return Uint8List.fromList(img.encodeJpg(resized, quality: quality));
    });
  }
}

/// Production driver using native `flutter_image_compress` with pure-Dart fallback.
class PlatformImageCompressDriver implements ImageCompressDriver {
  PlatformImageCompressDriver({
    ImageCompressDriver? fallback,
  }) : _fallback = fallback ?? const DartImageCompressDriver();

  final ImageCompressDriver _fallback;

  @override
  Future<Uint8List> resizeAndEncodeJpeg({
    required Uint8List inputBytes,
    required int targetMaxDimension,
    required int quality,
  }) async {
    try {
      final result = await FlutterImageCompress.compressWithList(
        inputBytes,
        minWidth: targetMaxDimension,
        minHeight: targetMaxDimension,
        quality: quality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
      if (result.isNotEmpty) return result;
    } on MissingPluginException {
      // Fall back to pure-Dart isolate compression when running on desktop/VM tests.
    } catch (_) {
      // Fallback if native codec rejects an exotic format.
    }
    return _fallback.resizeAndEncodeJpeg(
      inputBytes: inputBytes,
      targetMaxDimension: targetMaxDimension,
      quality: quality,
    );
  }
}

/// Compresses photos and drawings client-side to at most 1080px and <= ~300KB.
class ImageUploadCompressor {
  ImageUploadCompressor({
    ImageCompressDriver? driver,
    this.maxDimension = NoorConstants.maxImageDimension,
    this.targetMaxBytes = NoorConstants.targetMaxImageBytes,
  }) : _driver = driver ?? PlatformImageCompressDriver();

  final ImageCompressDriver _driver;
  final int maxDimension;
  final int targetMaxBytes;

  Future<CompressedImageResult> compress(Uint8List rawBytes) async {
    if (rawBytes.isEmpty) {
      throw const StorageFailure('Selected image is empty.');
    }

    const qualitySteps = [88, 76, 64, 52, 40];
    final dimensionSteps = [
      maxDimension,
      (maxDimension * 0.80).round(),
      (maxDimension * 0.65).round(),
    ];

    Uint8List bestBytes = rawBytes;

    for (final dim in dimensionSteps) {
      for (final quality in qualitySteps) {
        final encoded = await _driver.resizeAndEncodeJpeg(
          inputBytes: rawBytes,
          targetMaxDimension: dim,
          quality: quality,
        );
        bestBytes = encoded;
        if (encoded.length <= targetMaxBytes) {
          final dims = _readDimensions(encoded);
          return CompressedImageResult(
            bytes: encoded,
            width: dims.$1,
            height: dims.$2,
            contentType: 'image/jpeg',
          );
        }
      }
    }

    final dims = _readDimensions(bestBytes);
    return CompressedImageResult(
      bytes: bestBytes,
      width: dims.$1,
      height: dims.$2,
      contentType: 'image/jpeg',
    );
  }

  (int, int) _readDimensions(Uint8List jpegBytes) {
    final decoded = img.decodeJpg(jpegBytes);
    if (decoded == null) return (maxDimension, maxDimension);
    return (decoded.width, decoded.height);
  }
}
