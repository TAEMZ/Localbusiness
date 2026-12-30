import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:localbusiness/widgets/app_preferences_provider.dart';
import 'package:provider/provider.dart';

/// Unified image renderer supporting bundled `asset:...` editorial images (0ms)
/// and remote `https://...` URLs via `CachedNetworkImage` with Cloudinary sizing
/// for Low-Data Mode and tasteful category fallbacks.
class SmartImage extends StatelessWidget {
  final String url;
  final BoxFit fit;
  final String? category;

  const SmartImage({
    super.key,
    required this.url,
    this.fit = BoxFit.cover,
    this.category,
  });

  static String fallbackAssetForCategory(String? category) {
    final c = (category ?? '').toLowerCase();
    if (c.contains('coffee') || c.contains('cafe')) {
      return 'assets/images/addis_coffee.png';
    }
    if (c.contains('rest') ||
        c.contains('food') ||
        c.contains('bar') ||
        c.contains('delivery')) {
      return 'assets/images/addis_restaurant.png';
    }
    if (c.contains('fit') || c.contains('gym') || c.contains('health')) {
      return 'assets/images/addis_fitness.png';
    }
    return 'assets/images/addis_boutique.png';
  }

  /// Injects automatic Cloudinary format/quality/width transforms without
  /// altering already-transformed URLs or non-Cloudinary hosts.
  static String optimizeUrl(String rawUrl, {required bool lowData}) {
    final clean = rawUrl.trim();
    if (!clean.contains('res.cloudinary.com') || !clean.contains('/upload/')) {
      return clean;
    }
    if (clean.contains('/upload/w_') || clean.contains('/upload/q_auto')) {
      return clean;
    }
    final transform = lowData
        ? '/upload/w_600,q_auto:eco,f_auto/'
        : '/upload/w_1080,q_auto,f_auto/';
    return clean.replaceFirst('/upload/', transform);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final clean = url.trim();
    final fallback = fallbackAssetForCategory(category);

    if (clean.isEmpty) {
      return Image.asset(
        fallback,
        fit: fit,
        errorBuilder: (_, __, ___) =>
            Container(color: scheme.surfaceContainerHighest),
      );
    }

    if (clean.startsWith('asset:')) {
      final path = clean.substring(6);
      return Image.asset(
        path,
        fit: fit,
        errorBuilder: (_, __, ___) => Image.asset(
          fallback,
          fit: fit,
          errorBuilder: (_, __, ___) =>
              Container(color: scheme.surfaceContainerHighest),
        ),
      );
    }

    bool lowData = false;
    try {
      lowData = Provider.of<AppPreferencesProvider>(context).lowDataMode;
    } catch (_) {}

    final optimized = optimizeUrl(clean, lowData: lowData);

    return CachedNetworkImage(
      imageUrl: optimized,
      fit: fit,
      memCacheWidth: lowData ? 600 : null,
      placeholder: (_, __) => Container(color: scheme.surfaceContainerHighest),
      errorWidget: (_, __, ___) => Image.asset(
        fallback,
        fit: fit,
        errorBuilder: (_, __, ___) =>
            Container(color: scheme.surfaceContainerHighest),
      ),
    );
  }
}
