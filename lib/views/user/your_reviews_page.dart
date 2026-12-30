import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/fade_slide_in.dart';
import 'package:localbusiness/widgets/owner_reply_card.dart';
import 'package:localbusiness/widgets/reviews_dialog.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';

class MyReviews extends StatefulWidget {
  const MyReviews({super.key});

  @override
  State<MyReviews> createState() => _MyReviewsState();
}

class _MyReviewsState extends State<MyReviews> {
  String _formatDate(dynamic raw) {
    DateTime? dt;
    if (raw is Timestamp) dt = raw.toDate();
    if (raw is DateTime) dt = raw;
    if (dt == null) return '';
    return DateFormat('MMM d, yyyy').format(dt);
  }

  Future<void> _deleteReview(String reviewId) async {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    final confirmed = await Sonner.confirm(
      context,
      title: 'Delete Review',
      message: 'This review will be permanently removed from your account.',
      confirmLabel: 'Delete',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    final provider = Provider.of<BusinessProvider>(context, listen: false);

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('reviews')
          .doc(reviewId)
          .delete();
      provider.invalidateReviews();
      if (!mounted) return;
      Sonner.success(context, 'Review deleted');
    } catch (e) {
      if (!mounted) return;
      Sonner.error(context, 'Failed to delete review', description: '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final localization = AppLocalizations.of(context)!;
    final accent = AppColors.accentOf(context);
    final userId = FirebaseAuth.instance.currentUser?.uid;
    final provider = Provider.of<BusinessProvider>(context);

    final myReviews =
        provider.allReviews.where((r) => r['userId'] == userId).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(localization.my_reviews),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: scheme.outline),
        ),
      ),
      body: RefreshIndicator(
        color: accent,
        onRefresh: () => provider.fetchReviews(forceRefresh: true),
        child: myReviews.isEmpty
            ? ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 80),
                  Center(
                    child: Icon(
                      Icons.rate_review_outlined,
                      size: 48,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    localization.no_reviews,
                    textAlign: TextAlign.center,
                    style: AppTypography.display(context, size: 22),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Reviews you publish will appear here for easy editing.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                itemCount: myReviews.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (_, index) {
                  final review = myReviews[index];
                  final rating =
                      ((review['rating'] as num?)?.toInt() ?? 0).clamp(0, 5);
                  final dateLabel = _formatDate(review['created_at']);

                  return FadeSlideIn(
                    delayMs: (index * 40).clamp(0, 180),
                    child: Card(
                      key: ValueKey('myrev-${review['id']}'),
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    (review['businessName'] ??
                                            localization.no_business)
                                        .toString(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.display(
                                      context,
                                      size: 18,
                                    ),
                                  ),
                                ),
                                if (dateLabel.isNotEmpty)
                                  Text(
                                    dateLabel,
                                    style: AppTypography.numeric(
                                      context,
                                      size: 11.5,
                                      weight: FontWeight.w500,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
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
                                  size: 15.5,
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.only(left: 12),
                              decoration: BoxDecoration(
                                border: Border(
                                  left: BorderSide(
                                    color: scheme.outline,
                                    width: 2,
                                  ),
                                ),
                              ),
                              child: Text(
                                (review['comment'] ?? localization.no_comment)
                                    .toString(),
                                style:
                                    textTheme.bodyMedium?.copyWith(height: 1.55),
                              ),
                            ),
                            if (((review['images'] as List<dynamic>?) ??
                                    const [])
                                .isNotEmpty) ...[
                              const SizedBox(height: 12),
                              ReviewPhotoStrip(
                                imageUrls: (review['images'] as List<dynamic>)
                                    .map((e) => e.toString())
                                    .toList(),
                                category:
                                    review['businessCategory']?.toString(),
                              ),
                            ],
                            if ((review['ownerReply'] ?? '')
                                .toString()
                                .trim()
                                .isNotEmpty) ...[
                              const SizedBox(height: 12),
                              OwnerReplyCard(
                                reply: review['ownerReply'].toString().trim(),
                                repliedAt: review['ownerReplyAt'],
                                businessName: review['businessName']?.toString(),
                              ),
                            ],
                            const SizedBox(height: 14),
                            Divider(
                              height: 1,
                              color: scheme.outline.withValues(alpha: 0.6),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: SizedBox(
                                    height: 40,
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(0, 40),
                                      ),
                                      icon: const Icon(
                                        Icons.edit_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Edit'),
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => ReviewPage(
                                              businessId: review['business_id']
                                                  as String,
                                              reviewData: review,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: SizedBox(
                                    height: 40,
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(0, 40),
                                        foregroundColor: scheme.error,
                                        backgroundColor: scheme.errorContainer
                                            .withValues(alpha: 0.55),
                                        side: BorderSide(
                                          color: scheme.error
                                              .withValues(alpha: 0.25),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        size: 16,
                                      ),
                                      label: const Text('Delete'),
                                      onPressed: () => _deleteReview(
                                        review['id'] as String,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
