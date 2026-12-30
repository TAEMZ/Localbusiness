import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/services/moderation_service.dart';
import 'package:localbusiness/services/notification_service.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/fade_slide_in.dart';
import 'package:localbusiness/widgets/owner_reply_card.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';

class OwnerReviewsPage extends StatefulWidget {
  final String creatorId;

  const OwnerReviewsPage({super.key, required this.creatorId});

  @override
  State<OwnerReviewsPage> createState() => _OwnerReviewsPageState();
}

class _OwnerReviewsPageState extends State<OwnerReviewsPage> {
  String _filter = 'all';
  String? _selectedBusinessId;
  String? _selectedCategory;
  final Set<String> _reportedLocally = {};
  final Map<String, String> _localReplies = {};

  Future<void> _openReplySheet(Map<String, dynamic> review) async {
    final reviewId = review['reviewId']?.toString();
    final userId = review['userId']?.toString();
    if (reviewId == null || userId == null || userId.isEmpty) return;

    final existing = (_localReplies.containsKey(reviewId)
            ? _localReplies[reviewId]
            : review['ownerReply']?.toString()) ??
        '';
    final scheme = Theme.of(context).colorScheme;
    final provider = Provider.of<BusinessProvider>(context, listen: false);
    final reviewer = (review['name'] ?? 'customer').toString();

    final result = await showModalBottomSheet<({String action, String text})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: scheme.surface,
      builder: (_) => _OwnerReplySheet(
        reviewer: reviewer,
        initialText: existing.trim(),
      ),
    );

    if (result == null || !mounted) return;
    final action = result.action;
    final replyText = result.text.trim();

    final ref = FirebaseFirestore.instance
        .collection('users')
        .doc(userId)
        .collection('reviews')
        .doc(reviewId);

    try {
      if (action == 'delete') {
        await ref.update({
          'ownerReply': FieldValue.delete(),
          'ownerReplyAt': FieldValue.delete(),
          'ownerReplyBy': FieldValue.delete(),
        });
        if (mounted) setState(() => _localReplies[reviewId] = '');
        provider.invalidateReviews();
        if (!mounted) return;
        Sonner.info(context, 'Reply removed');
      } else if (action == 'save' && replyText.isNotEmpty) {
        await ref.update({
          'ownerReply': replyText,
          'ownerReplyAt': FieldValue.serverTimestamp(),
          'ownerReplyBy': widget.creatorId,
        });
        if (mounted) setState(() => _localReplies[reviewId] = replyText);
        provider.invalidateReviews();
        if (existing.trim().isEmpty) {
          await NotificationService.notifyCustomerOwnerReply(
            customerUid: userId,
            businessId: (review['business_id'] ?? '').toString(),
            businessName: (review['businessName'] ?? 'Business').toString(),
          );
        }
        if (!mounted) return;
        Sonner.success(
          context,
          existing.trim().isNotEmpty ? 'Reply updated' : 'Reply published',
          description: 'Customers can now see your response.',
        );
      }
    } catch (e) {
      if (!mounted) return;
      Sonner.error(context, 'Unable to save reply', description: '$e');
    }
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

