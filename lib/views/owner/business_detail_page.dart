import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/utils/business_hours.dart';
import 'package:localbusiness/views/owner/owner_inquiries_page.dart';
import 'package:localbusiness/views/user/details_page.dart';
import 'package:localbusiness/widgets/business_qr_sheet.dart';
import 'package:localbusiness/widgets/fade_slide_in.dart';
import 'package:localbusiness/widgets/owner_reply_card.dart';
import 'package:localbusiness/widgets/payment_method_logo.dart';
import 'package:localbusiness/widgets/smart_image.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';
import 'business_form.dart';

class BusinessDetailPage extends StatelessWidget {
  final Map<String, dynamic> business;

  const BusinessDetailPage({super.key, required this.business});

  static const _paymentLabels = <String>{
    'telebirr',
    'cbe birr',
    'pos card',
    'cash only',
    'card',
    'bank transfer',
  };

  String _formatDate(dynamic raw) {
    DateTime? dt;
    if (raw is Timestamp) dt = raw.toDate();
    if (raw is DateTime) dt = raw;
    if (dt == null) return '';
    return DateFormat('MMM d, yyyy').format(dt);
  }

  IconData _iconForAmenity(String raw) {
    final lower = raw.toLowerCase();
    if (lower.contains('telebirr') || lower.contains('cbe')) {
      return Icons.phone_android_rounded;
    }
    if (lower.contains('card') || lower.contains('pos')) {
      return Icons.credit_card_rounded;
    }
    if (lower.contains('cash')) return Icons.payments_outlined;
    if (lower.contains('wi-fi') || lower.contains('wifi')) {
      return Icons.wifi_rounded;
    }
    if (lower.contains('parking')) return Icons.local_parking_rounded;
    if (lower.contains('generator') || lower.contains('power')) {
      return Icons.bolt_rounded;
    }
    return Icons.check_rounded;
  }

