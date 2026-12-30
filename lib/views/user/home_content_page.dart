import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/utils/business_hours.dart';
import 'package:localbusiness/views/user/business_shortcuts.dart';
import 'package:localbusiness/views/user/details_page.dart';
import 'package:localbusiness/views/user/near_you_section.dart';
import 'package:localbusiness/views/user/search_bar.dart';
import 'package:localbusiness/widgets/fade_slide_in.dart';
import 'package:localbusiness/widgets/owner_reply_card.dart';
import 'package:localbusiness/widgets/reviews_list.dart';
import 'package:localbusiness/widgets/smart_image.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

class HomeContentPage extends StatelessWidget {
  final TextEditingController searchController;
  final String businessId;
  final VoidCallback? onOpenFeed;

  const HomeContentPage({
    super.key,
    required this.searchController,
    required this.businessId,
    this.onOpenFeed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final localization = AppLocalizations.of(context)!;
    final provider = Provider.of<BusinessProvider>(context);
    final trending = provider.trendingBusinesses.take(8).toList();
    final activeOffers = provider.activeOffers;

    return RefreshIndicator(
      color: AppColors.accentOf(context),
      onRefresh: () => provider.ensureLoaded(forceRefresh: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          // Editorial Hero Banner Card with real Addis coffee photography
          FadeSlideIn(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 152,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      'assets/images/addis_coffee.png',
                      fit: BoxFit.cover,
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            const Color(0xFF141413).withValues(alpha: 0.90),
                            const Color(0xFF141413).withValues(alpha: 0.35),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          const Text(
                            'ADDIS ABABA',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.8,
                              color: Color(0xFFD4955F),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Curated places worth\nvisiting today.',
                            style: AppTypography.display(
                              context,
                              size: 24,
                              color: const Color(0xFFF4F1EC),
                              height: 1.12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          FadeSlideIn(
            delayMs: 50,
            child: Search(searchController: searchController),
          ),
          const SizedBox(height: 14),
          const FadeSlideIn(
            delayMs: 80,
            child: BusinessShortcuts(),
          ),
          const SizedBox(height: 28),

          // Glamorous Editorial Trending Section
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: _SectionHeader(
                  eyebrow: 'MOST POPULAR',
                  title: localization.trending_now,
                  subtitle: 'Top-rated & most visited across Addis',
                ),
              ),
              if (onOpenFeed != null)
                TextButton.icon(
                  onPressed: onOpenFeed,
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 17),
                  label: Text(localization.listings),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (provider.isLoadingBusinesses && trending.isEmpty)
            _buildTrendingSkeleton(context)
          else if (trending.isEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Trending venues will appear as listings gain reviews and visits.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
            )
          else
            SizedBox(
              height: 292,
              child: ScrollConfiguration(
                behavior:
                    ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: trending.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (context, idx) => _TrendingSpotlightCard(
                    rank: idx + 1,
                    business: trending[idx],
                    provider: provider,
                  ),
                ),
              ),
            ),

          if (activeOffers.isNotEmpty) ...[
            const SizedBox(height: 28),
            _SectionHeader(
              eyebrow: 'SEASONAL',
              title: localization.active_offers,
              subtitle: 'Current specials from local owners',
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 132,
              child: ScrollConfiguration(
                behavior:
                    ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: activeOffers.length.clamp(0, 10),
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, idx) {
                    final offer = activeOffers[idx];
                    final bizId = (offer['businessId'] ?? '').toString();
                    final creatorId = (offer['creatorId'] ?? '').toString();
                    final discount = (offer['discount'] ?? '').toString().trim();
                    final rawExp = offer['expiresAt'];
                    DateTime? exp;
                    if (rawExp is Timestamp) exp = rawExp.toDate();
                    if (rawExp is DateTime) exp = rawExp;

                    return SizedBox(
                      width: 248,
                      child: Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: bizId.isEmpty
                              ? null
                              : () => Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => DetailsPage(
                                        businessId: bizId,
                                        creatorId: creatorId,
                                      ),
                                    ),
                                  ),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (discount.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: scheme.primary,
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          discount.toUpperCase(),
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                            color: scheme.onPrimary,
                                          ),
                                        ),
                                      ),
                                    const Spacer(),
                                    if (exp != null)
                                      Text(
                                        'Ends ${DateFormat('MMM d').format(exp)}',
                                        style: AppTypography.numeric(
                                          context,
                                          size: 10.5,
                                          weight: FontWeight.w500,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  (offer['title'] ?? 'Special Offer')
                                      .toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.display(
                                    context,
                                    size: 17,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  (offer['businessName'] ?? 'Business')
                                      .toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelSmall?.copyWith(
                                    color: AppColors.accentOf(context),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ],

          const SizedBox(height: 28),
          _SectionHeader(
            eyebrow: 'AROUND YOU',
            title: localization.near_you,
            subtitle: 'Within 5 km of your location',
          ),
          const SizedBox(height: 12),
          NearYouSection(businessId: businessId),

          const SizedBox(height: 28),
          _SectionHeader(
            eyebrow: 'COMMUNITY',
            title: localization.user_reviews,
            subtitle: 'Verified voices from local visitors',
          ),
          const SizedBox(height: 12),
          const SizedBox(
            height: 178,
            child: ReviewsList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTrendingSkeleton(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final base = isDark ? const Color(0xFF22211E) : const Color(0xFFE4E0D8);
    final highlight =
        isDark ? const Color(0xFF2C2A26) : const Color(0xFFF1EFEA);

    return Shimmer.fromColors(
      baseColor: base,
      highlightColor: highlight,
      child: SizedBox(
        height: 292,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: 3,
          separatorBuilder: (_, __) => const SizedBox(width: 14),
          itemBuilder: (_, __) => Container(
            width: 244,
            decoration: BoxDecoration(
              color: base,
              borderRadius: BorderRadius.circular(22),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrendingSpotlightCard extends StatelessWidget {
  final int rank;
  final Map<String, dynamic> business;
  final BusinessProvider provider;

  const _TrendingSpotlightCard({
    required this.rank,
    required this.business,
    required this.provider,
  });

  @override
  Widget build(BuildContext context) {
    final id = (business['id'] ?? '').toString();
    final creatorId = (business['creatorId'] ?? '').toString();
    final name = (business['name'] ?? 'Listing').toString();
    final category = (business['category'] ?? '').toString();
    final city = (business['city'] ?? '').toString();
    final images = (business['images'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        const <String>[];
    final avg = provider.averageRatingForBusiness(id);
    final revCount = provider.reviewCountForBusiness(id);
    final hours = BusinessHours.evaluate(business);

    return SizedBox(
      width: 244,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Material(
          color: const Color(0xFF141413),
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => DetailsPage(
                  businessId: id,
                  creatorId: creatorId,
                ),
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                SmartImage(
                  url: images.isNotEmpty ? images.first : '',
                  category: category,
                  fit: BoxFit.cover,
                ),
                // Rich editorial dark gradient
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.0, 0.35, 1.0],
                      colors: [
                        Color(0x660E0E0D),
                        Color(0x140E0E0D),
                        Color(0xEE0E0E0D),
                      ],
                    ),
                  ),
                ),

                // Top Row: Serif Rank Numeral + Rating Badge
                Positioned(
                  top: 14,
                  left: 14,
                  right: 14,
                  child: Row(
                    children: [
                      Text(
                        rank.toString().padLeft(2, '0'),
                        style: AppTypography.display(
                          context,
                          size: 28,
                          color: const Color(0xFFD4955F),
                          letterSpacing: -0.6,
                        ),
                      ),
                      const Spacer(),
                      if (revCount > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                size: 13,
                                color: Color(0xFFD4955F),
                              ),
                              const SizedBox(width: 3),
                              Text(
                                avg.toStringAsFixed(1),
                                style: const TextStyle(
                                  color: Color(0xFFF4F1EC),
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                // Bottom Editorial Title & Metadata
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 16,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (category.isNotEmpty)
                            Text(
                              category.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.3,
                                color: Color(0xFFD4955F),
                              ),
                            ),
                          if (hours.isKnown && hours.isOpen) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'OPEN',
                                style: TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.7,
                                  color: Color(0xFFF4F1EC),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.display(
                                context,
                                size: 21,
                                color: const Color(0xFFF4F1EC),
                                height: 1.12,
                              ),
                            ),
                          ),
                          if (provider.isBusinessOwnerVerified(business)) ...[
                            const SizedBox(width: 5),
                            const VerifiedBadge(size: 16),
                          ],
                        ],
                      ),
                      if (city.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          city,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFD6D3D1),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String subtitle;

  const _SectionHeader({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 1.5,
            color: AppColors.accentOf(context),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          title,
          style: AppTypography.display(
            context,
            size: 22,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
