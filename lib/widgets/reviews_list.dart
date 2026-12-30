import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

class ReviewsList extends StatelessWidget {
  const ReviewsList({super.key});

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  String _formatDate(dynamic raw) {
    DateTime? dt;
    if (raw is Timestamp) dt = raw.toDate();
    if (raw is DateTime) dt = raw;
    if (dt == null) return '';
    return DateFormat('MMM d').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final provider = Provider.of<BusinessProvider>(context);
    final reviews = provider.allReviews.take(15).toList();
    final badgeBg = isDark ? AppColors.badgeDarkBg : AppColors.badgeLightBg;
    final badgeFg = isDark ? AppColors.badgeDarkFg : AppColors.badgeLightFg;

    if (provider.isLoadingReviews && reviews.isEmpty) {
      final base = isDark ? const Color(0xFF232220) : const Color(0xFFE8E4DC);
      final highlight =
          isDark ? const Color(0xFF2E2C28) : const Color(0xFFF3F0EA);
      return Shimmer.fromColors(
        baseColor: base,
        highlightColor: highlight,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: 3,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (_, __) => Container(
            width: 272,
            decoration: BoxDecoration(
              color: base,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      );
    }

    if (reviews.isEmpty) {
      return Card(
        margin: EdgeInsets.zero,
        child: Center(
          child: Text(
            'No reviews published yet.',
            style: textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: reviews.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, index) {
          final review = reviews[index];
          final reviewer = (review['name'] ?? 'Anonymous').toString();
          final businessName = (review['businessName'] ?? 'Business').toString();
          final comment = (review['comment'] ?? '').toString();
          final rating = ((review['rating'] as num?)?.toInt() ?? 0).clamp(0, 5);
          final dateLabel = _formatDate(review['created_at']);

          return SizedBox(
            width: 276,
            child: Card(
              key: ValueKey('rev-${review['id']}'),
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: badgeBg,
                            border: Border.all(
                              color: scheme.outline.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Text(
                            _initials(reviewer),
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: badgeFg,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                reviewer,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                businessName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodySmall?.copyWith(
                                  color: AppColors.accentOf(context),
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (dateLabel.isNotEmpty)
                          Text(
                            dateLabel,
                            style: AppTypography.numeric(
                              context,
                              size: 11,
                              weight: FontWeight.w500,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    Row(
                      children: List.generate(
                        5,
                        (i) => Icon(
                          i < rating
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: i < rating
                              ? AppColors.ratingStar
                              : scheme.outline,
                          size: 14.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 9),
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.only(left: 10),
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(color: scheme.outline, width: 2),
                          ),
                        ),
                        child: Text(
                          comment.isNotEmpty
                              ? comment
                              : 'Rated $rating out of 5.',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
