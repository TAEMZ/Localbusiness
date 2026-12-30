import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/services/addis_seed_service.dart';
import 'package:localbusiness/services/notification_service.dart';
import 'package:localbusiness/services/phone_verification_service.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/utils/business_hours.dart';
import 'package:localbusiness/widgets/brand_mark.dart';
import 'package:localbusiness/widgets/notifications_sheet.dart';
import 'package:localbusiness/widgets/owner_reply_card.dart';
import 'package:localbusiness/widgets/phone_verification_modal.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:provider/provider.dart';
import '../shared/drawer.dart';
import 'business_card.dart';
import 'business_detail_page.dart';
import 'business_form.dart';
import 'owner_analytics_page.dart';
import 'owner_inquiries_page.dart';
import 'owner_offers_page.dart';
import 'owner_reviews_page.dart';

class OwnerDashboard extends StatefulWidget {
  const OwnerDashboard({super.key});

  @override
  State<OwnerDashboard> createState() => _OwnerDashboardState();
}

class _OwnerDashboardState extends State<OwnerDashboard> {
  int _currentIndex = 0;
  bool _isSeeding = false;
  final User? _user = FirebaseAuth.instance.currentUser;
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'All'; // All, Open now, Closed, Temp Closed
  String _categoryFilter = 'All';
  String _sortMode = 'Newest'; // Newest, Top Rated, Most Views

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  bool get _canSeedAddis =>
      (_user?.email ?? '').toLowerCase() == AddisSeedService.targetOwnerEmail;

  Future<void> _seedAddisData() async {
    final confirmed = await Sonner.confirm(
      context,
      title: 'Load Addis Ababa Listings',
      message:
          'Adds 8 authentic Addis Ababa businesses (with real photography & 6 months of review history) and repairs any dummy images on your existing listings.',
      confirmLabel: 'Load Listings',
    );
    if (!confirmed || !mounted) return;
    setState(() => _isSeeding = true);
    final provider = Provider.of<BusinessProvider>(context, listen: false);
    try {
      final count = await AddisSeedService.seedAddisBusinessesForCurrentOwner();
      await provider.ensureLoaded(forceRefresh: true);
      if (!mounted) return;
      Sonner.success(
        context,
        count > 0 ? 'Added $count Addis listings' : 'Existing images refreshed',
        description: 'Your directory and analytics charts are updated.',
      );
    } catch (e) {
      if (!mounted) return;
      Sonner.error(context, 'Failed to seed listings', description: '$e');
    } finally {
      if (mounted) setState(() => _isSeeding = false);
    }
  }

  @override
  void initState() {
    super.initState();
    if (_user != null) {
      NotificationService.startListening(_user.uid, isOwner: true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      Provider.of<BusinessProvider>(context, listen: false).ensureLoaded();
      await _ensureOwnerPhoneVerified();
    });
  }

  Future<void> _ensureOwnerPhoneVerified() async {
    final user = _user;
    if (user == null) return;
    final verified = await PhoneVerificationService.isUserPhoneVerified(user.uid);
    if (!mounted || verified) return;
    await PhoneVerificationModal.show(context, mandatory: true);
  }

