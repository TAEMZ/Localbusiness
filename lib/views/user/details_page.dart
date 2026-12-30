import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:intl/intl.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/services/analytics_tracker.dart';
import 'package:localbusiness/services/moderation_service.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/utils/business_hours.dart';
import 'package:localbusiness/utils/distance_utils.dart';
import 'package:localbusiness/utils/map_pin_builder.dart';
import 'package:localbusiness/views/auth/auth_modal.dart';
import 'package:localbusiness/views/user/call_action.dart';
import 'package:localbusiness/views/user/directions_map_page.dart';
import 'package:localbusiness/views/user/email_action.dart';
import 'package:localbusiness/views/user/sharing_service.dart';
import 'package:localbusiness/widgets/booking_request_sheet.dart';
import 'package:localbusiness/widgets/business_reviews_sheet.dart';
import 'package:localbusiness/widgets/location_provider.dart';
import 'package:localbusiness/widgets/offer_claim_sheet.dart';
import 'package:localbusiness/widgets/owner_reply_card.dart';
import 'package:localbusiness/widgets/payment_method_logo.dart';
import 'package:localbusiness/widgets/reviews_dialog.dart';
import 'package:localbusiness/widgets/saved_lists_sheet.dart';
import 'package:localbusiness/widgets/smart_image.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class DetailsPage extends StatelessWidget {
  final String businessId;
  final String creatorId;

  const DetailsPage({
    super.key,
    required this.businessId,
    required this.creatorId,
  });

  void _showAuthModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AuthModal(role: 'user', isBottomSheet: true),
    );
  }

  Future<void> _flagBusiness(
    BuildContext context,
    Map<String, dynamic> businessData,
  ) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showAuthModal(context);
      return;
    }

    final existingReporters = (businessData['flaggedBy'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toSet() ??
        <String>{};
    if (existingReporters.contains(user.uid)) {
      Sonner.info(
        context,
        'Already reported',
        description: 'This listing is already queued for moderation review.',
      );
      return;
    }

    final localization = AppLocalizations.of(context)!;
    final confirmed = await Sonner.confirm(
      context,
      title: localization.flag_business,
      message: localization.flag_business_confirmation,
      confirmLabel: localization.flag,
      cancelLabel: localization.cancel,
      isDestructive: true,
    );

    if (!confirmed || !context.mounted) return;
    final provider = Provider.of<BusinessProvider>(context, listen: false);
    final bizName = (businessData['name'] ?? 'Listing').toString();
    try {
      final autoSuspended = await ModerationService.reportBusiness(
        businessId: businessId,
        businessName: bizName,
        creatorId: creatorId,
      );

      provider.invalidateBusinesses();
      if (!context.mounted) return;
      Sonner.success(
        context,
        'Listing reported',
        description: autoSuspended
            ? 'Account reached threshold and was suspended pending review.'
            : 'Administrators have been notified.',
      );
    } catch (e) {
      if (!context.mounted) return;
      Sonner.error(context, 'Unable to report listing', description: '$e');
    }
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

  String _formatDate(dynamic raw) {
    DateTime? dt;
    if (raw is Timestamp) dt = raw.toDate();
    if (raw is DateTime) dt = raw;
    if (dt == null) return '';
    return DateFormat('MMM d, yyyy').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final localization = AppLocalizations.of(context)!;
    final isGuest = FirebaseAuth.instance.currentUser == null;
    final provider = Provider.of<BusinessProvider>(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      AnalyticsTracker.trackView(businessId);
    });

    final cached = provider.businessById(businessId);
    final businessReviews = provider.reviewsForBusiness(businessId);
    final businessOffers = provider.offersForBusiness(businessId);
    final currentUid = FirebaseAuth.instance.currentUser?.uid;
    final myReview = provider.userReviewForBusiness(businessId, currentUid);
    final avgRating = provider.averageRatingForBusiness(businessId);
    final reviewCount = businessReviews.length;
    final isFavorite = provider.isFavorite(businessId);
    final isBookmarked = provider.isBookmarked(businessId);
    final isFollowing = provider.isFollowing(businessId);
    final avgSpend = provider.averageSpendForBusiness(businessId);

    final badgeBg = isDark ? AppColors.badgeDarkBg : AppColors.badgeLightBg;
    final badgeFg = isDark ? AppColors.badgeDarkFg : AppColors.badgeLightFg;

    Widget buildBody(Map<String, dynamic> data) {
      final fullData = <String, dynamic>{'id': businessId, ...data};
      final imageUrls =
          (data['images'] as List<dynamic>?)?.cast<String>() ?? [];
      final name = (data['name'] ?? 'Untitled Business').toString();
      final description =
          (data['description'] ?? 'No description provided.').toString();
      final openingHours = (data['opening_hours'] ?? 'N/A').toString();
      final closingHours = (data['closing_hours'] ?? 'N/A').toString();
      final phone = (data['phone'] ?? '').toString();
      final email = (data['email'] ?? '').toString();
      final city = (data['city'] ?? '').toString();
      final category = (data['category'] ?? 'General').toString();
      final ownerName = (data['owner_name'] ?? 'N/A').toString();
      final priceRange = (data['price_range'] ?? 'N/A').toString();
      final operatingDays = (data['operating_days'] ?? 'N/A').toString();
      final hoursStatus = BusinessHours.evaluate(fullData);

      return Scaffold(
        body: CustomScrollView(
          slivers: [
            // Edge-to-edge Hero SliverAppBar with translucent circular controls
            SliverAppBar(
              expandedHeight: 270,
              pinned: true,
              backgroundColor: scheme.surface,
              surfaceTintColor: Colors.transparent,
              leading: Padding(
                padding: const EdgeInsets.all(8),
                child: _OverlayIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onTap: () => Navigator.pop(context),
                ),
              ),
              actions: [
                _OverlayIconButton(
                  icon: isFollowing
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_none_rounded,
                  iconColor: isFollowing ? AppColors.darkAccent : Colors.white,
                  tooltip: isFollowing ? 'Following' : 'Follow for alerts',
                  onTap: isGuest
                      ? () => _showAuthModal(context)
                      : () async {
                          HapticFeedback.selectionClick();
                          await provider.toggleFollow(businessId, name);
                          if (!context.mounted) return;
                          Sonner.info(
                            context,
                            isFollowing ? 'Unfollowed $name' : 'Following $name',
                          );
                        },
                ),
                const SizedBox(width: 8),
                _OverlayIconButton(
                  icon: isFavorite
                      ? Icons.favorite_rounded
                      : Icons.favorite_outline_rounded,
                  iconColor: isFavorite ? scheme.error : Colors.white,
                  tooltip: isFavorite ? 'Remove favorite' : 'Favorite',
                  onTap: isGuest
                      ? () => _showAuthModal(context)
                      : () {
                          HapticFeedback.selectionClick();
                          provider.toggleFavorite(fullData);
                        },
                ),
                const SizedBox(width: 8),
                _OverlayIconButton(
                  icon: isBookmarked
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_outline_rounded,
                  iconColor: isBookmarked ? AppColors.darkAccent : Colors.white,
                  tooltip: isBookmarked ? 'Remove bookmark' : 'Bookmark',
                  onTap: isGuest
                      ? () => _showAuthModal(context)
                      : () {
                          HapticFeedback.selectionClick();
                          provider.toggleBookmark(fullData);
                        },
                ),
                const SizedBox(width: 8),
                Builder(
                  builder: (ctx) {
                    final uid = FirebaseAuth.instance.currentUser?.uid;
                    final reporters = (data['flaggedBy'] as List<dynamic>?)
                            ?.map((e) => e.toString())
                            .toSet() ??
                        <String>{};
                    final alreadyReported =
                        uid != null && reporters.contains(uid);
                    return _OverlayIconButton(
                      icon: alreadyReported
                          ? Icons.flag_rounded
                          : Icons.outlined_flag_rounded,
                      iconColor: alreadyReported
                          ? Colors.white.withValues(alpha: 0.65)
                          : Colors.white,
                      tooltip: alreadyReported ? 'Reported' : localization.flag,
                      onTap: () => _flagBusiness(ctx, fullData),
                    );
                  },
                ),
                const SizedBox(width: 12),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: _HeroCarousel(
                  imageUrls: imageUrls,
                  category: category,
                ),
              ),
            ),

            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 110),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // Category + City + Rating Row
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          category,
                          style: textTheme.labelSmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (city.isNotEmpty)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            city,
                            style: textTheme.labelSmall?.copyWith(
                              color: badgeFg,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (hoursStatus.isKnown)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: hoursStatus.isOpen
                                ? badgeBg
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: scheme.outline),
                          ),
                          child: Text(
                            hoursStatus.detail.isNotEmpty
                                ? '${hoursStatus.label} · ${hoursStatus.detail}'
                                : hoursStatus.label,
                            style: textTheme.labelSmall?.copyWith(
                              color: hoursStatus.isOpen
                                  ? badgeFg
                                  : scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (reviewCount > 0)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.star_rounded,
                              size: 16,
                              color: AppColors.ratingStar,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${avgRating.toStringAsFixed(1)} ($reviewCount)',
                              style: textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          name,
                          style: textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.6,
                          ),
                        ),
                      ),
                      if (provider.isBusinessOwnerVerified(data)) ...[
                        const SizedBox(width: 8),
                        const VerifiedBadge(size: 22),
                      ],
                    ],
                  ),
                  if (businessOffers.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    ...businessOffers.map((offer) {
                      final discount =
                          (offer['discount'] ?? '').toString().trim();
                      final desc =
                          (offer['description'] ?? '').toString().trim();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerHighest
                                .withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: scheme.outline),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.local_offer_outlined,
                                size: 18,
                                color: AppColors.accentOf(context),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        if (discount.isNotEmpty) ...[
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: scheme.primary,
                                              borderRadius:
                                                  BorderRadius.circular(5),
                                            ),
                                            child: Text(
                                              discount.toUpperCase(),
                                              style: TextStyle(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color: scheme.onPrimary,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 7),
                                        ],
                                        Expanded(
                                          child: Text(
                                            (offer['title'] ?? 'Special Offer')
                                                .toString(),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.labelLarge
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (desc.isNotEmpty) ...[
                                      const SizedBox(height: 3),
                                      Text(
                                        desc,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                          height: 1.4,
                                        ),
                                      ),
                                    ],
                                    const SizedBox(height: 6),
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: TextButton.icon(
                                        style: TextButton.styleFrom(
                                          padding: EdgeInsets.zero,
                                          minimumSize: const Size(0, 32),
                                          foregroundColor:
                                              AppColors.accentOf(context),
                                        ),
                                        onPressed: () {
                                          if (isGuest) {
                                            _showAuthModal(context);
                                          } else {
                                            OfferClaimSheet.show(
                                              context,
                                              offer: offer,
                                            );
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.confirmation_number_outlined,
                                          size: 15,
                                        ),
                                        label: Text(localization.claim_offer),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                  const SizedBox(height: 12),

                  // Quick Booking, WhatsApp, Telegram & Save to List Row (#3, #6)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () {
                          if (isGuest) {
                            _showAuthModal(context);
                          } else {
                            BookingRequestSheet.show(
                              context,
                              businessId: businessId,
                              businessName: name,
                              creatorId: (data['creatorId'] ?? '').toString(),
                            );
                          }
                        },
                        icon: Icon(
                          Icons.event_available_outlined,
                          size: 17,
                          color: AppColors.accentOf(context),
                        ),
                        label: Text(localization.request_booking),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          if (isGuest) {
                            _showAuthModal(context);
                          } else {
                            SavedListsSheet.show(
                              context,
                              businessId: businessId,
                              businessName: name,
                            );
                          }
                        },
                        icon: const Icon(Icons.playlist_add_rounded, size: 18),
                        label: Text(localization.add_to_list),
                      ),
                      if (((data['whatsapp'] ?? '').toString().trim()).isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () async {
                            final raw = data['whatsapp']
                                .toString()
                                .replaceAll(RegExp(r'[^0-9]'), '');
                            final uri = Uri.parse('https://wa.me/$raw');
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          },
                          icon: const Icon(Icons.chat_outlined, size: 16),
                          label: const Text('WhatsApp'),
                        ),
                      if (((data['telegram'] ?? '').toString().trim()).isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () async {
                            final handle = data['telegram']
                                .toString()
                                .trim()
                                .replaceFirst('@', '');
                            final uri = Uri.parse('https://t.me/$handle');
                            await launchUrl(
                              uri,
                              mode: LaunchMode.externalApplication,
                            );
                          },
                          icon: const Icon(Icons.send_outlined, size: 16),
                          label: const Text('Telegram'),
                        ),
                    ],
                  ),
                  if (BusinessHours.hasFastingMenu(data) ||
                      BusinessHours.holidayHoursNote(data).isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      [
                        if (BusinessHours.hasFastingMenu(data))
                          localization.fasting_menu,
                        if (BusinessHours.holidayHoursNote(data).isNotEmpty)
                          BusinessHours.holidayHoursNote(data),
                      ].join('  ·  '),
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.accentOf(context),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  // Location & Directions (unified for EVERY business with coordinates)
                  Builder(builder: (ctx) {
                    final loc = data['location'];
                    final lat = loc is Map
                        ? (loc['latitude'] as num?)?.toDouble()
                        : null;
                    final lng = loc is Map
                        ? (loc['longitude'] as num?)?.toDouble()
                        : null;
                    if (lat == null || lng == null) {
                      return const SizedBox.shrink();
                    }
                    final userPos = Provider.of<LocationProvider>(ctx).currentPosition;
                    final distMeters = DistanceUtils.distanceMetersTo(userPos, data);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _BusinessLocationPreviewCard(
                        businessId: businessId,
                        businessPosition: LatLng(lat, lng),
                        businessName: name,
                        category: category,
                        city: city,
                        landmark: (data['landmark'] ?? '').toString().trim(),
                        userPosition: userPos != null
                            ? LatLng(userPos.latitude, userPos.longitude)
                            : null,
                        distanceLabel: distMeters != null
                            ? DistanceUtils.compactLabel(distMeters, localization)
                            : null,
                      ),
                    );
                  }),

                  // Landmark + Copy Ride / Taxi Note
                  if (((data['landmark'] ?? '').toString().trim()).isNotEmpty ||
                      city.isNotEmpty) ...[
                    Builder(builder: (ctx) {
                      final landmark =
                          (data['landmark'] ?? '').toString().trim();
                      final rideNote = [
                        name,
                        if (landmark.isNotEmpty) landmark,
                        if (city.isNotEmpty) city,
                      ].join(', ');
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest
                              .withValues(alpha: 0.42),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: scheme.outline),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.directions_car_outlined,
                              size: 19,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    landmark.isNotEmpty
                                        ? 'LANDMARK DIRECTIONS'
                                        : 'AREA',
                                    style: textTheme.labelSmall?.copyWith(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.7,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    landmark.isNotEmpty ? landmark : city,
                                    style: textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: rideNote),
                                );
                                if (!ctx.mounted) return;
                                Sonner.success(
                                  ctx,
                                  'Ride note copied',
                                  description: rideNote,
                                );
                              },
                              child: const Text('Copy note'),
                            ),
                          ],
                        ),
                      );
                    }),
                    const SizedBox(height: 16),
                  ],

                  // Budget Tier + Reviewer Avg Spend + Payment Methods + Amenities (open, zero pill soup)
                  Builder(builder: (ctx) {
                    const paymentKeys = {
                      'telebirr',
                      'cbe birr',
                      'pos card',
                      'cash only',
                      'card',
                      'bank transfer',
                    };
                    final tier = (data['priceTier'] ?? '').toString().trim();
                    final all =
                        ((data['amenities'] as List<dynamic>?) ?? const [])
                            .map((e) => e.toString().trim())
                            .where((e) => e.isNotEmpty)
                            .toList();
                    final payments = all
                        .where((a) => paymentKeys.contains(a.toLowerCase()))
                        .toList();
                    final extras = all
                        .where((a) => !paymentKeys.contains(a.toLowerCase()))
                        .toList();

                    IconData iconFor(String raw) {
                      final l = raw.toLowerCase();
                      if (l.contains('telebirr') || l.contains('cbe')) {
                        return Icons.phone_android_rounded;
                      }
                      if (l.contains('card') || l.contains('pos')) {
                        return Icons.credit_card_rounded;
                      }
                      if (l.contains('cash')) return Icons.payments_outlined;
                      if (l.contains('wi-fi') || l.contains('wifi')) {
                        return Icons.wifi_rounded;
                      }
                      if (l.contains('parking')) {
                        return Icons.local_parking_rounded;
                      }
                      if (l.contains('generator')) return Icons.bolt_rounded;
                      return Icons.check_rounded;
                    }

                    if (tier.isEmpty &&
                        avgSpend == null &&
                        payments.isEmpty &&
                        extras.isEmpty) {
                      return const SizedBox.shrink();
                    }

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (tier.isNotEmpty || avgSpend != null) ...[
                          Text(
                            [
                              if (tier.isNotEmpty) tier,
                              if (avgSpend != null)
                                'Avg spend ${avgSpend.round()} ETB / person',
                            ].join('  ·  '),
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (payments.isNotEmpty) ...[
                          Text(
                            'PAYMENT METHODS',
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 20,
                            runSpacing: 12,
                            children: payments
                                .map(
                                  (m) => Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      PaymentMethodLogo(
                                        method: m,
                                        size: 24,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        m,
                                        style: textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 16),
                        ],
                        if (extras.isNotEmpty) ...[
                          Text(
                            'AMENITIES',
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 20,
                            runSpacing: 10,
                            children: extras
                                .map(
                                  (a) => Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        iconFor(a),
                                        size: 17,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        a,
                                        style: textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                                .toList(),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Divider(
                          height: 1,
                          color: scheme.outline.withValues(alpha: 0.7),
                        ),
                        const SizedBox(height: 20),
                      ],
                    );
                  }),

                  // Menu / Services & Prices Catalog
                  Builder(builder: (ctx) {
                    final catalog =
                        ((data['catalog'] as List<dynamic>?) ?? const [])
                            .whereType<Map>()
                            .map((e) => Map<String, dynamic>.from(e))
                            .toList();
                    if (catalog.isEmpty) return const SizedBox.shrink();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Menu & Prices',
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Card(
                            margin: EdgeInsets.zero,
                            child: Column(
                              children: List.generate(catalog.length, (i) {
                                final item = catalog[i];
                                final p =
                                    (item['price'] as num?)?.toDouble() ?? 0;
                                final grp =
                                    (item['category'] ?? '').toString().trim();
                                final desc = (item['description'] ?? '')
                                    .toString()
                                    .trim();
                                return Column(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                        vertical: 12,
                                      ),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  (item['name'] ?? '')
                                                      .toString(),
                                                  style: textTheme.bodyMedium
                                                      ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                if (grp.isNotEmpty)
                                                  Text(
                                                    grp,
                                                    style: textTheme.labelSmall
                                                        ?.copyWith(
                                                      color: scheme
                                                          .onSurfaceVariant,
                                                    ),
                                                  ),
                                                if (desc.isNotEmpty) ...[
                                                  const SizedBox(height: 2),
                                                  Text(
                                                    desc,
                                                    style: textTheme.bodySmall
                                                        ?.copyWith(
                                                      color: scheme
                                                          .onSurfaceVariant,
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Text(
                                            '${p.toStringAsFixed(0)} ETB',
                                            style: AppTypography.numeric(
                                              ctx,
                                              size: 13.5,
                                              color: scheme.onSurface,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (i < catalog.length - 1)
                                      const Divider(height: 1, indent: 16),
                                  ],
                                );
                              }),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                  // Contact Quick Pills
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                          ),
                          icon: const Icon(Icons.mail_outline_rounded, size: 18),
                          label: Text(localization.email),
                          onPressed: isGuest
                              ? () => _showAuthModal(context)
                              : () => EmailAction.launchEmail(
                                    toEmail: email,
                                    subject: 'Regarding $name',
                                    body: 'Hello, I would like to inquire...',
                                  ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                          ),
                          icon: const Icon(Icons.share_outlined, size: 18),
                          label: Text(localization.share),
                          onPressed: isGuest
                              ? () => _showAuthModal(context)
                              : () => ShareService.shareBusiness(
                                    name: name,
                                    description: description,
                                    phone: phone,
                                    category: category,
                                    context: context,
                                  ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // About
                  Text(
                    localization.about,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Details Card
                  Text(
                    'Details',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Column(
                      children: [
                        _DetailRow(
                          icon: Icons.person_outline_rounded,
                          label: localization.owners_name,
                          value: ownerName,
                        ),
                        const Divider(indent: 52),
                        _DetailRow(
                          icon: Icons.schedule_rounded,
                          label: 'Business Hours',
                          value: '$openingHours – $closingHours',
                        ),
                        const Divider(indent: 52),
                        _DetailRow(
                          icon: Icons.calendar_today_outlined,
                          label: localization.operating_days,
                          value: operatingDays,
                        ),
                        const Divider(indent: 52),
                        _DetailRow(
                          icon: Icons.payments_outlined,
                          label: localization.prince_range,
                          value: priceRange,
                        ),
                        const Divider(indent: 52),
                        _DetailRow(
                          icon: Icons.phone_outlined,
                          label: localization.phone,
                          value: phone.isNotEmpty ? phone : 'N/A',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Inline Customer Reviews Section
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Customer Reviews ($reviewCount)',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      if (reviewCount > 0)
                        TextButton(
                          onPressed: () => BusinessReviewsSheet.show(
                            context,
                            businessId: businessId,
                            businessName: name,
                            category: category,
                            isGuest: isGuest,
                          ),
                          child: const Text('See all'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (businessReviews.isEmpty)
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(
                          'No reviews yet. Be the first to share your experience.',
                          style: textTheme.bodyMedium?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  else
                    ...(([...businessReviews]..sort((a, b) {
                      final pinId = (data['pinnedReviewId'] ?? '').toString();
                      final ap = (a['reviewId'] ?? a['id'] ?? '').toString() == pinId;
                      final bp = (b['reviewId'] ?? b['id'] ?? '').toString() == pinId;
                      if (ap && !bp) return -1;
                      if (!ap && bp) return 1;
                      return 0;
                    })).take(6)).map((rev) {
                      final r = ((rev['rating'] as num?)?.toInt() ?? 0).clamp(0, 5);
                      final dateStr = _formatDate(rev['created_at']);
                      final reviewer = (rev['name'] ?? 'Customer').toString();
                      final isMine =
                          currentUid != null && rev['userId'] == currentUid;
                      final revId = (rev['reviewId'] ?? rev['id'] ?? '').toString();
                      final isPinned = revId.isNotEmpty &&
                          revId == (data['pinnedReviewId'] ?? '').toString();
                      final isHelpful = provider.isReviewHelpful(rev, currentUid);
                      final helpfulCnt = provider.reviewHelpfulCount(rev);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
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
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: textTheme.labelLarge
                                                      ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                              if (provider.isUserVerified(
                                                rev['userId']?.toString(),
                                              )) ...[
                                                const SizedBox(width: 4),
                                                const VerifiedBadge(size: 14),
                                              ],
                                              if (isMine) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: badgeBg,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      4,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    'YOU',
                                                    style: TextStyle(
                                                      fontSize: 9,
                                                      fontWeight:
                                                          FontWeight.w700,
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
                                                    : Icons
                                                        .star_outline_rounded,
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
                                          context,
                                          size: 11,
                                          weight: FontWeight.w500,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                  ],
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
                                    (rev['comment'] ?? '').toString(),
                                    style: textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurface,
                                      height: 1.5,
                                    ),
                                  ),
                                ),
                                if (((rev['images'] as List<dynamic>?) ??
                                        const [])
                                    .isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  ReviewPhotoStrip(
                                    imageUrls: (rev['images'] as List<dynamic>)
                                        .map((e) => e.toString())
                                        .toList(),
                                    category: category,
                                  ),
                                ],
                                if ((rev['ownerReply'] ?? '')
                                    .toString()
                                    .trim()
                                    .isNotEmpty) ...[
                                  const SizedBox(height: 12),
                                  OwnerReplyCard(
                                    reply: rev['ownerReply'].toString().trim(),
                                    repliedAt: rev['ownerReplyAt'],
                                    businessName: name,
                                  ),
                                ],
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    if (isPinned) ...[
                                      Icon(
                                        Icons.push_pin_rounded,
                                        size: 13,
                                        color: AppColors.accentOf(context),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        localization.pinned_review.toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.7,
                                          color: AppColors.accentOf(context),
                                        ),
                                      ),
                                    ],
                                    const Spacer(),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        minimumSize: const Size(0, 34),
                                        foregroundColor: isHelpful
                                            ? AppColors.accentOf(context)
                                            : scheme.onSurfaceVariant,
                                      ),
                                      onPressed: () {
                                        if (isGuest) {
                                          _showAuthModal(context);
                                        } else {
                                          provider.toggleReviewHelpful(rev);
                                        }
                                      },
                                      icon: Icon(
                                        isHelpful
                                            ? Icons.thumb_up_rounded
                                            : Icons.thumb_up_outlined,
                                        size: 14,
                                      ),
                                      label: Text(
                                        helpfulCnt > 0
                                            ? '${localization.helpful} ($helpfulCnt)'
                                            : localization.helpful,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ],
                                ),
                                if (isMine) ...[
                                  const SizedBox(height: 10),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      TextButton.icon(
                                        onPressed: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => ReviewPage(
                                              businessId: businessId,
                                              reviewData: rev,
                                            ),
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.edit_outlined,
                                          size: 15,
                                        ),
                                        label: const Text('Edit'),
                                      ),
                                      TextButton.icon(
                                        style: TextButton.styleFrom(
                                          foregroundColor: scheme.error,
                                        ),
                                        onPressed: () async {
                                          final ok = await Sonner.confirm(
                                            context,
                                            title: 'Remove Review',
                                            message:
                                                'Remove your review for $name permanently?',
                                            confirmLabel: 'Remove',
                                            isDestructive: true,
                                          );
                                          if (!ok || !context.mounted) return;
                                          final rid = (rev['id'] ??
                                                  rev['reviewId'] ??
                                                  '')
                                              .toString();
                                          try {
                                            await FirebaseFirestore.instance
                                                .collection('users')
                                                .doc(currentUid)
                                                .collection('reviews')
                                                .doc(rid)
                                                .delete();
                                            provider.invalidateReviews();
                                            if (!context.mounted) return;
                                            Sonner.success(
                                              context,
                                              'Review removed',
                                            );
                                          } catch (e) {
                                            if (!context.mounted) return;
                                            Sonner.error(
                                              context,
                                              'Unable to remove review',
                                              description: '$e',
                                            );
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 16,
                                        ),
                                        label: const Text('Remove'),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
                ]),
              ),
            ),
          ],
        ),

        // Sticky Bottom Action Bar
        bottomNavigationBar: Container(
          padding: EdgeInsets.fromLTRB(
            16,
            12,
            16,
            12 + MediaQuery.of(context).viewPadding.bottom,
          ),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(top: BorderSide(color: scheme.outline)),
          ),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    onPressed: isGuest
                        ? () => _showAuthModal(context)
                        : () {
                            AnalyticsTracker.trackCallTap(businessId);
                            CallAction.launchCaller(phone);
                          },
                    icon: const Icon(Icons.call_outlined, size: 19),
                    label: Text(localization.call),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: isGuest
                        ? () => _showAuthModal(context)
                        : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ReviewPage(
                                  businessId: businessId,
                                  reviewData: myReview,
                                ),
                              ),
                            ),
                    icon: Icon(
                      myReview != null
                          ? Icons.edit_outlined
                          : Icons.rate_review_outlined,
                      size: 19,
                    ),
                    label: Text(
                      myReview != null
                          ? 'Edit Review'
                          : localization.write_review,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // Instant cached paint if available, otherwise fall back to Firestore doc.
    if (cached != null) return buildBody(cached);

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('businesses')
          .doc(businessId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: Center(
              child: CircularProgressIndicator(color: scheme.primary),
            ),
          );
        }
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return Scaffold(
            appBar: AppBar(title: Text(localization.business_details)),
            body: Center(child: Text(localization.no_business)),
          );
        }
        return buildBody(snapshot.data!.data() as Map<String, dynamic>);
      },
    );
  }
}

class _OverlayIconButton extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String tooltip;
  final VoidCallback onTap;

  const _OverlayIconButton({
    required this.icon,
    this.iconColor = Colors.white,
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
            width: 38,
            height: 38,
            child: Icon(icon, size: 20, color: iconColor),
          ),
        ),
      ),
    );
  }
}

class _HeroCarousel extends StatefulWidget {
  final List<String> imageUrls;
  final String? category;
  const _HeroCarousel({required this.imageUrls, this.category});

  @override
  State<_HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<_HeroCarousel> {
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
        // Top scrim so overlaid buttons remain legible on light photos
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 96,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.45),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
        if (widget.imageUrls.length > 1)
          Positioned(
            bottom: 14,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                widget.imageUrls.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: _index == i ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(99),
                    color: _index == i
                        ? Colors.white
                        : Colors.white.withValues(alpha: 0.5),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      child: Row(
        children: [
          Icon(icon, size: 20, color: scheme.onSurfaceVariant),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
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

class _BusinessLocationPreviewCard extends StatefulWidget {
  final String businessId;
  final LatLng businessPosition;
  final String businessName;
  final String category;
  final String city;
  final String landmark;
  final LatLng? userPosition;
  final String? distanceLabel;

  const _BusinessLocationPreviewCard({
    required this.businessId,
    required this.businessPosition,
    required this.businessName,
    required this.category,
    required this.city,
    required this.landmark,
    this.userPosition,
    this.distanceLabel,
  });

  @override
  State<_BusinessLocationPreviewCard> createState() =>
      _BusinessLocationPreviewCardState();
}

class _BusinessLocationPreviewCardState
    extends State<_BusinessLocationPreviewCard> {
  BitmapDescriptor? _pin;
  String? _mapStyle;

  @override
  void initState() {
    super.initState();
    _loadAssets();
  }

  Future<void> _loadAssets() async {
    try {
      final results = await Future.wait([
        MapPinBuilder.destinationPin(selected: true),
        rootBundle.loadString('assets/map_style.json').catchError((_) => ''),
      ]);
      if (!mounted) return;
      setState(() {
        _pin = results[0] as BitmapDescriptor;
        final style = (results[1] as String).trim();
        _mapStyle = style.isNotEmpty ? style : null;
      });
    } catch (_) {}
  }

  void _openDirections() {
    AnalyticsTracker.trackDirectionTap(widget.businessId);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => DirectionsMapPage(
          businessPosition: widget.businessPosition,
          businessName: widget.businessName,
          category: widget.category,
          city: widget.city,
          landmark: widget.landmark,
          initialUserPosition: widget.userPosition,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);
    final l = AppLocalizations.of(context)!;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            onTap: _openDirections,
            child: SizedBox(
              height: 152,
              child: AbsorbPointer(
                child: GoogleMap(
                  style: _mapStyle,
                  liteModeEnabled: true,
                  initialCameraPosition: CameraPosition(
                    target: widget.businessPosition,
                    zoom: 14.8,
                  ),
                  markers: {
                    Marker(
                      markerId: const MarkerId('dest'),
                      position: widget.businessPosition,
                      icon: _pin ?? BitmapDescriptor.defaultMarker,
                      anchor: const Offset(0.5, 0.92),
                    ),
                  },
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  mapToolbarEnabled: false,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Icon(Icons.location_on_outlined, size: 18, color: accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.city.isNotEmpty
                            ? widget.city
                            : 'Pinned location',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                        ),
                      ),
                      if (widget.distanceLabel != null)
                        Text(
                          widget.distanceLabel!,
                          style: AppTypography.numeric(
                            context,
                            size: 11.5,
                            weight: FontWeight.w500,
                            letterSpacing: 0,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 40,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: _openDirections,
                    icon: const Icon(Icons.directions_rounded, size: 16),
                    label: Text(
                      l.get_directions,
                      style: const TextStyle(fontSize: 12.5),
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
