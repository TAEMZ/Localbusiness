import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/fade_slide_in.dart';
import 'package:localbusiness/widgets/smart_image.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:localbusiness/widgets/trend_line_chart.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

class OwnerAnalyticsPage extends StatefulWidget {
  const OwnerAnalyticsPage({super.key});

  @override
  State<OwnerAnalyticsPage> createState() => _OwnerAnalyticsPageState();
}

class _OwnerAnalyticsPageState extends State<OwnerAnalyticsPage> {
  int _monthsWindow = 6; // 3, 6, or 12

  DateTime? _parseDate(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  Future<void> _exportCsvReport(
    BuildContext context, {
    required List<Map<String, dynamic>> businesses,
    required List<Map<String, dynamic>> ownerReviews,
    required List<Map<String, dynamic>> ownerOffers,
    required BusinessProvider provider,
  }) async {
    final buf = StringBuffer();
    String esc(String v) => '"${v.replaceAll('"', '""')}"';
    buf.writeln(
      'Business,Category,City,Avg Rating,Reviews,Views,Calls,Directions,Flags,Category Avg',
    );
    for (final b in businesses) {
      final id = b['id'].toString();
      final cat = (b['category'] ?? '').toString();
      final avg = provider.averageRatingForBusiness(id).toStringAsFixed(2);
      final revs = provider.reviewCountForBusiness(id);
      final bench = provider.categoryAverageRating(cat).toStringAsFixed(2);
      buf.writeln([
        esc((b['name'] ?? '').toString()),
        esc(cat),
        esc((b['city'] ?? '').toString()),
        avg,
        revs,
        (b['viewCount'] as num?)?.toInt() ?? 0,
        (b['callCount'] as num?)?.toInt() ?? 0,
        (b['directionCount'] as num?)?.toInt() ?? 0,
        (b['flags'] as num?)?.toInt() ?? 0,
        bench,
      ].join(','));
    }
    if (ownerOffers.isNotEmpty) {
      buf.writeln();
      buf.writeln('Offer,Business,Claims,Redemptions,Active');
      for (final o in ownerOffers) {
        buf.writeln([
          esc((o['title'] ?? '').toString()),
          esc((o['businessName'] ?? '').toString()),
          (o['claimCount'] as num?)?.toInt() ?? 0,
          (o['redemptionCount'] as num?)?.toInt() ?? 0,
          o['isActive'] != false ? 'Yes' : 'No',
        ].join(','));
      }
    }
    await Share.share(
      buf.toString(),
      subject:
          'Addis Guide Analytics Report (${DateFormat('yyyy-MM-dd').format(DateTime.now())})',
    );
    if (!context.mounted) return;
    Sonner.success(context, AppLocalizations.of(context)!.report_exported);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final localization = AppLocalizations.of(context)!;
    final accent = AppColors.accentOf(context);
    final userId = FirebaseAuth.instance.currentUser?.uid;
    final provider = Provider.of<BusinessProvider>(context);

    if (userId == null) {
      return const Center(child: Text('Sign in to view analytics.'));
    }

    final ownedBusinesses = provider.businessesForOwner(userId);
    final ownedIds = ownedBusinesses.map((b) => b['id'] as String).toSet();
    final ownerReviews = provider.allReviews
        .where((r) =>
            r['reviewedId'] == userId || ownedIds.contains(r['business_id']))
        .toList();

    var totalRating = 0.0;
    var positive = 0;
    var totalFlags = 0;
    var totalViews = 0;
    var totalCalls = 0;
    var totalDirections = 0;
    final starCounts = <int, int>{1: 0, 2: 0, 3: 0, 4: 0, 5: 0};

    for (final b in ownedBusinesses) {
      totalFlags += (b['flags'] as num?)?.toInt() ?? 0;
      totalViews += (b['viewCount'] as num?)?.toInt() ?? 0;
      totalCalls += (b['callCount'] as num?)?.toInt() ?? 0;
      totalDirections += (b['directionCount'] as num?)?.toInt() ?? 0;
    }
    for (final r in ownerReviews) {
      final rating = (r['rating'] as num?)?.toDouble() ?? 0.0;
      totalRating += rating;
      final bucket = rating.round().clamp(1, 5);
      starCounts[bucket] = (starCounts[bucket] ?? 0) + 1;
      if (rating >= 4) positive++;
    }
    final avgRating =
        ownerReviews.isNotEmpty ? totalRating / ownerReviews.length : 0.0;
    final positiveRate = ownerReviews.isNotEmpty
        ? ((positive / ownerReviews.length) * 100).round()
        : 0;

    // Time-series points for selected window
    final now = DateTime.now();
    final volumePoints = <ChartPoint>[];
    final ratingPoints = <ChartPoint>[];
    var periodVolume = 0;

    for (var i = _monthsWindow - 1; i >= 0; i--) {
      final monthStart = DateTime(now.year, now.month - i, 1);
      final label = DateFormat('MMM').format(monthStart);
      var count = 0;
      var sum = 0.0;
      for (final r in ownerReviews) {
        final dt = _parseDate(r['created_at']);
        if (dt != null &&
            dt.year == monthStart.year &&
            dt.month == monthStart.month) {
          count++;
          sum += (r['rating'] as num?)?.toDouble() ?? 0.0;
        }
      }
      periodVolume += count;
      volumePoints.add(ChartPoint(label: label, value: count.toDouble()));
      ratingPoints.add(
        ChartPoint(label: label, value: count > 0 ? sum / count : 0.0),
      );
    }

    // Ranked per-listing performance
    final ranked = [...ownedBusinesses]..sort((a, b) {
        final ra = provider.averageRatingForBusiness(a['id'] as String);
        final rb = provider.averageRatingForBusiness(b['id'] as String);
        if (rb != ra) return rb.compareTo(ra);
        return provider
            .reviewCountForBusiness(b['id'] as String)
            .compareTo(provider.reviewCountForBusiness(a['id'] as String));
      });

    return RefreshIndicator(
      color: accent,
      onRefresh: () => provider.ensureLoaded(forceRefresh: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
        children: [
          // Editorial Hero Performance Banner
          FadeSlideIn(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      'assets/images/addis_restaurant.png',
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            const Color(0xFF141413).withValues(alpha: 0.94),
                            const Color(0xFF1C1917).withValues(alpha: 0.84),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'PORTFOLIO PERFORMANCE',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.7,
                                color: Color(0xFFD4955F),
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '$positiveRate% positive',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFF4F1EC),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              ownerReviews.isNotEmpty
                                  ? avgRating.toStringAsFixed(2)
                                  : '—',
                              style: AppTypography.display(
                                context,
                                size: 46,
                                color: const Color(0xFFF4F1EC),
                                letterSpacing: -1.5,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(
                                        Icons.star_rounded,
                                        color: Color(0xFFD4955F),
                                        size: 16,
                                      ),
                                      SizedBox(width: 3),
                                      Text(
                                        'Average Score',
                                        style: TextStyle(
                                          color: Color(0xFFD6D3D1),
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    '${ownerReviews.length} total reviews · ${ownedBusinesses.length} listings',
                                    style: const TextStyle(
                                      color: Color(0xFFA8A29E),
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),

                        // Sleek Range Segmented Control
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [3, 6, 12].map((m) {
                              final selected = _monthsWindow == m;
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () =>
                                      setState(() => _monthsWindow = m),
                                  child: AnimatedContainer(
                                    duration:
                                        const Duration(milliseconds: 180),
                                    height: 32,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? const Color(0xFFF4F1EC)
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      m == 12 ? '1Y' : '${m}M',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: selected
                                            ? const Color(0xFF141413)
                                            : const Color(0xFFD6D3D1),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _exportCsvReport(
                context,
                businesses: ownedBusinesses,
                ownerReviews: ownerReviews,
                ownerOffers: provider.offersForOwner(userId),
                provider: provider,
              ),
              icon: Icon(Icons.ios_share_rounded, size: 17, color: accent),
              label: Text(
                localization.export_report,
                style: TextStyle(color: accent, fontWeight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 6),

          // Compact Horizontal KPI Strip
          FadeSlideIn(
            delayMs: 60,
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 16,
                ),
                child: Row(
                  children: [
                    _KpiStat(
                      label: localization.total_businesses,
                      value: '${ownedBusinesses.length}',
                    ),
                    _vLine(scheme),
                    _KpiStat(
                      label: 'Period Reviews',
                      value: '$periodVolume',
                    ),
                    _vLine(scheme),
                    _KpiStat(
                      label: localization.total_flags,
                      value: '$totalFlags',
                      isAlert: totalFlags > 0,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Customer Engagement Counters (Views, Calls, Directions)
          FadeSlideIn(
            delayMs: 85,
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ENGAGEMENT',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Customer Actions',
                      style: AppTypography.display(context, size: 20),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        _KpiStat(label: 'Listing Views', value: '$totalViews'),
                        _vLine(scheme),
                        _KpiStat(label: 'Call Taps', value: '$totalCalls'),
                        _vLine(scheme),
                        _KpiStat(
                          label: 'Directions',
                          value: '$totalDirections',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Line Graph 1: Review Volume
          FadeSlideIn(
            delayMs: 110,
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'VOLUME',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.4,
                                  color: accent,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Review Activity',
                                style: AppTypography.display(context, size: 20),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '$periodVolume total',
                          style: AppTypography.numeric(
                            context,
                            size: 13,
                            weight: FontWeight.w700,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TrendLineChart(
                      points: volumePoints,
                      lineColor: accent,
                      valueFormatter: (v) => v.round().toString(),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Line Graph 2: Rating Trend
          FadeSlideIn(
            delayMs: 160,
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'QUALITY',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Rating Trajectory',
                      style: AppTypography.display(context, size: 20),
                    ),
                    const SizedBox(height: 14),
                    TrendLineChart(
                      points: ratingPoints,
                      minY: 0,
                      maxY: 5,
                      benchmarkY: 4.0,
                      benchmarkLabel: 'Target 4.0',
                      lineColor: scheme.onSurface,
                      valueFormatter: (v) => v.toStringAsFixed(1),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Rating Distribution Histogram
          FadeSlideIn(
            delayMs: 200,
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BREAKDOWN',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                        color: accent,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Score Distribution',
                      style: AppTypography.display(context, size: 20),
                    ),
                    const SizedBox(height: 14),
                    ...List.generate(5, (idx) {
                      final stars = 5 - idx;
                      final count = starCounts[stars] ?? 0;
                      final ratio = ownerReviews.isNotEmpty
                          ? (count / ownerReviews.length).clamp(0.0, 1.0)
                          : 0.0;
                      final pct = (ratio * 100).round();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 11),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 32,
                              child: Row(
                                children: [
                                  Text(
                                    '$stars',
                                    style: AppTypography.numeric(
                                      context,
                                      size: 13,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  const Icon(
                                    Icons.star_rounded,
                                    size: 13,
                                    color: AppColors.ratingStar,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(99),
                                child: LinearProgressIndicator(
                                  value: ratio,
                                  minHeight: 7,
                                  backgroundColor:
                                      scheme.surfaceContainerHighest,
                                  color: stars >= 4
                                      ? accent
                                      : scheme.onSurfaceVariant
                                          .withValues(alpha: 0.55),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            SizedBox(
                              width: 60,
                              child: Text(
                                '$count  ($pct%)',
                                textAlign: TextAlign.right,
                                style: AppTypography.numeric(
                                  context,
                                  size: 11.5,
                                  weight: FontWeight.w600,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }),
                  ],
                ),
              ),
            ),
          ),

          if (ranked.isNotEmpty) ...[
            const SizedBox(height: 16),
            FadeSlideIn(
              delayMs: 240,
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'PORTFOLIO',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                          color: accent,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Top Listings',
                        style: AppTypography.display(context, size: 20),
                      ),
                      const SizedBox(height: 12),
                      ...List.generate(ranked.length.clamp(0, 6), (i) {
                        final b = ranked[i];
                        final id = b['id'] as String;
                        final imgs =
                            (b['images'] as List<dynamic>?)?.cast<String>() ??
                                [];
                        final avg = provider.averageRatingForBusiness(id);
                        final cnt = provider.reviewCountForBusiness(id);
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 22,
                                    child: Text(
                                      '0${i + 1}',
                                      style: AppTypography.numeric(
                                        context,
                                        size: 12,
                                        weight: FontWeight.w700,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(8),
                                    child: SizedBox(
                                      width: 44,
                                      height: 44,
                                      child: SmartImage(
                                        url: imgs.isNotEmpty ? imgs.first : '',
                                        category: b['category']?.toString(),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (b['name'] ?? 'Listing').toString(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        Text(
                                          '${b['category'] ?? 'General'} · $cnt reviews',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                        Builder(builder: (_) {
                                          final cat =
                                              (b['category'] ?? '').toString();
                                          final bench = provider
                                              .categoryAverageRating(cat);
                                          if (bench <= 0 || cnt == 0) {
                                            return const SizedBox.shrink();
                                          }
                                          final diff = avg - bench;
                                          final sign = diff >= 0 ? '+' : '';
                                          return Text(
                                            'vs ${bench.toStringAsFixed(1)} $cat avg ($sign${diff.toStringAsFixed(1)})',
                                            style: AppTypography.numeric(
                                              context,
                                              size: 10.5,
                                              weight: FontWeight.w600,
                                              color: diff >= 0
                                                  ? accent
                                                  : scheme.onSurfaceVariant,
                                            ),
                                          );
                                        }),
                                      ],
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.star_rounded,
                                        size: 15,
                                        color: AppColors.ratingStar,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        cnt > 0 ? avg.toStringAsFixed(1) : '—',
                                        style: AppTypography.numeric(
                                          context,
                                          size: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            if (i < ranked.length.clamp(0, 6) - 1)
                              const Divider(),
                          ],
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _vLine(ColorScheme scheme) =>
      Container(width: 1, height: 32, color: scheme.outline);
}

class _KpiStat extends StatelessWidget {
  final String label;
  final String value;
  final bool isAlert;

  const _KpiStat({
    required this.label,
    required this.value,
    this.isAlert = false,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: AppTypography.numeric(
              context,
              size: 22,
              color: isAlert ? scheme.error : scheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