  Future<void> _flagReview(Map<String, dynamic> review) async {
    final reviewId = review['reviewId']?.toString();
    final userId = review['userId']?.toString();
    if (reviewId == null || userId == null || userId.isEmpty) return;

    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    if (currentUid == null) {
      Sonner.info(context, 'Sign in required to report a review.');
      return;
    }

    final existingReporters = (review['flaggedBy'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toSet() ??
        <String>{};
    if (_reportedLocally.contains(reviewId) ||
        existingReporters.contains(currentUid)) {
      Sonner.info(
        context,
        'Already reported',
        description: 'This review is already queued for moderation.',
      );
      return;
    }

    final confirmed = await Sonner.confirm(
      context,
      title: 'Report Review',
      message:
          'This review will be escalated to administrators for moderation review.',
      confirmLabel: 'Report',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    final provider = Provider.of<BusinessProvider>(context, listen: false);

    try {
      final autoSuspended = await ModerationService.reportReview(
        reviewId: reviewId,
        reviewerUid: userId,
        reviewerName: (review['name'] ?? 'Customer').toString(),
        businessId: (review['business_id'] ?? '').toString(),
        businessName: (review['businessName'] ?? 'Listing').toString(),
      );
      if (mounted) setState(() => _reportedLocally.add(reviewId));
      provider.invalidateReviews();
      if (!mounted) return;
      Sonner.success(
        context,
        'Review reported',
        description: autoSuspended
            ? 'Account reached threshold and was suspended pending review.'
            : 'Administrators have been notified.',
      );
    } catch (e) {
      if (!mounted) return;
      Sonner.error(context, 'Unable to report review', description: '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = AppColors.accentOf(context);
    final localization = AppLocalizations.of(context)!;
    final provider = Provider.of<BusinessProvider>(context);
    final currentUid = FirebaseAuth.instance.currentUser?.uid;

    final ownedBusinesses = provider.businessesForOwner(widget.creatorId);
    final ownedBusinessIds =
        ownedBusinesses.map((b) => b['id'].toString()).toSet();

    // Reset selection if the previously chosen listing no longer exists.
    final activeBusinessId =
        _selectedBusinessId != null && ownedBusinessIds.contains(_selectedBusinessId)
            ? _selectedBusinessId
            : null;

    final allOwnedReviews = provider.allReviews.where((r) {
      return r['reviewedId'] == widget.creatorId ||
          ownedBusinessIds.contains(r['business_id']);
    }).toList();

    final countByBusiness = <String, int>{};
    for (final r in allOwnedReviews) {
      final bid = r['business_id']?.toString();
      if (bid != null && bid.isNotEmpty) {
        countByBusiness[bid] = (countByBusiness[bid] ?? 0) + 1;
      }
    }

    // Scope rating summary + filter counts to the active listing selection.
    final scopedReviews = activeBusinessId == null
        ? allOwnedReviews
        : allOwnedReviews
            .where((r) => r['business_id']?.toString() == activeBusinessId)
            .toList();

    var sum = 0.0;
    final dist = <int, int>{1: 0, 2: 0, 3: 0, 4: 0, 5: 0};
    for (final r in scopedReviews) {
      final v = (r['rating'] as num?)?.toDouble() ?? 0.0;
      sum += v;
      final b = v.round().clamp(1, 5);
      dist[b] = (dist[b] ?? 0) + 1;
    }
    final avg = scopedReviews.isNotEmpty ? sum / scopedReviews.length : 0.0;

    final activeBusinessName = activeBusinessId == null
        ? 'All Listings'
        : (ownedBusinesses.firstWhere(
              (b) => b['id'].toString() == activeBusinessId,
              orElse: () => {'name': 'Listing'},
            )['name'] ??
                'Listing')
            .toString();

    final reviews = scopedReviews.where((r) {
      final rating = (r['rating'] as num?)?.toDouble() ?? 0.0;
      final flags = (r['flags'] as num?)?.toInt() ?? 0;
      if (_filter == '5_star' && rating < 5) return false;
      if (_filter == 'critical' && rating > 3) return false;
      if (_filter == 'flagged' && flags <= 0) return false;
      if (_selectedCategory != null) {
        final bCat = (r['businessCategory'] ?? '').toString().toLowerCase();
        if (_selectedCategory == 'Other') {
          if (BusinessProvider.predefinedCategories
              .any((c) => c.toLowerCase() == bCat)) {
            return false;
          }
        } else if (bCat != _selectedCategory!.toLowerCase()) {
          return false;
        }
      }
      return true;
    }).toList();

    final filters = [
      ('all', 'All (${scopedReviews.length})'),
      ('5_star', localization.five_star),
      ('critical', 'Critical'),
      ('flagged', localization.flagged),
    ];

    final badgeBg = isDark ? AppColors.badgeDarkBg : AppColors.badgeLightBg;
    final badgeFg = isDark ? AppColors.badgeDarkFg : AppColors.badgeLightFg;

    return RefreshIndicator(
      color: accent,
      onRefresh: () => provider.fetchReviews(forceRefresh: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          // Editorial Rating Summary Header (updates dynamically per listing)
          FadeSlideIn(
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.storefront_outlined,
                          size: 15,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            activeBusinessName.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.7,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              scopedReviews.isNotEmpty
                                  ? avg.toStringAsFixed(1)
                                  : '—',
                              style: AppTypography.display(
                                context,
                                size: 42,
                                letterSpacing: -1.2,
                              ),
                            ),
                            Row(
                              children: List.generate(
                                5,
                                (i) => Icon(
                                  i < avg.round()
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: 14,
                                  color: i < avg.round()
                                      ? AppColors.ratingStar
                                      : scheme.outline,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${scopedReviews.length} ${scopedReviews.length == 1 ? 'review' : 'reviews'}',
                              style: AppTypography.numeric(
                                context,
                                size: 11.5,
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 24),
                        Expanded(
                          child: Column(
                            children: List.generate(5, (idx) {
                              final star = 5 - idx;
                              final cnt = dist[star] ?? 0;
                              final ratio = scopedReviews.isNotEmpty
                                  ? cnt / scopedReviews.length
                                  : 0.0;
                              return Padding(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 3),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: 12,
                                      child: Text(
                                        '$star',
                                        style: AppTypography.numeric(
                                          context,
                                          size: 11,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(99),
                                        child: LinearProgressIndicator(
                                          value: ratio,
                                          minHeight: 5,
                                          backgroundColor:
                                              scheme.surfaceContainerHighest,
                                          color: accent,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    SizedBox(
                                      width: 18,
                                      child: Text(
                                        '$cnt',
                                        textAlign: TextAlign.end,
                                        style: AppTypography.numeric(
                                          context,
                                          size: 11,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Filter by Business Listing (for owners managing multiple venues)
          if (ownedBusinesses.isNotEmpty) ...[
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.only(left: 2, bottom: 8),
              child: Text(
                'FILTER BY LISTING',
                style: textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  fontSize: 10.5,
                ),
              ),
            ),
            ScrollConfiguration(
              behavior:
                  ScrollConfiguration.of(context).copyWith(scrollbars: false),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _ListingChip(
                      label: 'All Listings',
                      count: allOwnedReviews.length,
                      selected: activeBusinessId == null,
                      onTap: () => setState(() => _selectedBusinessId = null),
                    ),
                    ...ownedBusinesses.map((b) {
                      final bid = b['id'].toString();
                      final bName = (b['name'] ?? 'Listing').toString();
                      return _ListingChip(
                        label: bName,
                        count: countByBusiness[bid] ?? 0,
                        selected: activeBusinessId == bid,
                        onTap: () => setState(() {
                          _selectedBusinessId =
                              activeBusinessId == bid ? null : bid;
                          if (_selectedBusinessId != null) {
                            _selectedCategory = null;
                          }
                        }),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),

          // Sentiment Filter Chips + Category Menu
          Row(
            children: [
              Expanded(
                child: ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(scrollbars: false),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: filters.map((entry) {
                        final (key, label) = entry;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(label),
                            selected: _filter == key,
                            onSelected: (_) => setState(() => _filter = key),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
              if (activeBusinessId == null)
                PopupMenuButton<String?>(
                  tooltip: 'Filter by category',
                  initialValue: _selectedCategory,
                  onSelected: (v) => setState(() => _selectedCategory = v),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: null,
                      child: Text('All Categories'),
                    ),
                    ...BusinessProvider.predefinedCategories.map(
                      (c) => PopupMenuItem(value: c, child: Text(c)),
                    ),
                    const PopupMenuItem(value: 'Other', child: Text('Other')),
                  ],
                  child: Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: _selectedCategory != null
                          ? scheme.primaryContainer
                          : scheme.surface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: scheme.outline),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.tune_rounded,
                          size: 16,
                          color: _selectedCategory != null
                              ? accent
                              : scheme.onSurfaceVariant,
                        ),
                        if (_selectedCategory != null) ...[
                          const SizedBox(width: 4),
                          Text(
                            _selectedCategory!,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          if (provider.isLoadingReviews && allOwnedReviews.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (reviews.isEmpty)
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 36,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 36,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      activeBusinessId != null
                          ? 'No matching reviews for $activeBusinessName'
                          : localization.no_reviews,
                      textAlign: TextAlign.center,
                      style: AppTypography.display(context, size: 19),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Try switching the listing or filter criteria above.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...reviews.asMap().entries.map((entry) {
              final review = entry.value;
              final reviewId = (review['reviewId'] ?? '').toString();
              final reviewer =
                  (review['name'] ?? localization.unknown).toString();
              final rating =
                  ((review['rating'] as num?)?.toInt() ?? 0).clamp(0, 5);
              final flags = (review['flags'] as num?)?.toInt() ?? 0;
              final userId = review['userId']?.toString();
              final dateLabel = _formatDate(review['created_at']);
              final flaggedBy = (review['flaggedBy'] as List<dynamic>?)
                      ?.map((e) => e.toString())
                      .toSet() ??
                  <String>{};
              final alreadyReported = _reportedLocally.contains(reviewId) ||
                  (currentUid != null && flaggedBy.contains(currentUid));

              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FadeSlideIn(
                  delayMs: (entry.key * 40).clamp(0, 180),
                  child: Card(
                    key: ValueKey('orev-$reviewId'),
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Header: Avatar, Name, Date, Numeric Score Pill
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 40,
                                height: 40,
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
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: badgeFg,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      reviewer,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Row(
                                      children: [
                                        ...List.generate(
                                          5,
                                          (i) => Icon(
                                            i < rating
                                                ? Icons.star_rounded
                                                : Icons.star_outline_rounded,
                                            size: 13.5,
                                            color: i < rating
                                                ? AppColors.ratingStar
                                                : scheme.outline,
                                          ),
                                        ),
                                        if (dateLabel.isNotEmpty) ...[
                                          const SizedBox(width: 8),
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
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              if (flags > 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.errorContainer
                                        .withValues(alpha: 0.75),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '$flags ${flags == 1 ? 'flag' : 'flags'}',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: scheme.error,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // Editorial quote comment block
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
                              style: textTheme.bodyMedium?.copyWith(
                                height: 1.55,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                          if (((review['images'] as List<dynamic>?) ?? const [])
                              .isNotEmpty) ...[
                            const SizedBox(height: 12),
                            ReviewPhotoStrip(
                              imageUrls: (review['images'] as List<dynamic>)
                                  .map((e) => e.toString())
                                  .toList(),
                              category: review['businessCategory']?.toString(),
                            ),
                          ],
                          if (((_localReplies.containsKey(reviewId)
                                      ? _localReplies[reviewId]
                                      : review['ownerReply']?.toString()) ??
                                  '')
                              .trim()
                              .isNotEmpty) ...[
                            const SizedBox(height: 12),
                            OwnerReplyCard(
                              reply: ((_localReplies.containsKey(reviewId)
                                          ? _localReplies[reviewId]
                                          : review['ownerReply']?.toString()) ??
                                      '')
                                  .trim(),
                              repliedAt: review['ownerReplyAt'],
                              businessName: review['businessName']?.toString(),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Divider(height: 1, color: scheme.outline.withValues(alpha: 0.6)),
                          const SizedBox(height: 8),

                          // Footer: Listing Pill + Reply + Refined Muted Report Control
                          Row(
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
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
                                          Icons.storefront_outlined,
                                          size: 12,
                                          color: badgeFg,
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            (review['businessName'] ??
                                                    localization.no_business)
                                                .toString(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              color: badgeFg,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (userId != null)
                                InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => _openReplySheet(review),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 7,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.reply_rounded,
                                          size: 15,
                                          color: accent,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          (((_localReplies.containsKey(reviewId)
                                                          ? _localReplies[
                                                              reviewId]
                                                          : review['ownerReply']
                                                              ?.toString()) ??
                                                      '')
                                                  .trim()
                                                  .isNotEmpty)
                                              ? 'Edit'
                                              : 'Reply',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: accent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              if (userId != null)
                                _ReportButton(
                                  reported: alreadyReported,
                                  onPressed: alreadyReported
                                      ? null
                                      : () => _flagReview(review),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _ListingChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _ListingChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = selected ? scheme.primary : scheme.surface;
    final fg = selected ? scheme.onPrimary : scheme.onSurface;
    final subFg = selected
        ? scheme.onPrimary.withValues(alpha: 0.78)
        : scheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 40, maxWidth: 210),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? scheme.primary : scheme.outline,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: AppTypography.numeric(
                    context,
                    size: 11.5,
                    color: subFg,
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

class _ReportButton extends StatelessWidget {
  final bool reported;
  final VoidCallback? onPressed;

  const _ReportButton({
    required this.reported,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = reported
        ? scheme.onSurfaceVariant.withValues(alpha: 0.75)
        : scheme.onSurfaceVariant;

    return Semantics(
      button: true,
      enabled: !reported,
      label: reported ? 'Review already reported' : 'Report review',
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                reported ? Icons.flag_rounded : Icons.outlined_flag_rounded,
                size: 14.5,
                color: fg,
              ),
              const SizedBox(width: 5),
              Text(
                reported ? 'Reported' : 'Report',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OwnerReplySheet extends StatefulWidget {
  final String reviewer;
  final String initialText;

  const _OwnerReplySheet({
    required this.reviewer,
    required this.initialText,
  });

  @override
  State<_OwnerReplySheet> createState() => _OwnerReplySheetState();
}

class _OwnerReplySheetState extends State<_OwnerReplySheet> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialText);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sysBottom = MediaQuery.of(context).viewPadding.bottom;
    final hasExisting = widget.initialText.isNotEmpty;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20 + (bottomInset > sysBottom ? bottomInset : sysBottom),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outline,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'OFFICIAL RESPONSE',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: AppColors.accentOf(context),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            hasExisting
                ? 'Edit reply to ${widget.reviewer}'
                : 'Reply to ${widget.reviewer}',
            style: AppTypography.display(context, size: 21),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            maxLines: 4,
            minLines: 3,
            maxLength: 500,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText:
                  'Thank the customer or address their feedback professionally...',
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              if (hasExisting) ...[
                SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: scheme.error,
                      side: BorderSide(
                        color: scheme.error.withValues(alpha: 0.35),
                      ),
                    ),
                    onPressed: () =>
                        Navigator.pop(context, (action: 'delete', text: '')),
                    child: const Text('Remove'),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () {
                      final value = _controller.text.trim();
                      if (value.isEmpty) return;
                      Navigator.pop(context, (action: 'save', text: value));
                    },
                    child: Text(hasExisting ? 'Update Reply' : 'Post Reply'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
