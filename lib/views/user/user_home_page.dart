import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/services/notification_service.dart';
import 'package:localbusiness/views/auth/auth_modal.dart';
import 'package:localbusiness/views/user/home_content_page.dart';
import 'package:localbusiness/views/user/listings_feed_page.dart';
import 'package:localbusiness/views/user/recommendation_page.dart';
import 'package:localbusiness/widgets/brand_mark.dart';
import 'package:localbusiness/widgets/notifications_sheet.dart';
import 'package:localbusiness/widgets/saved_lists_sheet.dart';
import 'package:provider/provider.dart';
import '../shared/drawer.dart';
import 'bookmarks_page.dart';
import 'favorites_page.dart';
import 'your_reviews_page.dart';

class UserHomePage extends StatefulWidget {
  final bool isGuest;
  final String businessId;

  const UserHomePage({
    super.key,
    this.isGuest = false,
    required this.businessId,
  });

  @override
  State<UserHomePage> createState() => _UserHomePageState();
}

class _UserHomePageState extends State<UserHomePage> {
  int _currentIndex = 0;
  User? _currentUser;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;
    if (_currentUser != null && !widget.isGuest) {
      NotificationService.startListening(_currentUser!.uid);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Provider.of<BusinessProvider>(context, listen: false).ensureLoaded();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showAuthModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AuthModal(role: 'user', isBottomSheet: true),
    );
  }

  void _onItemTapped(int index) {
    HapticFeedback.selectionClick();
    if (widget.isGuest && (index == 2 || index == 3)) {
      _showAuthModal(context);
      return;
    }
    setState(() => _currentIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final localization = AppLocalizations.of(context)!;
    final email = _currentUser?.email ?? 'Guest Account';
    final role = widget.isGuest ? 'Guest' : 'Customer';
    final isFeed = _currentIndex == 1;

    final pages = [
      HomeContentPage(
        searchController: _searchController,
        businessId: widget.businessId,
        onOpenFeed: () => setState(() => _currentIndex = 1),
      ),
      ListingsFeedPage(isGuest: widget.isGuest),
      const FavoritesPage(),
      const BookmarksPage(),
    ];

    return Scaffold(
      extendBodyBehindAppBar: isFeed,
      appBar: isFeed
          ? null
          : AppBar(
              titleSpacing: 4,
              title: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandMark(size: 24),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      switch (_currentIndex) {
                        2 => localization.favorites,
                        3 => localization.bookmarks,
                        _ => localization.discover,
                      },
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Divider(height: 1, color: scheme.outline),
              ),
              actions: [
                const NotificationsBellButton(),
                IconButton(
                  tooltip: localization.saved_lists,
                  icon: const Icon(Icons.folder_outlined),
                  onPressed: () {
                    if (widget.isGuest) {
                      _showAuthModal(context);
                    } else {
                      SavedListsSheet.show(context);
                    }
                  },
                ),
                IconButton(
                  tooltip: 'AI Recommendations',
                  icon: Icon(
                    Icons.auto_awesome_outlined,
                    color: scheme.primary,
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => RecommendationPage(
                          searchController: _searchController,
                          onCardClicked: (businessName) {
                            setState(
                              () => _searchController.text = businessName,
                            );
                          },
                        ),
                      ),
                    );
                  },
                ),
                IconButton(
                  tooltip: 'My Reviews',
                  icon: const Icon(Icons.rate_review_outlined),
                  onPressed: () {
                    if (widget.isGuest) {
                      _showAuthModal(context);
                    } else {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const MyReviews()),
                      );
                    }
                  },
                ),
                const SizedBox(width: 4),
              ],
            ),
      drawer: SharedDrawer(
        email: email,
        role: role,
        onLogout: () async {
          NotificationService.stopListening();
          if (!widget.isGuest) {
            try {
              await GoogleSignIn().signOut();
            } catch (_) {}
            await FirebaseAuth.instance.signOut();
            if (!context.mounted) return;
            Navigator.pushReplacementNamed(context, '/welcome_page');
          }
        },
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: pages,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: isFeed ? const Color(0xFF0E0E0D) : scheme.surface,
          border: Border(
            top: BorderSide(
              color: isFeed ? const Color(0xFF2C2A26) : scheme.outline,
            ),
          ),
        ),
        child: SafeArea(
          top: false,
          child: NavigationBar(
            height: 64,
            elevation: 0,
            backgroundColor:
                isFeed ? const Color(0xFF0E0E0D) : scheme.surface,
            indicatorColor: isFeed
                ? const Color(0xFF2A2018)
                : scheme.primaryContainer,
            selectedIndex: _currentIndex,
            onDestinationSelected: _onItemTapped,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            destinations: [
              NavigationDestination(
                icon: Icon(
                  Icons.explore_outlined,
                  color: isFeed ? const Color(0xFFA8A29E) : null,
                ),
                selectedIcon:
                    Icon(Icons.explore_rounded, color: scheme.primary),
                label: localization.home,
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.play_circle_outline_rounded,
                  color: isFeed ? const Color(0xFFA8A29E) : null,
                ),
                selectedIcon: const Icon(
                  Icons.play_circle_rounded,
                  color: Color(0xFFD4955F),
                ),
                label: localization.listings,
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.favorite_outline_rounded,
                  color: isFeed ? const Color(0xFFA8A29E) : null,
                ),
                selectedIcon:
                    Icon(Icons.favorite_rounded, color: scheme.primary),
                label: localization.favorites,
              ),
              NavigationDestination(
                icon: Icon(
                  Icons.bookmark_outline_rounded,
                  color: isFeed ? const Color(0xFFA8A29E) : null,
                ),
                selectedIcon:
                    Icon(Icons.bookmark_rounded, color: scheme.primary),
                label: localization.bookmarks,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
