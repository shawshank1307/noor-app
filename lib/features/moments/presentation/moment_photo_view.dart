import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:noor/core/theme/theme_tokens.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Shared image widget supporting network URLs (cached), `file://`, and `asset:`.
class MomentPhotoView extends StatelessWidget {
  const MomentPhotoView({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.errorIconSize = 44,
    this.fadeInDuration = const Duration(milliseconds: 300),
  });

  final String imageUrl;
  final BoxFit fit;
  final double errorIconSize;
  final Duration fadeInDuration;

  @override
  Widget build(BuildContext context) {
    final palette = context.jaan;

    if (imageUrl.startsWith('file://')) {
      final path = Uri.parse(imageUrl).toFilePath();
      return Image.file(
        File(path),
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => _errorFallback(palette),
      );
    }

    if (imageUrl.startsWith('asset:')) {
      return Image.asset(
        imageUrl.substring('asset:'.length),
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        errorBuilder: (_, _, _) => _errorFallback(palette),
      );
    }

    return CachedNetworkImage(
      imageUrl: imageUrl,
      fit: fit,
      width: double.infinity,
      height: double.infinity,
      fadeInDuration: fadeInDuration,
      placeholder: (_, _) => Container(
        color: palette.bgBottom,
        child: Center(
          child: CircularProgressIndicator(
            strokeWidth: 2,
            valueColor: AlwaysStoppedAnimation(palette.accentStart),
          ),
        ),
      ),
      errorWidget: (_, _, _) => _errorFallback(palette),
    );
  }

  Widget _errorFallback(JaanPalette palette) {
    return Container(
      color: palette.bgBottom,
      child: Center(
        child: Icon(
          LucideIcons.image,
          size: errorIconSize,
          color: palette.textSecondary,
        ),
      ),
    );
  }
}