  Future<void> _openAddBusiness() async {
    final user = _user;
    if (user != null) {
      final verified =
          await PhoneVerificationService.isUserPhoneVerified(user.uid);
      if (!mounted) return;
      if (!verified) {
        final ok = await PhoneVerificationModal.show(context, mandatory: true);
        if (!ok || !mounted) return;
      }
    }
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const BusinessForm()),
    );
  }

  Widget _listingsPage() {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final accent = AppColors.accentOf(context);
    final provider = Provider.of<BusinessProvider>(context);
    final allBusinesses = _user != null
        ? provider.businessesForOwner(_user.uid)
        : <Map<String, dynamic>>[];

    final categories = <String>{'All'};
    for (final b in allBusinesses) {
      final c = (b['category'] ?? '').toString().trim();
      if (c.isNotEmpty) categories.add(c);
    }

    final query = _searchQuery.trim().toLowerCase();
    final businesses = allBusinesses.where((b) {
      if (query.isNotEmpty) {
        final hay = [
          b['name'],
          b['city'],
          b['landmark'],
          b['category'],
        ].map((e) => (e ?? '').toString().toLowerCase()).join(' ');
        if (!hay.contains(query)) return false;
      }
      if (_categoryFilter != 'All') {
        final cat = (b['category'] ?? '').toString().trim();
        if (cat.toLowerCase() != _categoryFilter.toLowerCase()) return false;
      }
      if (_statusFilter != 'All') {
        final status = BusinessHours.evaluate(b);
        if (_statusFilter == 'Temp Closed' && !status.isTemporarilyClosed) {
          return false;
        }
        if (_statusFilter == 'Open now' &&
            (!status.isKnown || !status.isOpen)) {
          return false;
        }
        if (_statusFilter == 'Closed' &&
            (!status.isKnown || status.isOpen || status.isTemporarilyClosed)) {
          return false;
        }
      }
      return true;
    }).toList();

    if (_sortMode == 'Top Rated') {
      businesses.sort(
        (a, b) => provider
            .averageRatingForBusiness(b['id'].toString())
            .compareTo(provider.averageRatingForBusiness(a['id'].toString())),
      );
    } else if (_sortMode == 'Most Views') {
      businesses.sort(
        (a, b) => ((b['viewCount'] as num?)?.toInt() ?? 0)
            .compareTo((a['viewCount'] as num?)?.toInt() ?? 0),
      );
    }

    final hasFilter = query.isNotEmpty ||
        _statusFilter != 'All' ||
        _categoryFilter != 'All';

    // Compute compact owner stats from all owned listings
    var totalReviews = 0;
    var ratingSum = 0.0;
    for (final b in allBusinesses) {
      final id = b['id'] as String;
      final revs = provider.reviewsForBusiness(id);
      totalReviews += revs.length;
      for (final r in revs) {
        ratingSum += (r['rating'] as num?)?.toDouble() ?? 0.0;
      }
    }
    final avgRating = totalReviews > 0 ? ratingSum / totalReviews : 0.0;

    if (provider.isLoadingBusinesses && allBusinesses.isEmpty) {
      return Center(child: CircularProgressIndicator(color: scheme.primary));
    }

    if (allBusinesses.isEmpty) {
      return RefreshIndicator(
        color: scheme.primary,
        onRefresh: () => provider.ensureLoaded(forceRefresh: true),
        child: ListView(
          padding: const EdgeInsets.all(28),
          children: [
            const SizedBox(height: 80),
            Center(
              child: Icon(
                Icons.storefront_outlined,
                size: 52,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No businesses yet',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Publish your first listing so customers can discover, review, and contact you.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 22),
            Center(
              child: ElevatedButton.icon(
                onPressed: _openAddBusiness,
                icon: const Icon(Icons.add_rounded, size: 20),
                label: const Text('Add Business'),
              ),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: scheme.primary,
      onRefresh: () => provider.ensureLoaded(forceRefresh: true),
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        itemCount: businesses.length + 1,
        separatorBuilder: (_, index) =>
            SizedBox(height: index == 0 ? 16 : 14),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        _QuickStat(
                          label: 'Listings',
                          value: '${allBusinesses.length}',
                        ),
                        const _StatDivider(),
                        _QuickStat(label: 'Reviews', value: '$totalReviews'),
                        const _StatDivider(),
                        _QuickStat(
                          label: 'Avg Rating',
                          value: totalReviews > 0
                              ? avgRating.toStringAsFixed(1)
                              : 'N/A',
                        ),
                      ],
                    ),
                  ),
                ),
                if (_canSeedAddis && allBusinesses.length < 8) ...[
                  const SizedBox(height: 12),
                  Card(
                    margin: EdgeInsets.zero,
                    color: scheme.primaryContainer.withValues(alpha: 0.7),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Icon(
                            Icons.location_city_rounded,
                            color: AppColors.accentOf(context),
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Addis Ababa Listings',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                Text(
                                  'Load real businesses, photos & trend data.',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            height: 38,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 38),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                              ),
                              onPressed: _isSeeding ? null : _seedAddisData,
                              child: Text(_isSeeding ? '...' : 'Load'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                // Compact open-canvas search & filter bar
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _searchQuery = v),
                  decoration: InputDecoration(
                    hintText: 'Filter by name, city, or landmark',
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      size: 19,
                      color: scheme.onSurfaceVariant,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear search',
                            icon: const Icon(Icons.close_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                    filled: false,
                    fillColor: Colors.transparent,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    enabledBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: scheme.outline),
                    ),
                    focusedBorder: UnderlineInputBorder(
                      borderSide: BorderSide(color: accent, width: 1.6),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(scrollbars: false),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ...['All', 'Open now', 'Closed', 'Temp Closed']
                            .map((st) {
                          final sel = _statusFilter == st;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(st),
                              selected: sel,
                              onSelected: (_) =>
                                  setState(() => _statusFilter = st),
                            ),
                          );
                        }),
                        if (categories.length > 2) ...[
                          const SizedBox(width: 4),
                          ...categories
                              .where((c) => c != 'All')
                              .map((cat) {
                            final sel = _categoryFilter == cat;
                            return Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(cat),
                                selected: sel,
                                onSelected: (v) => setState(
                                  () => _categoryFilter = v ? cat : 'All',
                                ),
                              ),
                            );
                          }),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      hasFilter
                          ? 'Showing ${businesses.length} of ${allBusinesses.length}'
                          : '${allBusinesses.length} listings',
                      style: textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (hasFilter) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          minimumSize: const Size(0, 30),
                        ),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() {
                            _searchQuery = '';
                            _statusFilter = 'All';
                            _categoryFilter = 'All';
                          });
                        },
                        child: const Text('Clear'),
                      ),
                    ],
                    const Spacer(),
                    DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _sortMode,
                        isDense: true,
                        style: textTheme.bodySmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w600,
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'Newest',
                            child: Text('Newest'),
                          ),
                          DropdownMenuItem(
                            value: 'Top Rated',
                            child: Text('Top Rated'),
                          ),
                          DropdownMenuItem(
                            value: 'Most Views',
                            child: Text('Most Views'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _sortMode = v);
                        },
                      ),
                    ),
                  ],
                ),
                if (businesses.isEmpty) ...[
                  const SizedBox(height: 36),
                  Center(
                    child: Text(
                      'No listings match your current filter.',
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ],
            );
          }
          final business = businesses[index - 1];
          return BusinessCard(
            key: ValueKey('owner-${business['id']}'),
            businessData: business,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => BusinessDetailPage(business: business),
                ),
              );
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final localization = AppLocalizations.of(context)!;

    final pages = [
      _listingsPage(),
      if (_user != null)
        OwnerReviewsPage(creatorId: _user.uid)
      else
        const SizedBox.shrink(),
      if (_user != null)
        OwnerOffersPage(creatorId: _user.uid)
      else
        const SizedBox.shrink(),
      const OwnerAnalyticsPage(),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 4,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BrandMark(size: 24),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                switch (_currentIndex) {
                  1 => localization.review,
                  2 => localization.offers,
                  3 => localization.analytics,
                  _ => localization.owner_dashboard,
                },
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_user != null &&
                Provider.of<BusinessProvider>(context).isUserVerified(_user.uid)) ...[
              const SizedBox(width: 6),
              const VerifiedBadge(size: 17),
            ],
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: scheme.outline),
        ),
        actions: [
          if (_user != null)
            IconButton(
              tooltip: localization.inquiries,
              icon: const Icon(Icons.event_note_outlined),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => OwnerInquiriesPage(creatorId: _user.uid),
                ),
              ),
            ),
          const NotificationsBellButton(),
          const SizedBox(width: 4),
        ],
      ),
      drawer: SharedDrawer(
        email: _user?.email ?? 'Owner Account',
        role: 'Owner',
        onLogout: () async {
          NotificationService.stopListening();
          try {
            await GoogleSignIn().signOut();
          } catch (_) {}
          await FirebaseAuth.instance.signOut();
          if (!context.mounted) return;
          Navigator.pushReplacementNamed(context, '/welcome_page');
        },
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton.extended(
              onPressed: _openAddBusiness,
              backgroundColor: scheme.primary,
              foregroundColor: scheme.onPrimary,
              elevation: 2,
              icon: const Icon(Icons.add_rounded),
              label: Text(
                localization.add_business,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            )
          : (_currentIndex == 2 && _user != null)
              ? FloatingActionButton.extended(
                  onPressed: () {
                    final businesses = Provider.of<BusinessProvider>(
                      context,
                      listen: false,
                    ).businessesForOwner(_user.uid);
                    OwnerOffersPage.openOfferEditor(
                      context,
                      creatorId: _user.uid,
                      businesses: businesses,
                    );
                  },
                  backgroundColor: scheme.primary,
                  foregroundColor: scheme.onPrimary,
                  elevation: 2,
                  icon: const Icon(Icons.add_rounded),
                  label: Text(
                    localization.new_offer,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                )
              : null,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          border: Border(top: BorderSide(color: scheme.outline)),
        ),
        child: SafeArea(
          top: false,
          child: NavigationBar(
            height: 64,
            elevation: 0,
            backgroundColor: scheme.surface,
            indicatorColor: scheme.primaryContainer,
            selectedIndex: _currentIndex,
            onDestinationSelected: (index) {
              HapticFeedback.selectionClick();
              setState(() => _currentIndex = index);
            },
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: [
              NavigationDestination(
                icon: const Icon(Icons.storefront_outlined),
                selectedIcon:
                    Icon(Icons.storefront_rounded, color: scheme.primary),
                label: localization.home,
              ),
              NavigationDestination(
                icon: const Icon(Icons.reviews_outlined),
                selectedIcon: Icon(Icons.reviews_rounded, color: scheme.primary),
                label: localization.review,
              ),
              NavigationDestination(
                icon: const Icon(Icons.local_offer_outlined),
                selectedIcon:
                    Icon(Icons.local_offer_rounded, color: scheme.primary),
                label: localization.offers,
              ),
              NavigationDestination(
                icon: const Icon(Icons.insights_outlined),
                selectedIcon:
                    Icon(Icons.insights_rounded, color: scheme.primary),
                label: localization.analytics,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickStat extends StatelessWidget {
  final String label;
  final String value;
  const _QuickStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatDivider extends StatelessWidget {
  const _StatDivider();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 30,
      color: Theme.of(context).colorScheme.outline,
    );
  }
}
