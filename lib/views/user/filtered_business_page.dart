import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/utils/business_hours.dart';
import 'package:localbusiness/utils/distance_utils.dart';
import 'package:localbusiness/utils/map_pin_builder.dart';
import 'package:localbusiness/views/user/details_page.dart';
import 'package:localbusiness/widgets/location_provider.dart';
import 'package:localbusiness/widgets/owner_reply_card.dart';
import 'package:localbusiness/widgets/smart_image.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';
import 'user_business_card.dart';

class FilteredBusinessPage extends StatefulWidget {
  final String category;
  final bool isCustomCategory;

  const FilteredBusinessPage({
    super.key,
    required this.category,
    this.isCustomCategory = false,
  });

  @override
  State<FilteredBusinessPage> createState() => _FilteredBusinessPageState();
}

class _FilteredBusinessPageState extends State<FilteredBusinessPage> {
  static const _addisFallback = LatLng(9.0054, 38.7636);

  late String _activeCategory;
  bool _nearbyOnly = false;
  bool _openNowOnly = false;
  bool _mapView = false;
  String? _selectedArea;
  String? _selectedPriceTier;
  final Set<String> _selectedAmenities = {};
  Map<String, dynamic>? _selectedMapBusiness;
  BitmapDescriptor? _pinNormal;
  BitmapDescriptor? _pinSelected;

