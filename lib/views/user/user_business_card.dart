import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/utils/business_hours.dart';
import 'package:localbusiness/utils/distance_utils.dart';
import 'package:localbusiness/views/user/details_page.dart';
import 'package:localbusiness/widgets/owner_reply_card.dart';
import 'package:localbusiness/widgets/smart_image.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';

class UserBusinessCard extends StatelessWidget {
  final Map<String, dynamic> businessData;
  final VoidCallback? onRemove;
  final String removeLabel;
  final double? distance;

  const UserBusinessCard({
    super.key,
    required this.businessData,
    this.onRemove,
    this.removeLabel = 'Remove',
    this.distance,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final provider = Provider.of<BusinessProvider>(context);

    final id = (businessData['id'] ?? '').toString();
    final creatorId = (businessData['creatorId'] ?? '').toString();
    final name = (businessData['name'] ?? 'Untitled Business').toString();
    final description = (businessData['description'] ?? '').toString().trim();
    final category = (businessData['category'] ?? '').toString().trim();
    final city = (businessData['city'] ?? '').toString().trim();
    final imageUrls =
        (businessData['images'] as List<dynamic>?)?.cast<String>() ?? [];

    final isFavorite = provider.isFavorite(id);
    final isBookmarked = provider.isBookmarked(id);
    final avgRating = provider.averageRatingForBusiness(id);
    final reviewCount = provider.reviewCountForBusiness(id);
    final hoursStatus = BusinessHours.evaluate(businessData);

    final badgeBg = isDark ? AppColors.badgeDarkBg : AppColors.badgeLightBg;
    final badgeFg = isDark ? AppColors.badgeDarkFg : AppColors.badgeLightFg;

    Future<void> toggleSaved(String kind) async {
      if (FirebaseAuth.instance.currentUser == null) {
        Sonner.info(
          context,
          'Sign in required',
          description: 'Create an account or sign in to save places.',
        );
        return;
      }
      HapticFeedback.selectionClick();
      if (kind == 'fav') {
        final was = provider.isFavorite(id);
        await provider.toggleFavorite(businessData);
        if (!context.mounted) return;
        Sonner.success(
          context,
          was ? 'Removed from favorites' : 'Saved to favorites',
          description: name,
        );
      } else {
        final was = provider.isBookmarked(id);
        await provider.toggleBookmark(businessData);
        if (!context.mounted) return;
        Sonner.success(
          context,
          was ? 'Bookmark removed' : 'Bookmarked',
          description: name,
        );
      }
    }

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => DetailsPage(
                businessId: id,
                creatorId: creatorId,
              ),
            ),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (imageUrls.isNotEmpty)
                    _ImageCarousel(imageUrls: imageUrls, category: category)
                  else
                    SmartImage(url: '', category: category),
                  // Subtle bottom scrim for crisp badge legibility
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 56,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.black.withValues(alpha: 0.45),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (category.isNotEmpty)
                    Positioned(
                      left: 12,
                      top: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          category,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  if (reviewCount > 0)
                    Positioned(
                      right: 12,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 13,
                              color: AppColors.ratingStar,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${avgRating.toStringAsFixed(1)} ($reviewCount)',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.25,
                                    ),
                                  ),
                                ),
                                if (provider.isBusinessOwnerVerified(businessData)) ...[
                                  const SizedBox(width: 5),
                                  const VerifiedBadge(size: 16),
                                ],
                              ],
                            ),
                            if (description.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                description,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Bottom Metadata + Action Row
                  Row(
                    children: [
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (city.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.location_on_outlined,
                                      size: 12.5,
                                      color: badgeFg,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      city,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: badgeFg,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            if (hoursStatus.isKnown)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: hoursStatus.isOpen
                                      ? badgeBg
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: hoursStatus.isOpen
                                        ? scheme.outline
                                        : scheme.outline.withValues(alpha: 0.6),
                                  ),
                                ),
                                child: Text(
                                  hoursStatus.label,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: hoursStatus.isOpen
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: hoursStatus.isOpen
                                        ? badgeFg
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            if (distance != null)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  DistanceUtils.compactLabel(
                                    distance!,
                                    AppLocalizations.of(context)!,
                                  ),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      if (onRemove != null) ...[
                        const SizedBox(width: 8),
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: scheme.error,
                            backgroundColor:
                                scheme.errorContainer.withValues(alpha: 0.65),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: const Size(0, 34),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          icon: const Icon(Icons.delete_outline_rounded, size: 16),
                          label: Text(
                            removeLabel,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: onRemove,
                        ),
                      ] else ...[
                        _IconActionPill(
                          icon: isFavorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_outline_rounded,
                          color: isFavorite
                              ? scheme.error
                              : scheme.onSurfaceVariant,
                          bg: isFavorite
                              ? scheme.errorContainer.withValues(alpha: 0.7)
                              : scheme.surfaceContainerHighest,
                          tooltip: isFavorite
                              ? 'Remove favorite'
                              : 'Add to favorites',
                          onTap: () => toggleSaved('fav'),
                        ),
                        const SizedBox(width: 8),
                        _IconActionPill(
                          icon: isBookmarked
                              ? Icons.bookmark_rounded
                              : Icons.bookmark_outline_rounded,
                          color: isBookmarked
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                          bg: isBookmarked
                              ? scheme.primaryContainer
                              : scheme.surfaceContainerHighest,
                          tooltip:
                              isBookmarked ? 'Remove bookmark' : 'Bookmark',
                          onTap: () => toggleSaved('bm'),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconActionPill extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color bg;
  final String tooltip;
  final VoidCallback onTap;

  const _IconActionPill({
    required this.icon,
    required this.color,
    required this.bg,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 19, color: color),
          ),
        ),
      ),
    );
  }
}

class _ImageCarousel extends StatefulWidget {
  final List<String> imageUrls;
  final String? category;

  const _ImageCarousel({required this.imageUrls, this.category});

  @override
  State<_ImageCarousel> createState() => _ImageCarouselState();
}

class _ImageCarouselState extends State<_ImageCarousel> {
  int _currentPage = 0;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: widget.imageUrls.length,
          onPageChanged: (index) => setState(() => _currentPage = index),
          itemBuilder: (_, index) => SmartImage(
            url: widget.imageUrls[index],
            category: widget.category,
          ),
        ),
        if (widget.imageUrls.length > 1)
          Positioned(
            bottom: 10,
            left: 12,
            child: Row(
              children: List.generate(
                widget.imageUrls.length,
                (index) => AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.only(right: 4),
                  width: _currentPage == index ? 16 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    color: _currentPage == index
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
