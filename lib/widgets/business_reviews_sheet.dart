import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/views/auth/auth_modal.dart';
import 'package:localbusiness/widgets/owner_reply_card.dart';
import 'package:localbusiness/widgets/reviews_dialog.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';

/// Sleek editorial bottom sheet displaying all written reviews for a business,
/// with a sticky bottom action that switches between "Write a Review" and
/// "Edit / Remove" once the signed-in user has already reviewed the venue.
class BusinessReviewsSheet extends StatelessWidget {
  final String businessId;
  final String businessName;
  final String category;
  final bool isGuest;

  const BusinessReviewsSheet({
    super.key,
    required this.businessId,
    required this.businessName,
    required this.category,
    this.isGuest = false,
  });

  static void show(
    BuildContext context, {
    required String businessId,
    required String businessName,
    required String category,
    bool isGuest = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: scheme.surface,
      builder: (_) => BusinessReviewsSheet(
        businessId: businessId,
        businessName: businessName,
        category: category,
        isGuest: isGuest,
      ),
    );
  }

  String _formatDate(dynamic raw) {
    DateTime? dt;
    if (raw is Timestamp) dt = raw.toDate();
    if (raw is DateTime) dt = raw;
    if (dt == null) return '';
    return DateFormat('MMM d, yyyy').format(dt);
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'C';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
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

  Future<void> _deleteReview(
    BuildContext context,
    Map<String, dynamic> review,
  ) async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final reviewId = (review['id'] ?? review['reviewId'] ?? '').toString();
    if (uid == null || reviewId.isEmpty) return;

    final confirmed = await Sonner.confirm(
      context,
      title: 'Remove Review',
      message: 'Remove your review for $businessName permanently?',
      confirmLabel: 'Remove',
      isDestructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final provider = Provider.of<BusinessProvider>(context, listen: false);
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('reviews')
          .doc(reviewId)
          .delete();
      provider.invalidateReviews();
      if (!context.mounted) return;
      Sonner.success(context, 'Review removed');
    } catch (e) {
      if (!context.mounted) return;
      Sonner.error(context, 'Unable to remove review', description: '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final badgeBg = isDark ? AppColors.badgeDarkBg : AppColors.badgeLightBg;
    final badgeFg = isDark ? AppColors.badgeDarkFg : AppColors.badgeLightFg;

    final provider = Provider.of<BusinessProvider>(context);
    final reviews = provider.reviewsForBusiness(businessId);
    final avg = provider.averageRatingForBusiness(businessId);
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final myReview = provider.userReviewForBusiness(businessId, currentUid);

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (ctx, scrollController) => Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 36,
            height: 4,
            decoration: BoxDecoration(
              color: scheme.outline,
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 16, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Reviews',
                        style: AppTypography.display(ctx, size: 22),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        reviews.isNotEmpty
                            ? '$businessName · ${avg.toStringAsFixed(1)} (${reviews.length})'
                            : businessName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.pop(ctx),
                  icon: Icon(Icons.close_rounded, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outline),

          // Reviews List
          Expanded(
            child: reviews.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 40,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'No reviews yet',
                            style: AppTypography.display(ctx, size: 20),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Be the first to share your experience at $businessName.',
                            textAlign: TextAlign.center,
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                    itemCount: reviews.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, index) {
                      final rev = reviews[index];
                      final reviewer = (rev['name'] ?? 'Customer').toString();
                      final r =
                          ((rev['rating'] as num?)?.toInt() ?? 0).clamp(0, 5);
                      final dateStr = _formatDate(rev['created_at']);
                      final isMine =
                          currentUid != null && rev['userId'] == currentUid;
                      final imgs = ((rev['images'] as List<dynamic>?) ?? const [])
                          .map((e) => e.toString())
                          .toList();
                      final reply = (rev['ownerReply'] ?? '').toString().trim();

                      return Card(
                        margin: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                          side: BorderSide(color: scheme.outline),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(15),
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
                                        color: scheme.outline
                                            .withValues(alpha: 0.7),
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
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Text(
                                                reviewer,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: textTheme.labelLarge
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            if (isMine) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 6,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: badgeBg,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  'YOU',
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.5,
                                                    color: badgeFg,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Row(
                                          children: List.generate(
                                            5,
                                            (i) => Icon(
                                              i < r
                                                  ? Icons.star_rounded
                                                  : Icons.star_outline_rounded,
                                              size: 13.5,
                                              color: i < r
                                                  ? AppColors.ratingStar
                                                  : scheme.outline,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (dateStr.isNotEmpty)
                                    Text(
                                      dateStr,
                                      style: AppTypography.numeric(
                                        ctx,
                                        size: 11,
                                        weight: FontWeight.w500,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                (rev['comment'] ?? '').toString(),
                                style: textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurface,
                                  height: 1.5,
                                ),
                              ),
                              if (imgs.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                ReviewPhotoStrip(
                                  imageUrls: imgs,
                                  category: category,
                                ),
                              ],
                              if (reply.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                OwnerReplyCard(
                                  reply: reply,
                                  repliedAt: rev['ownerReplyAt'],
                                  businessName: businessName,
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Sticky Bottom Action: Write OR Edit / Remove
          Container(
            padding: EdgeInsets.fromLTRB(
              16,
              12,
              16,
              14 + MediaQuery.of(ctx).viewPadding.bottom,
            ),
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border(top: BorderSide(color: scheme.outline)),
            ),
            child: myReview == null
                ? SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton.icon(
                      icon: const Icon(Icons.rate_review_outlined, size: 19),
                      label: const Text('Write a Review'),
                      onPressed: () {
                        if (isGuest ||
                            FirebaseAuth.instance.currentUser == null) {
                          _requireAuth(ctx);
                          return;
                        }
                        Navigator.push(
                          ctx,
                          MaterialPageRoute(
                            builder: (_) =>
                                ReviewPage(businessId: businessId),
                          ),
                        );
                      },
                    ),
                  )
                : Row(
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: scheme.error,
                              side: BorderSide(
                                color: scheme.error.withValues(alpha: 0.3),
                              ),
                            ),
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                            ),
                            label: const Text('Remove'),
                            onPressed: () => _deleteReview(ctx, myReview),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 48,
                          child: ElevatedButton.icon(
                            icon: const Icon(Icons.edit_outlined, size: 18),
                            label: const Text('Edit Your Review'),
                            onPressed: () {
                              Navigator.push(
                                ctx,
                                MaterialPageRoute(
                                  builder: (_) => ReviewPage(
                                    businessId: businessId,
                                    reviewData: myReview,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