  Future<void> _deleteBusiness(BuildContext context) async {
    final localization = AppLocalizations.of(context)!;
    final confirmed = await Sonner.confirm(
      context,
      title: localization.delete_business_title,
      message: localization.are_you_sure_you_want_to_delete_business,
      confirmLabel: localization.delete,
      cancelLabel: localization.cancel,
      isDestructive: true,
    );

    if (!confirmed || !context.mounted) return;
    final provider = Provider.of<BusinessProvider>(context, listen: false);
    final id = business['id'] as String;

    try {
      await FirebaseFirestore.instance
          .collection('businesses')
          .doc(id)
          .delete();
      provider.removeBusinessLocally(id);
      if (!context.mounted) return;
      Navigator.pop(context);
      Sonner.success(context, localization.business_deleted);
    } catch (e) {
      if (!context.mounted) return;
      Sonner.error(context, localization.failed_to_delete_business);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final provider = Provider.of<BusinessProvider>(context);

    final id = business['id'] as String;
    final data = provider.businessById(id) ?? business;
    final reviews = provider.reviewsForBusiness(id);
    final avgRating = provider.averageRatingForBusiness(id);
    final flags = (data['flags'] as num?)?.toInt() ?? 0;
    final viewCount = (data['viewCount'] as num?)?.toInt() ?? 0;
    final callCount = (data['callCount'] as num?)?.toInt() ?? 0;
    final directionCount = (data['directionCount'] as num?)?.toInt() ?? 0;
    final hoursStatus = BusinessHours.evaluate(data);

    final name = (data['name'] ?? 'Untitled Business').toString();
    final description =
        (data['description'] ?? 'No description provided.').toString();
    final phone = (data['phone'] ?? 'N/A').toString();
    final city = (data['city'] ?? '').toString();
    final landmark = (data['landmark'] ?? '').toString().trim();
    final category = (data['category'] ?? 'General').toString();
    final openingHours = (data['opening_hours'] ?? 'N/A').toString();
    final closingHours = (data['closing_hours'] ?? 'N/A').toString();
    final ownerName = (data['owner_name'] ?? 'N/A').toString();
    final priceRange = (data['price_range'] ?? 'N/A').toString();
    final priceTier = (data['priceTier'] ?? '').toString().trim();
    final operatingDays = (data['operating_days'] ?? 'N/A').toString();
    final imageUrls =
        (data['images'] as List<dynamic>?)?.cast<String>() ?? [];

    final allAmenities = ((data['amenities'] as List<dynamic>?) ?? const [])
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList();
    final paymentMethods = allAmenities
        .where((a) => _paymentLabels.contains(a.toLowerCase()))
        .toList();
    final practicalAmenities = allAmenities
        .where((a) => !_paymentLabels.contains(a.toLowerCase()))
        .toList();

    final catalog = ((data['catalog'] as List<dynamic>?) ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    final isVerified = provider.isBusinessOwnerVerified(data);
    final pinnedReviewId = (data['pinnedReviewId'] ?? '').toString();
    final tempClosed = data['temporarilyClosed'] == true;
    final fastingMenu = BusinessHours.hasFastingMenu(data);
    final holidayNote = BusinessHours.holidayHoursNote(data);
    final sortedReviews = [...reviews]..sort((a, b) {
        final aPinned = (a['reviewId'] ?? a['id'] ?? '').toString() == pinnedReviewId;
        final bPinned = (b['reviewId'] ?? b['id'] ?? '').toString() == pinnedReviewId;
        if (aPinned && !bPinned) return -1;
        if (!aPinned && bPinned) return 1;
        return 0;
      });

    // Plain editorial metadata line (no pill soup!)
    final metaLine = [
      category,
      if (city.isNotEmpty) city,
      if (hoursStatus.isKnown) hoursStatus.label,
      if (priceTier.isNotEmpty) priceTier,
    ].join('  ·  ');

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          // Full-bleed Editorial Parallax Hero
          SliverAppBar(
            expandedHeight: 310,
            pinned: true,
            stretch: true,
            backgroundColor: scheme.surface,
            surfaceTintColor: Colors.transparent,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: _OverlayBtn(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onTap: () => Navigator.pop(context),
              ),
            ),
            actions: [
              _OverlayBtn(
                icon: Icons.qr_code_2_rounded,
                tooltip: 'QR review poster',
                onTap: () => BusinessQrSheet.show(
                  context,
                  businessId: id,
                  businessName: name,
                  category: category,
                  city: city,
                ),
              ),
              const SizedBox(width: 8),
              _OverlayBtn(
                icon: Icons.visibility_outlined,
                tooltip: 'Preview as customer',
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DetailsPage(
                      businessId: id,
                      creatorId: (data['creatorId'] ?? '').toString(),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground],
              background: Stack(
                fit: StackFit.expand,
                children: [
                  _OwnerHeroCarousel(
                    imageUrls: imageUrls,
                    category: category,
                  ),
                  const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          stops: [0.0, 0.32, 0.65, 1.0],
                          colors: [
                            Color(0x780E0E0D),
                            Colors.transparent,
                            Color(0x450E0E0D),
                            Color(0xE80E0E0D),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 22,
                    right: 22,
                    bottom: 22,
                    child: FadeSlideIn(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            metaLine.toUpperCase(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.5,
                              color: Color(0xFFD4955F),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Flexible(
                                child: Text(
                                  name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.display(
                                    context,
                                    size: 30,
                                    color: const Color(0xFFF4F1EC),
                                    height: 1.08,
                                    letterSpacing: -0.6,
                                  ),
                                ),
                              ),
                              if (isVerified) ...[
                                const SizedBox(width: 8),
                                const VerifiedBadge(size: 20),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Open-canvas hairline-divided content (zero boxed card soup!)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              22,
              24,
              22,
              44 + MediaQuery.of(context).viewPadding.bottom,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Open Typographic KPI Row with animated counts
                FadeSlideIn(
                  delayMs: 40,
                  child: Row(
                    children: [
                      Expanded(
                        child: _OpenMetric(
                          label: 'Rating',
                          valueText: reviews.isNotEmpty
                              ? avgRating.toStringAsFixed(1)
                              : '—',
                        ),
                      ),
                      _HairlineV(color: scheme.outline),
                      Expanded(
                        child: _AnimatedCountMetric(
                          label: 'Reviews',
                          value: reviews.length,
                          animate: !reduceMotion,
                        ),
                      ),
                      _HairlineV(color: scheme.outline),
                      Expanded(
                        child: _AnimatedCountMetric(
                          label: 'Views',
                          value: viewCount,
                          animate: !reduceMotion,
                        ),
                      ),
                      _HairlineV(color: scheme.outline),
                      Expanded(
                        child: _AnimatedCountMetric(
                          label: 'Calls',
                          value: callCount,
                          animate: !reduceMotion,
                        ),
                      ),
                      _HairlineV(color: scheme.outline),
                      Expanded(
                        child: _AnimatedCountMetric(
                          label: 'Routes',
                          value: directionCount,
                          animate: !reduceMotion,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),
                Divider(height: 1, color: scheme.outline),
                const SizedBox(height: 10),

                // Minimal Open Action Row (no heavy bordered button boxes)
                Row(
                  children: [
                    _QuickAction(
                      icon: Icons.edit_outlined,
                      label: 'Edit',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BusinessForm(business: data),
                        ),
                      ),
                    ),
                    _QuickAction(
                      icon: Icons.qr_code_2_rounded,
                      label: 'QR Card',
                      onTap: () => BusinessQrSheet.show(
                        context,
                        businessId: id,
                        businessName: name,
                        category: category,
                        city: city,
                      ),
                    ),
                    _QuickAction(
                      icon: Icons.event_note_outlined,
                      label: 'Requests',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => OwnerInquiriesPage(
                            creatorId: (data['creatorId'] ?? '').toString(),
                          ),
                        ),
                      ),
                    ),
                    _QuickAction(
                      icon: Icons.visibility_outlined,
                      label: 'Preview',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DetailsPage(
                            businessId: id,
                            creatorId: (data['creatorId'] ?? '').toString(),
                          ),
                        ),
                      ),
                    ),
                    _QuickAction(
                      icon: Icons.delete_forever_outlined,
                      label: 'Delete',
                      color: scheme.error,
                      onTap: () => _deleteBusiness(context),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
                Divider(height: 1, color: scheme.outline),

                if (flags > 0) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Row(
                      children: [
                        Icon(
                          Icons.outlined_flag_rounded,
                          size: 16,
                          color: scheme.error,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '$flags active ${flags == 1 ? 'report' : 'reports'} awaiting moderation review',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.error,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                // About Section
                const _SectionLabel(title: 'About'),
                Text(
                  description,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurface.withValues(alpha: 0.86),
                    height: 1.6,
                  ),
                ),

                // Payment Methods (always clearly separated and visible)
                const _SectionDivider(),
                _SectionLabel(
                  title: 'Payment Methods',
                  trailing: paymentMethods.isEmpty
                      ? TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => BusinessForm(business: data),
                            ),
                          ),
                          child: const Text('Add'),
                        )
                      : null,
                ),
                if (paymentMethods.isEmpty)
                  Text(
                    'No payment methods added yet. Tap Add to list Telebirr, CBE Birr, POS Card, or Cash Only.',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  )
                else
                  Wrap(
                    spacing: 22,
                    runSpacing: 12,
                    children: paymentMethods
                        .map(
                          (method) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PaymentMethodLogo(
                                method: method,
                                size: 24,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                method,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        )
                        .toList(),
                  ),

                // Practical Amenities
                if (practicalAmenities.isNotEmpty) ...[
                  const _SectionDivider(),
                  const _SectionLabel(title: 'Amenities'),
                  Wrap(
                    spacing: 22,
                    runSpacing: 12,
                    children: practicalAmenities
                        .map(
                          (item) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                _iconForAmenity(item),
                                size: 18,
                                color: scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                item,
                                style: textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        )
                        .toList(),
                  ),
                ],

                // Menu / Services & Prices
                const _SectionDivider(),
                _SectionLabel(
                  title: 'Menu & Prices',
                  trailing: TextButton(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => BusinessForm(business: data),
                      ),
                    ),
                    child: Text(catalog.isEmpty ? 'Add items' : 'Manage'),
                  ),
                ),
                if (catalog.isEmpty)
                  Text(
                    'List your signature items or services with ETB prices so visitors know what to expect.',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.5,
                    ),
                  )
                else
                  Column(
                    children: List.generate(catalog.length, (i) {
                      final item = catalog[i];
                      final price = (item['price'] as num?)?.toDouble() ?? 0;
                      final grp = (item['category'] ?? '').toString().trim();
                      final itemDesc =
                          (item['description'] ?? '').toString().trim();
                      return Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 11),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (item['name'] ?? '').toString(),
                                        style: textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (grp.isNotEmpty ||
                                          itemDesc.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          [
                                            if (grp.isNotEmpty) grp,
                                            if (itemDesc.isNotEmpty) itemDesc,
                                          ].join(' · '),
                                          style: textTheme.bodySmall?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Text(
                                  '${price.toStringAsFixed(0)} ETB',
                                  style: AppTypography.numeric(
                                    context,
                                    size: 13.5,
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (i < catalog.length - 1)
                            Divider(
                              height: 1,
                              color: scheme.outline.withValues(alpha: 0.55),
                            ),
                        ],
                      );
                    }),
                  ),

                // Quick Status & Special Hours (#5)
                const _SectionDivider(),
                _SectionLabel(
                  title: 'Quick Status',
                  trailing: TextButton(
                    onPressed: () async {
                      await showModalBottomSheet<void>(
                        context: context,
                        isScrollControlled: true,
                        useSafeArea: true,
                        backgroundColor: scheme.surface,
                        builder: (_) => _QuickStatusSheet(
                          businessId: id,
                          initialTempClosed: tempClosed,
                          initialFastingMenu: fastingMenu,
                          initialHolidayNote: holidayNote,
                        ),
                      );
                    },
                    child: const Text('Update'),
                  ),
                ),
                Text(
                  [
                    tempClosed
                        ? 'Temporarily closed'
                        : (hoursStatus.isKnown
                            ? hoursStatus.label
                            : 'Standard schedule'),
                    if (fastingMenu) 'Fasting menu (Tsom) available',
                    if (holidayNote.isNotEmpty) holidayNote,
                  ].join('  ·  '),
                  style: textTheme.bodySmall?.copyWith(
                    color: tempClosed ? scheme.error : scheme.onSurfaceVariant,
                    fontWeight:
                        tempClosed || fastingMenu ? FontWeight.w600 : FontWeight.w500,
                    height: 1.5,
                  ),
                ),

                // Hours, Landmark & Contact
                const _SectionDivider(),
                const _SectionLabel(title: 'Information'),
                _PlainInfoRow(label: 'Owner', value: ownerName),
                _PlainInfoRow(label: 'Phone', value: phone),
                _PlainInfoRow(
                  label: 'Hours',
                  value: hoursStatus.isKnown
                      ? '$openingHours – $closingHours (${hoursStatus.detail})'
                      : '$openingHours – $closingHours',
                ),
                _PlainInfoRow(label: 'Operating days', value: operatingDays),
                _PlainInfoRow(
                  label: 'Price range',
                  value: priceTier.isNotEmpty
                      ? '$priceTier · $priceRange'
                      : priceRange,
                ),
                if (landmark.isNotEmpty)
                  _PlainInfoRow(label: 'Landmark', value: landmark),

                // Customer Reviews (hairline-divided open list)
                const _SectionDivider(),
                _SectionLabel(
                  title: 'Customer Reviews (${reviews.length})',
                ),
                if (sortedReviews.isEmpty)
                  Text(
                    'No customer reviews for this listing yet.',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  )
                else
                  Column(
                    children: List.generate(
                      sortedReviews.length.clamp(0, 6),
                      (i) {
                        final rev = sortedReviews[i];
                        final revId =
                            (rev['reviewId'] ?? rev['id'] ?? '').toString();
                        final isPinned =
                            revId.isNotEmpty && revId == pinnedReviewId;
                        final r = ((rev['rating'] as num?)?.toInt() ?? 0)
                            .clamp(0, 5);
                        final dateStr = _formatDate(rev['created_at']);
                        final imgs =
                            ((rev['images'] as List<dynamic>?) ?? const [])
                                .map((e) => e.toString())
                                .toList();
                        final reply =
                            (rev['ownerReply'] ?? '').toString().trim();

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          (rev['name'] ?? 'Customer')
                                              .toString(),
                                          style: textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      if (isPinned) ...[
                                        Text(
                                          'PINNED',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 1.0,
                                            color: accent,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                      ],
                                      if (dateStr.isNotEmpty)
                                        Text(
                                          dateStr,
                                          style: AppTypography.numeric(
                                            context,
                                            size: 11,
                                            weight: FontWeight.w500,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      ...List.generate(
                                        5,
                                        (s) => Icon(
                                          s < r
                                              ? Icons.star_rounded
                                              : Icons.star_outline_rounded,
                                          size: 14,
                                          color: s < r
                                              ? AppColors.ratingStar
                                              : scheme.outline,
                                        ),
                                      ),
                                      const Spacer(),
                                      if (revId.isNotEmpty)
                                        TextButton.icon(
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            minimumSize: const Size(0, 32),
                                            foregroundColor: isPinned
                                                ? accent
                                                : scheme.onSurfaceVariant,
                                          ),
                                          onPressed: () async {
                                            final ok = await provider
                                                .pinReviewForBusiness(
                                              id,
                                              isPinned ? null : revId,
                                            );
                                            if (!context.mounted) return;
                                            if (ok) {
                                              Sonner.success(
                                                context,
                                                isPinned
                                                    ? 'Review unpinned'
                                                    : 'Pinned to top of listing',
                                              );
                                            }
                                          },
                                          icon: Icon(
                                            isPinned
                                                ? Icons.push_pin_rounded
                                                : Icons.push_pin_outlined,
                                            size: 14,
                                          ),
                                          label: Text(
                                            isPinned ? 'Unpin' : 'Pin',
                                            style: const TextStyle(
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    (rev['comment'] ?? '').toString(),
                                    style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurface
                                          .withValues(alpha: 0.88),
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
                                      businessName: name,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (i < sortedReviews.length.clamp(0, 6) - 1)
                              Divider(
                                height: 1,
                                color: scheme.outline.withValues(alpha: 0.55),
                              ),
                          ],
                        );
                      },
                    ),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionDivider extends StatelessWidget {
  const _SectionDivider();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 22),
      child: Divider(
        height: 1,
        color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.8),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const _SectionLabel({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: AppTypography.display(context, size: 21),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _HairlineV extends StatelessWidget {
  final Color color;
  const _HairlineV({required this.color});

  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 28, color: color.withValues(alpha: 0.8));
}

class _OpenMetric extends StatelessWidget {
  final String label;
  final String valueText;

  const _OpenMetric({required this.label, required this.valueText});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          valueText,
          style: AppTypography.numeric(
            context,
            size: 19,
            color: scheme.onSurface,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _AnimatedCountMetric extends StatelessWidget {
  final String label;
  final int value;
  final bool animate;

  const _AnimatedCountMetric({
    required this.label,
    required this.value,
    required this.animate,
  });

  @override
  Widget build(BuildContext context) {
    if (!animate || value == 0) {
      return _OpenMetric(label: label, valueText: '$value');
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
      builder: (_, val, __) =>
          _OpenMetric(label: label, valueText: '${val.round()}'),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = color ?? scheme.onSurface;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 21, color: fg),
              const SizedBox(height: 5),
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: 11.5,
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

class _PlainInfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _PlainInfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 116,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
                fontSize: 13.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OverlayBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _OverlayBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.45),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 20, color: Colors.white),
          ),
        ),
      ),
    );
  }
}

class _OwnerHeroCarousel extends StatefulWidget {
  final List<String> imageUrls;
  final String? category;
  const _OwnerHeroCarousel({required this.imageUrls, this.category});

  @override
  State<_OwnerHeroCarousel> createState() => _OwnerHeroCarouselState();
}

class _OwnerHeroCarouselState extends State<_OwnerHeroCarousel> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.imageUrls.isEmpty) {
      return SmartImage(url: '', category: widget.category);
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: widget.imageUrls.length,
          onPageChanged: (i) => setState(() => _index = i),
          itemBuilder: (_, i) => SmartImage(
            url: widget.imageUrls[i],
            category: widget.category,
          ),
        ),
        if (widget.imageUrls.length > 1)
          Positioned(
            bottom: 14,
            right: 22,
            child: Row(
              children: List.generate(
                widget.imageUrls.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.only(left: 4),
                  width: _index == i ? 16 : 5,
                  height: 4,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    color: _index == i
                        ? const Color(0xFFF4F1EC)
                        : Colors.white.withValues(alpha: 0.45),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _QuickStatusSheet extends StatefulWidget {
  final String businessId;
  final bool initialTempClosed;
  final bool initialFastingMenu;
  final String initialHolidayNote;

  const _QuickStatusSheet({
    required this.businessId,
    required this.initialTempClosed,
    required this.initialFastingMenu,
    required this.initialHolidayNote,
  });

  @override
  State<_QuickStatusSheet> createState() => _QuickStatusSheetState();
}

class _QuickStatusSheetState extends State<_QuickStatusSheet> {
  late bool _tempClosed;
  late bool _fastingMenu;
  late final TextEditingController _holidayCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _tempClosed = widget.initialTempClosed;
    _fastingMenu = widget.initialFastingMenu;
    _holidayCtrl = TextEditingController(text: widget.initialHolidayNote);
  }

  @override
  void dispose() {
    _holidayCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final ok = await Provider.of<BusinessProvider>(context, listen: false)
        .updateQuickStatus(
      businessId: widget.businessId,
      temporarilyClosed: _tempClosed,
      fastingMenu: _fastingMenu,
      holidayHoursNote: _holidayCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      Navigator.pop(context);
      Sonner.success(context, 'Quick status updated');
    } else {
      Sonner.error(context, 'Unable to update status');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final sysBottom = MediaQuery.of(context).viewPadding.bottom;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        22,
        14,
        22,
        22 + (bottomInset > sysBottom ? bottomInset : sysBottom),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 36,
              height: 3.5,
              decoration: BoxDecoration(
                color: scheme.outline,
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Quick Status',
            style: AppTypography.display(context, size: 22),
          ),
          const SizedBox(height: 12),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _tempClosed,
            onChanged: (v) => setState(() => _tempClosed = v),
            title: const Text(
              'Temporarily Closed',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Shows a closed notice without removing your listing.',
            ),
          ),
          Divider(height: 1, color: scheme.outline),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            value: _fastingMenu,
            onChanged: (v) => setState(() => _fastingMenu = v),
            title: const Text(
              'Fasting Menu (Tsom)',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: const Text(
              'Highlights fasting options for Addis visitors.',
            ),
          ),
          Divider(height: 1, color: scheme.outline),
          const SizedBox(height: 14),
          TextField(
            controller: _holidayCtrl,
            decoration: const InputDecoration(
              labelText: 'Special / Holiday Hours Note',
              hintText: 'e.g. Open late for Meskel, Closed Sunday',
            ),
          ),
          const SizedBox(height: 22),
          SizedBox(
            height: 50,
            child: ElevatedButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving...' : 'Save Status'),
            ),
          ),
        ],
      ),
    );
  }
}
