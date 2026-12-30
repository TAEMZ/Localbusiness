import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/services/analytics_tracker.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/utils/business_hours.dart';
import 'package:localbusiness/views/auth/auth_modal.dart';
import 'package:localbusiness/views/user/details_page.dart';
import 'package:localbusiness/views/user/sharing_service.dart';
import 'package:localbusiness/widgets/business_reviews_sheet.dart';
import 'package:localbusiness/widgets/owner_reply_card.dart';
import 'package:localbusiness/widgets/smart_image.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';

/// Full-bleed vertical swipe feed (TikTok / Reels style) for discovering local
/// businesses with right-side Like, Bookmark, Review, Follow, and Share controls.
class ListingsFeedPage extends StatefulWidget {
  final bool isGuest;

  const ListingsFeedPage({super.key, this.isGuest = false});

  @override
  State<ListingsFeedPage> createState() => _ListingsFeedPageState();
}

class _ListingsFeedPageState extends State<ListingsFeedPage> {
  final PageController _pageController = PageController();
  int _activeIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _requireAuth(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AuthModal(role: 'user', isBottomSheet: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final provider = Provider.of<BusinessProvider>(context);
    final listings = provider.trendingBusinesses;

    if (provider.isLoadingBusinesses && listings.isEmpty) {
      return const ColoredBox(
        color: Color(0xFF0E0E0D),
        child: Center(
          child: CircularProgressIndicator(color: Color(0xFFD4955F)),
        ),
      );
    }

    if (listings.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.storefront_outlined,
                size: 48,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 12),
              Text(
                'No listings yet',
                style: AppTypography.display(context, size: 22),
              ),
              const SizedBox(height: 6),
              Text(
                'Businesses added by owners will appear here for vertical browsing.',
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      );
    }

    return ColoredBox(
      color: const Color(0xFF0E0E0D),
      child: Stack(
        children: [
          PageView.builder(
            controller: _pageController,
            scrollDirection: Axis.vertical,
            itemCount: listings.length,
            onPageChanged: (index) {
              setState(() => _activeIndex = index);
              final id = listings[index]['id']?.toString() ?? '';
              AnalyticsTracker.trackView(id);
            },
            itemBuilder: (context, index) {
              final b = listings[index];
              return _FeedSlide(
                key: ValueKey('feed-${b['id']}'),
                business: b,
                isGuest: widget.isGuest,
                onRequireAuth: () => _requireAuth(context),
              );
            },
          ),

          // Subtle position counter pill in top-right safe area
          Positioned(
            top: MediaQuery.of(context).viewPadding.top + 12,
            right: 16,
            child: IgnorePointer(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                  ),
                ),
                child: Text(
                  '${_activeIndex + 1} / ${listings.length}',
                  style: const TextStyle(
                    color: Color(0xFFF4F1EC),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedSlide extends StatefulWidget {
  final Map<String, dynamic> business;
  final bool isGuest;
  final VoidCallback onRequireAuth;

  const _FeedSlide({
    super.key,
    required this.business,
    required this.isGuest,
    required this.onRequireAuth,
  });

  @override
  State<_FeedSlide> createState() => _FeedSlideState();
}

class _FeedSlideState extends State<_FeedSlide> {
  int _photoIndex = 0;

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<BusinessProvider>(context);
    final b = widget.business;
    final id = (b['id'] ?? '').toString();
    final creatorId = (b['creatorId'] ?? '').toString();
    final name = (b['name'] ?? 'Listing').toString();
    final category = (b['category'] ?? '').toString();
    final city = (b['city'] ?? '').toString();
    final landmark = (b['landmark'] ?? '').toString().trim();
    final description = (b['description'] ?? '').toString().trim();
    final priceTier = (b['priceTier'] ?? '').toString().trim();
    final images = (b['images'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final catalog = (b['catalog'] as List<dynamic>?) ?? const [];

    final isFav = provider.isFavorite(id);
    final isSaved = provider.isBookmarked(id);
    final isFollowing = provider.isFollowing(id);
    final avg = provider.averageRatingForBusiness(id);
    final revCount = provider.reviewCountForBusiness(id);
    final hours = BusinessHours.evaluate(b);

    void openDetails() {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => DetailsPage(
            businessId: id,
            creatorId: creatorId,
          ),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // Full-bleed photography (horizontal swipe if multiple images)
        if (images.length > 1)
          PageView.builder(
            itemCount: images.length,
            onPageChanged: (i) => setState(() => _photoIndex = i),
            itemBuilder: (_, i) => SmartImage(
              url: images[i],
              category: category,
              fit: BoxFit.cover,
            ),
          )
        else
          SmartImage(
            url: images.isNotEmpty ? images.first : '',
            category: category,
            fit: BoxFit.cover,
          ),

        // Editorial vignette scrim for guaranteed 4.5:1 legibility
        const IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.24, 0.56, 1.0],
                colors: [
                  Color(0x880E0E0D),
                  Colors.transparent,
                  Color(0x440E0E0D),
                  Color(0xEC0E0E0D),
                ],
              ),
            ),
          ),
        ),

        // Right-side TikTok-style Action Rail
        Positioned(
          right: 12,
          bottom: 24,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _RailButton(
                icon: isFav
                    ? Icons.favorite_rounded
                    : Icons.favorite_outline_rounded,
                iconColor: isFav ? const Color(0xFFF97066) : Colors.white,
                label: 'Like',
                onTap: () async {
                  if (widget.isGuest ||
                      FirebaseAuth.instance.currentUser == null) {
                    widget.onRequireAuth();
                    return;
                  }
                  HapticFeedback.lightImpact();
                  await provider.toggleFavorite(b);
                  if (!context.mounted) return;
                  if (!isFav) Sonner.success(context, 'Added to favorites');
                },
              ),
              const SizedBox(height: 14),
              _RailButton(
                icon: isSaved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_outline_rounded,
                iconColor: isSaved ? AppColors.darkAccent : Colors.white,
                label: isSaved
                    ? AppLocalizations.of(context)!.saved
                    : AppLocalizations.of(context)!.save,
                onTap: () async {
                  if (widget.isGuest ||
                      FirebaseAuth.instance.currentUser == null) {
                    widget.onRequireAuth();
                    return;
                  }
                  HapticFeedback.selectionClick();
                  await provider.toggleBookmark(b);
                  if (!context.mounted) return;
                  if (!isSaved) Sonner.info(context, 'Saved to bookmarks');
                },
              ),
              const SizedBox(height: 14),
              _RailButton(
                icon: Icons.chat_bubble_outline_rounded,
                label: revCount > 0
                    ? '$revCount'
                    : AppLocalizations.of(context)!.review,
                onTap: () => BusinessReviewsSheet.show(
                  context,
                  businessId: id,
                  businessName: name,
                  category: category,
                  isGuest: widget.isGuest,
                ),
              ),
              const SizedBox(height: 14),
              _RailButton(
                icon: isFollowing
                    ? Icons.notifications_active_rounded
                    : Icons.notifications_none_rounded,
                iconColor: isFollowing ? AppColors.darkAccent : Colors.white,
                label: isFollowing
                    ? AppLocalizations.of(context)!.following
                    : AppLocalizations.of(context)!.follow,
                onTap: () async {
                  if (widget.isGuest ||
                      FirebaseAuth.instance.currentUser == null) {
                    widget.onRequireAuth();
                    return;
                  }
                  HapticFeedback.selectionClick();
                  await provider.toggleFollow(id, name);
                  if (!context.mounted) return;
                  Sonner.info(
                    context,
                    isFollowing ? 'Unfollowed $name' : 'Following $name',
                    description: isFollowing
                        ? null
                        : 'You will get alerts for new offers.',
                  );
                },
              ),
              const SizedBox(height: 14),
              _RailButton(
                icon: Icons.share_outlined,
                label: AppLocalizations.of(context)!.share,
                onTap: () => ShareService.shareBusiness(
                  name: name,
                  description: description,
                  phone: (b['phone'] ?? '').toString(),
                  category: category,
                  context: context,
                ),
              ),
            ],
          ),
        ),

        // Bottom-left Editorial Listing Overlay
        Positioned(
          left: 16,
          right: 84,
          bottom: 24,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: openDetails,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (images.length > 1) ...[
                  Row(
                    children: List.generate(
                      images.length,
                      (i) => AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        margin: const EdgeInsets.only(right: 4),
                        width: _photoIndex == i ? 18 : 5,
                        height: 4,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(99),
                          color: _photoIndex == i
                              ? const Color(0xFFF4F1EC)
                              : Colors.white.withValues(alpha: 0.4),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (category.isNotEmpty)
                      _OverlayTag(label: category.toUpperCase()),
                    if (hours.isKnown) _OverlayTag(label: hours.label),
                    if (priceTier.isNotEmpty) _OverlayTag(label: priceTier),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.display(
                          context,
                          size: 27,
                          color: const Color(0xFFF4F1EC),
                          height: 1.08,
                        ),
                      ),
                    ),
                    if (provider.isBusinessOwnerVerified(b)) ...[
                      const SizedBox(width: 6),
                      const VerifiedBadge(size: 20),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 14,
                      color: Color(0xFFD6D3D1),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(
                        landmark.isNotEmpty ? '$city · $landmark' : city,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFFD6D3D1),
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Text(
                    description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFE7E5E4),
                      fontSize: 12.5,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (revCount > 0) ...[
                      const Icon(
                        Icons.star_rounded,
                        size: 15,
                        color: AppColors.darkAccent,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${avg.toStringAsFixed(1)} ($revCount)',
                        style: const TextStyle(
                          color: Color(0xFFF4F1EC),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF4F1EC),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        catalog.isNotEmpty
                            ? 'View menu (${catalog.length})'
                            : 'View details',
                        style: const TextStyle(
                          color: Color(0xFF141413),
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RailButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  const _RailButton({
    required this.icon,
    this.iconColor = Colors.white,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.black.withValues(alpha: 0.48),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.18),
                ),
              ),
              child: Icon(icon, size: 22, color: iconColor),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(
                color: Color(0xFFF4F1EC),
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                shadows: [
                  Shadow(color: Color(0xAA000000), blurRadius: 6),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OverlayTag extends StatelessWidget {
  final String label;
  const _OverlayTag({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.52),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: const TextStyle(
          color: Color(0xFFF4F1EC),
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}