  @override
  void initState() {
    super.initState();
    _activeCategory = widget.isCustomCategory ? 'Other' : widget.category;
    _loadMapPins();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Provider.of<BusinessProvider>(context, listen: false).ensureLoaded();
    });
  }

  Future<void> _loadMapPins() async {
    try {
      final results = await Future.wait([
        MapPinBuilder.destinationPin(selected: false),
        MapPinBuilder.destinationPin(selected: true),
      ]);
      if (!mounted) return;
      setState(() {
        _pinNormal = results[0];
        _pinSelected = results[1];
      });
    } catch (_) {}
  }

  bool get _hasActiveRefinement =>
      _nearbyOnly ||
      _openNowOnly ||
      _selectedArea != null ||
      _selectedPriceTier != null ||
      _selectedAmenities.isNotEmpty;

  Future<void> _openMoreFiltersSheet() async {
    final scheme = Theme.of(context).colorScheme;
    final res =
        await showModalBottomSheet<({String? tier, Set<String> amenities})>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: scheme.surface,
      builder: (_) => _MoreFiltersSheet(
        initialTier: _selectedPriceTier,
        initialAmenities: _selectedAmenities,
      ),
    );
    if (res != null && mounted) {
      setState(() {
        _selectedPriceTier = res.tier;
        _selectedAmenities
          ..clear()
          ..addAll(res.amenities);
      });
    }
  }

  Widget _buildMapView(
    BuildContext context,
    List<Map<String, dynamic>> filtered,
    BusinessProvider provider,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final badgeBg = isDark ? AppColors.badgeDarkBg : AppColors.badgeLightBg;
    final badgeFg = isDark ? AppColors.badgeDarkFg : AppColors.badgeLightFg;

    final mappable = <(Map<String, dynamic>, LatLng)>[];
    for (final b in filtered) {
      final loc = b['location'] as Map<String, dynamic>?;
      final lat = (loc?['latitude'] as num?)?.toDouble();
      final lng = (loc?['longitude'] as num?)?.toDouble();
      if (lat != null && lng != null) {
        mappable.add((b, LatLng(lat, lng)));
      }
    }

    final initialTarget =
        mappable.isNotEmpty ? mappable.first.$2 : _addisFallback;
    final preview = _selectedMapBusiness != null &&
            filtered.any((b) => b['id'] == _selectedMapBusiness!['id'])
        ? _selectedMapBusiness
        : (mappable.isNotEmpty ? mappable.first.$1 : null);
    final previewId = preview?['id']?.toString();

    final markers = mappable.map((entry) {
      final (b, pos) = entry;
      final id = b['id'].toString();
      final isSel = id == previewId;
      return Marker(
        markerId: MarkerId(id),
        position: pos,
        icon: (isSel ? _pinSelected : _pinNormal) ??
            BitmapDescriptor.defaultMarker,
        anchor: const Offset(0.5, 0.92),
        infoWindow: InfoWindow(
          title: (b['name'] ?? 'Listing').toString(),
          snippet: (b['city'] ?? b['category'] ?? '').toString(),
        ),
        onTap: () => setState(() => _selectedMapBusiness = b),
      );
    }).toSet();

    return Stack(
      children: [
        Semantics(
          label:
              'Map showing ${mappable.length} $_activeCategory listings. Switch to List view for text browse.',
          child: GoogleMap(
            key: ValueKey('map-$_activeCategory-${mappable.length}'),
            initialCameraPosition: CameraPosition(
              target: initialTarget,
              zoom: mappable.length == 1 ? 14 : 12.2,
            ),
            markers: markers,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            onTap: (_) => setState(() => _selectedMapBusiness = null),
          ),
        ),
        Positioned(
          top: 12,
          left: 16,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: scheme.surface.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: scheme.outline),
            ),
            child: Text(
              '${mappable.length} on map',
              style: AppTypography.numeric(
                context,
                size: 11.5,
                color: scheme.onSurface,
              ),
            ),
          ),
        ),
        if (preview != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 16 + MediaQuery.of(context).viewPadding.bottom,
            child: Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => DetailsPage(
                      businessId: preview['id'].toString(),
                      creatorId: (preview['creatorId'] ?? '').toString(),
                    ),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 68,
                          height: 68,
                          child: SmartImage(
                            url: ((preview['images'] as List<dynamic>?) ??
                                        const [])
                                    .isNotEmpty
                                ? (preview['images'] as List<dynamic>)
                                    .first
                                    .toString()
                                : '',
                            category: preview['category']?.toString(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    (preview['name'] ?? 'Listing').toString(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                if (provider.isBusinessOwnerVerified(preview)) ...[
                                  const SizedBox(width: 4),
                                  const VerifiedBadge(size: 14),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              () {
                                final l = AppLocalizations.of(context)!;
                                final dist = (preview['distance'] as num?)?.toDouble();
                                final parts = [
                                  if ((preview['category'] ?? '').toString().isNotEmpty)
                                    preview['category'].toString(),
                                  if (preview['city'] != null &&
                                      preview['city'].toString().isNotEmpty)
                                    preview['city'].toString(),
                                  if (dist != null)
                                    DistanceUtils.compactLabel(dist, l),
                                ];
                                return parts.join(' · ');
                              }(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Builder(builder: (_) {
                                  final st = BusinessHours.evaluate(preview);
                                  if (!st.isKnown) {
                                    return const SizedBox.shrink();
                                  }
                                  return Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: st.isOpen
                                          ? badgeBg
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(5),
                                      border: Border.all(color: scheme.outline),
                                    ),
                                    child: Text(
                                      () {
                                        final l = AppLocalizations.of(context)!;
                                        if (st.isTemporarilyClosed) {
                                          return l.temporarily_closed;
                                        }
                                        return st.isOpen ? l.open_now : l.closed;
                                      }(),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: st.isOpen
                                            ? badgeFg
                                            : scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  );
                                }),
                                const Spacer(),
                                Builder(builder: (_) {
                                  final id = preview['id'].toString();
                                  final cnt =
                                      provider.reviewCountForBusiness(id);
                                  if (cnt == 0) return const SizedBox.shrink();
                                  final avg =
                                      provider.averageRatingForBusiness(id);
                                  return Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.star_rounded,
                                        size: 14,
                                        color: AppColors.ratingStar,
                                      ),
                                      const SizedBox(width: 3),
                                      Text(
                                        avg.toStringAsFixed(1),
                                        style: AppTypography.numeric(
                                          context,
                                          size: 12,
                                        ),
                                      ),
                                    ],
                                  );
                                }),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final localization = AppLocalizations.of(context)!;
    final provider = Provider.of<BusinessProvider>(context);
    final locationProvider = Provider.of<LocationProvider>(context);

    final allCategories = [
      ...BusinessProvider.predefinedCategories,
      'Other',
    ];

    final filtered = provider.filterByCategory(
      _activeCategory,
      isCustomCategory: _activeCategory == 'Other',
      userPosition: locationProvider.currentPosition,
      maxDistanceMeters:
          _nearbyOnly && locationProvider.currentPosition != null
              ? 10000.0
              : null,
      area: _selectedArea,
      openNowOnly: _openNowOnly,
      priceTier: _selectedPriceTier,
      requiredAmenities: _selectedAmenities,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(_activeCategory),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                tapTargetSize: MaterialTapTargetSize.padded,
                padding: const EdgeInsets.symmetric(horizontal: 10),
              ),
              segments: [
                ButtonSegment(
                  value: false,
                  icon: const Icon(Icons.view_agenda_outlined, size: 16),
                  tooltip: localization.list_view,
                ),
                ButtonSegment(
                  value: true,
                  icon: const Icon(Icons.map_outlined, size: 16),
                  tooltip: localization.map_view,
                ),
              ],
              selected: {_mapView},
              onSelectionChanged: (s) => setState(() => _mapView = s.first),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: scheme.outline),
        ),
      ),
      body: Column(
        children: [
          // Category, Quick Filters & Addis Sub-City Strip
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            decoration: BoxDecoration(
              color: scheme.surface,
              border: Border(bottom: BorderSide(color: scheme.outline)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    scrollbars: false,
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: allCategories.map((cat) {
                        final selected = cat == _activeCategory;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(cat),
                            selected: selected,
                            onSelected: (_) {
                              setState(() {
                                _activeCategory = cat;
                                _selectedMapBusiness = null;
                              });
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: ScrollConfiguration(
                        behavior: ScrollConfiguration.of(context)
                            .copyWith(scrollbars: false),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              FilterChip(
                                avatar: const Icon(
                                  Icons.schedule_rounded,
                                  size: 15,
                                ),
                                label: const Text('Open now'),
                                selected: _openNowOnly,
                                onSelected: (selected) =>
                                    setState(() => _openNowOnly = selected),
                              ),
                              const SizedBox(width: 8),
                              FilterChip(
                                avatar: const Icon(
                                  Icons.near_me_outlined,
                                  size: 15,
                                ),
                                label: const Text('Within 10 km'),
                                selected: _nearbyOnly,
                                onSelected: (selected) async {
                                  if (selected &&
                                      locationProvider.currentPosition ==
                                          null) {
                                    await locationProvider.tryFetchLocation();
                                    if (!context.mounted) return;
                                    if (locationProvider.currentPosition ==
                                        null) {
                                      Sonner.warning(
                                        context,
                                        'Location required',
                                        description:
                                            'Enable GPS to filter by nearby distance.',
                                      );
                                      return;
                                    }
                                  }
                                  setState(() => _nearbyOnly = selected);
                                },
                              ),
                              const SizedBox(width: 8),
                              PopupMenuButton<String?>(
                                tooltip: 'Filter by Addis area',
                                initialValue: _selectedArea,
                                onSelected: (area) =>
                                    setState(() => _selectedArea = area),
                                itemBuilder: (_) => [
                                  const PopupMenuItem(
                                    value: null,
                                    child: Text('All Areas'),
                                  ),
                                  ...BusinessProvider.addisSubCities.map(
                                    (area) => PopupMenuItem(
                                      value: area,
                                      child: Text(area),
                                    ),
                                  ),
                                ],
                                child: Container(
                                  height: 36,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _selectedArea != null
                                        ? scheme.primaryContainer
                                        : scheme.surfaceContainerHighest
                                            .withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: _selectedArea != null
                                          ? AppColors.accentOf(context)
                                          : scheme.outline,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.location_on_outlined,
                                        size: 14.5,
                                        color: _selectedArea != null
                                            ? AppColors.accentOf(context)
                                            : scheme.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        _selectedArea ?? 'Addis Area',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: _selectedArea != null
                                              ? AppColors.accentOf(context)
                                              : scheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 16,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilterChip(
                                avatar: const Icon(Icons.tune_rounded, size: 15),
                                label: Text(
                                  (_selectedPriceTier != null ||
                                          _selectedAmenities.isNotEmpty)
                                      ? 'Filters (${(_selectedPriceTier != null ? 1 : 0) + _selectedAmenities.length})'
                                      : 'Filters',
                                ),
                                selected: _selectedPriceTier != null ||
                                    _selectedAmenities.isNotEmpty,
                                onSelected: (_) => _openMoreFiltersSheet(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${filtered.length}',
                      style: AppTypography.numeric(
                        context,
                        size: 13,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          Expanded(
            child: _mapView
                ? _buildMapView(context, filtered, provider)
                : RefreshIndicator(
                    color: scheme.primary,
                    onRefresh: () => provider.ensureLoaded(forceRefresh: true),
                    child: provider.isLoadingBusinesses &&
                            provider.businesses.isEmpty
                        ? Center(
                            child: CircularProgressIndicator(
                              color: scheme.primary,
                            ),
                          )
                        : filtered.isEmpty
                            ? ListView(
                                padding: const EdgeInsets.all(28),
                                children: [
                                  const SizedBox(height: 64),
                                  Center(
                                    child: Icon(
                                      Icons.storefront_outlined,
                                      size: 48,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    localization.no_business,
                                    textAlign: TextAlign.center,
                                    style: AppTypography.display(
                                      context,
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    _hasActiveRefinement
                                        ? 'No $_activeCategory listings match your current filters.'
                                        : 'No $_activeCategory listings found yet.',
                                    textAlign: TextAlign.center,
                                    style: textTheme.bodyMedium?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  if (_hasActiveRefinement) ...[
                                    const SizedBox(height: 16),
                                    Center(
                                      child: OutlinedButton(
                                        onPressed: () => setState(() {
                                          _nearbyOnly = false;
                                          _openNowOnly = false;
                                          _selectedArea = null;
                                          _selectedPriceTier = null;
                                          _selectedAmenities.clear();
                                        }),
                                        child: const Text('Clear Filters'),
                                      ),
                                    ),
                                  ],
                                ],
                              )
                            : ListView.separated(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 16, 16, 32),
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 14),
                                itemBuilder: (_, index) {
                                  final business = filtered[index];
                                  return UserBusinessCard(
                                    key: ValueKey('cat-${business['id']}'),
                                    businessData: business,
                                    distance: (business['distance'] as num?)
                                        ?.toDouble(),
                                  );
                                },
                              ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _MoreFiltersSheet extends StatefulWidget {
  final String? initialTier;
  final Set<String> initialAmenities;

  const _MoreFiltersSheet({
    required this.initialTier,
    required this.initialAmenities,
  });

  @override
  State<_MoreFiltersSheet> createState() => _MoreFiltersSheetState();
}

class _MoreFiltersSheetState extends State<_MoreFiltersSheet> {
  String? _tier;
  late Set<String> _amenities;

  @override
  void initState() {
    super.initState();
    _tier = widget.initialTier;
    _amenities = {...widget.initialAmenities};
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        20 + MediaQuery.of(context).viewPadding.bottom,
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
            'Refine Listings',
            style: AppTypography.display(context, size: 22),
          ),
          const SizedBox(height: 16),
          Text(
            'BUDGET TIER (ETB)',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: BusinessProvider.priceTiers.map((t) {
              return ChoiceChip(
                label: Text(t),
                selected: _tier == t,
                onSelected: (v) => setState(() => _tier = v ? t : null),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          Text(
            'PAYMENTS & AMENITIES',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: BusinessProvider.amenityOptions.map((a) {
              return FilterChip(
                label: Text(a),
                selected: _amenities.contains(a),
                onSelected: (v) => setState(() {
                  if (v) {
                    _amenities.add(a);
                  } else {
                    _amenities.remove(a);
                  }
                }),
              );
            }).toList(),
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => setState(() {
                      _tier = null;
                      _amenities.clear();
                    }),
                    child: const Text('Reset'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 48,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(
                      context,
                      (tier: _tier, amenities: _amenities),
                    ),
                    child: const Text('Apply Filters'),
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
