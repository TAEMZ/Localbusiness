import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/providers/business_provider.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/views/auth/welcome_page.dart';
import 'package:localbusiness/views/shared/terms_of_service.dart';
import 'package:localbusiness/widgets/app_preferences_provider.dart';
import 'package:localbusiness/widgets/brand_mark.dart';
import 'package:localbusiness/widgets/locale_provider.dart';
import 'package:localbusiness/widgets/owner_reply_card.dart';
import 'package:localbusiness/widgets/phone_verification_modal.dart';
import 'package:localbusiness/widgets/sonner_toast.dart';
import 'package:localbusiness/widgets/theme_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SharedDrawer extends StatelessWidget {
  final String email;
  final String role;
  final VoidCallback onLogout;

  const SharedDrawer({
    super.key,
    required this.email,
    required this.role,
    required this.onLogout,
  });

  String _initialsFromEmail(String email) {
    final clean = email.trim();
    if (clean.isEmpty) return 'U';
    final namePart = clean.split('@').first;
    final parts = namePart
        .split(RegExp(r'[._\-\s]+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return namePart.substring(0, namePart.length >= 2 ? 2 : 1).toUpperCase();
  }

  String _languageName(String code) {
    switch (code) {
      case 'am':
        return 'አማርኛ';
      case 'fr':
        return 'ትግርኛ';
      case 'es':
        return 'ወላይትኛ';
      case 'nl':
        return 'ኦሮምኛ';
      default:
        return 'English';
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final localization = AppLocalizations.of(context)!;
    final localeProvider = Provider.of<LocaleProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final bizProvider = Provider.of<BusinessProvider>(context);
    final uid = FirebaseAuth.instance.currentUser?.uid;
    final isPhoneVerified = bizProvider.isUserVerified(uid);

    final accent = AppColors.accentOf(context);

    return Drawer(
      width: 304,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Editorial Wordmark + Account Header
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const BrandWordmark(markSize: 22, fontSize: 16),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: scheme.surfaceContainerHighest,
                          border: Border.all(color: scheme.outline),
                        ),
                        child: Text(
                          _initialsFromEmail(email),
                          style: AppTypography.display(
                            context,
                            size: 16,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    email,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodyMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: scheme.onSurface,
                                    ),
                                  ),
                                ),
                                if (isPhoneVerified) ...[
                                  const SizedBox(width: 5),
                                  const VerifiedBadge(size: 15),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              role.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 1.2,
                                color: accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: scheme.outline),

            // Open-canvas hairline-divided navigation
            Expanded(
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  scrollbars: false,
                ),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
                  children: [
                    Text(
                      'APPEARANCE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _ThemeOption(
                          icon: Icons.light_mode_outlined,
                          label: localization.light_theme,
                          selected: !themeProvider.isDarkTheme,
                          onTap: () {
                            if (themeProvider.isDarkTheme) {
                              themeProvider.toggleTheme();
                            }
                          },
                        ),
                        const SizedBox(width: 18),
                        _ThemeOption(
                          icon: Icons.dark_mode_outlined,
                          label: localization.dark_theme,
                          selected: themeProvider.isDarkTheme,
                          onTap: () {
                            if (!themeProvider.isDarkTheme) {
                              themeProvider.toggleTheme();
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Divider(height: 1, color: scheme.outline),
                    const SizedBox(height: 16),
                    Text(
                      'ACCOUNT & APP',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (uid != null &&
                        !isPhoneVerified &&
                        role.toLowerCase() != 'admin' &&
                        role.toLowerCase() != 'guest')
                      _NavRow(
                        icon: Icons.verified_outlined,
                        label: 'Verify Phone (+251)',
                        onTap: () => PhoneVerificationModal.show(
                          context,
                          mandatory: role.toLowerCase() == 'owner',
                        ),
                      ),
                    _NavRow(
                      icon: Icons.language_rounded,
                      label: localization.drawer_language,
                      trailingText:
                          _languageName(localeProvider.locale.languageCode),
                      onTap: () {
                        showModalBottomSheet(
                          context: context,
                          useSafeArea: true,
                          builder: (_) =>
                              LanguagePicker(localeProvider: localeProvider),
                        );
                      },
                    ),
                    _NavRow(
                      icon: Icons.tune_rounded,
                      label: localization.settings,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const _AppSettingsPage(),
                          ),
                        );
                      },
                    ),
                    _NavRow(
                      icon: Icons.description_outlined,
                      label: localization.terms_of_service,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const TermsOfServicePage(),
                          ),
                        );
                      },
                    ),
                    _NavRow(
                      icon: Icons.info_outline_rounded,
                      label: localization.about,
                      onTap: () => _openAboutPage(context),
                    ),
                  ],
                ),
              ),
            ),

            // Understated monochrome footer Sign Out + version
            Container(
              padding: const EdgeInsets.fromLTRB(22, 10, 22, 14),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: scheme.outline)),
              ),
              child: Row(
                children: [
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: scheme.onSurfaceVariant,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 10,
                      ),
                      minimumSize: const Size(48, 44),
                    ),
                    icon: Icon(
                      Icons.logout_rounded,
                      size: 17,
                      color: scheme.onSurfaceVariant,
                    ),
                    label: Text(
                      localization.logout,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                      ),
                    ),
                    onPressed: () async {
                      final provider = Provider.of<BusinessProvider>(
                        context,
                        listen: false,
                      );
                      try {
                        await GoogleSignIn().signOut();
                      } catch (_) {}
                      await FirebaseAuth.instance.signOut();
                      provider.clearSessionData();
                      if (!context.mounted) return;
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const WelcomePage(),
                        ),
                        (route) => false,
                      );
                      onLogout();
                    },
                  ),
                  const Spacer(),
                  Text(
                    'v1.0.0',
                    style: AppTypography.numeric(
                      context,
                      size: 11,
                      weight: FontWeight.w500,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openAboutPage(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    const features = [
      (
        Icons.explore_outlined,
        'Local Discovery',
        'Browse verified cafes, restaurants, boutiques, fitness clubs, and services by category or proximity.',
      ),
      (
        Icons.map_outlined,
        'Maps & Directions',
        'Preview business pins on interactive maps and launch turn-by-turn directions from your location.',
      ),
      (
        Icons.chat_bubble_outline_rounded,
        'Community Reviews',
        'Share rated feedback, highlight standout experiences, and compare verified ratings before visiting.',
      ),
      (
        Icons.bookmark_border_rounded,
        'Favorites & Bookmarks',
        'Organize trusted places and upcoming visits with instant offline-cached access.',
      ),
      (
        Icons.show_chart_rounded,
        'Owner Management & Analytics',
        'Publish listings, filter reviews by venue, and track rating trends and monthly review volume.',
      ),
      (
        Icons.translate_rounded,
        'Multilingual & Adaptive Themes',
        'Full light and dark mode support with localized languages tailored for Ethiopia.',
      ),
    ];

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(
            title: const Text('About Addis Guide'),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(height: 1, color: scheme.outline),
            ),
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(
              20,
              24,
              20,
              32 + MediaQuery.of(context).viewPadding.bottom,
            ),
            children: [
              const BrandWordmark(markSize: 36, fontSize: 23),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: scheme.outline),
                    ),
                    child: Text(
                      'VERSION 1.0.0',
                      style: AppTypography.numeric(
                        context,
                        size: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    'Local Business Directory',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Text(
                    'Addis Guide connects residents and visitors with local businesses, community reviews, and interactive maps, while giving owners a clear workspace to manage listings and track customer feedback.',
                    style: textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.55,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'KEY FEATURES',
                style: textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                ),
              ),
              const SizedBox(height: 10),
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: List.generate(features.length, (i) {
                    final (icon, title, description) = features[i];
                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 2),
                                child: Icon(
                                  icon,
                                  size: 20,
                                  color: AppColors.accentOf(context),
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: textTheme.bodyMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      description,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        height: 1.45,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (i < features.length - 1)
                          const Divider(height: 1, indent: 50),
                      ],
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeOption({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = AppColors.accentOf(context);
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.only(bottom: 7),
        decoration: BoxDecoration(
          border: Border(
            bottom: BorderSide(
              color: selected ? accent : Colors.transparent,
              width: 2,
            ),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? accent : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? trailingText;
  final VoidCallback onTap;

  const _NavRow({
    required this.icon,
    required this.label,
    this.trailingText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Icon(icon, size: 19, color: scheme.onSurfaceVariant),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurface,
                ),
              ),
            ),
            if (trailingText != null) ...[
              Text(
                trailingText!,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 4),
            ],
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _AppSettingsPage extends StatefulWidget {
  const _AppSettingsPage();

  @override
  State<_AppSettingsPage> createState() => _AppSettingsPageState();
}

class _AppSettingsPageState extends State<_AppSettingsPage> {
  bool _notificationsEnabled = false;
  bool _locationEnabled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final notif = await Permission.notification.isGranted;
    final loc = await Geolocator.checkPermission();
    if (!mounted) return;
    setState(() {
      _notificationsEnabled =
          notif && (prefs.getBool('isNotificationEnabled') ?? true);
      _locationEnabled = loc == LocationPermission.always ||
          loc == LocationPermission.whileInUse;
    });
  }

  Future<void> _toggleNotifications(bool enable) async {
    final prefs = await SharedPreferences.getInstance();
    if (enable) {
      final status = await Permission.notification.request();
      if (status.isGranted) {
        const settings = InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        );
        await FlutterLocalNotificationsPlugin().initialize(settings);
      } else if (status.isPermanentlyDenied) {
        await openAppSettings();
      }
      if (!mounted) return;
      setState(() => _notificationsEnabled = status.isGranted);
      await prefs.setBool('isNotificationEnabled', status.isGranted);
    } else {
      await openAppSettings();
      if (!mounted) return;
      await _load();
    }
  }

  Future<void> _toggleLocation(bool enable) async {
    if (enable) {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      } else if (perm == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
      }
      if (!mounted) return;
      setState(
        () => _locationEnabled = perm == LocationPermission.always ||
            perm == LocationPermission.whileInUse,
      );
    } else {
      await Geolocator.openAppSettings();
      if (!mounted) return;
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final localization = AppLocalizations.of(context)!;
    final prefsProvider = Provider.of<AppPreferencesProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(localization.settings),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: scheme.outline),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
            child: Text(
              localization.permissions.toUpperCase(),
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
              ),
            ),
          ),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  value: _locationEnabled,
                  onChanged: _toggleLocation,
                  secondary: Icon(
                    Icons.location_on_outlined,
                    color: scheme.primary,
                  ),
                  title: Text(
                    localization.enable_location,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Used to sort nearby businesses and show directions.',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const Divider(indent: 56),
                SwitchListTile.adaptive(
                  value: _notificationsEnabled,
                  onChanged: _toggleNotifications,
                  secondary: Icon(
                    Icons.notifications_outlined,
                    color: scheme.primary,
                  ),
                  title: Text(
                    localization.enable_notification,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Get alerts when new businesses open in your area.',
                    style: textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Text(
              localization.data_storage.toUpperCase(),
              style: textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
              ),
            ),
          ),
          Card(
            margin: EdgeInsets.zero,
            child: SwitchListTile.adaptive(
              value: prefsProvider.lowDataMode,
              onChanged: (v) async {
                await prefsProvider.setLowDataMode(v);
                if (!context.mounted) return;
                Sonner.info(
                  context,
                  v ? 'Low-Data Mode enabled' : 'Standard photo quality enabled',
                );
              },
              secondary: Icon(
                Icons.data_saver_on_rounded,
                color: scheme.primary,
              ),
              title: Text(
                localization.low_data_mode,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                localization.low_data_subtitle,
                style: textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              icon: const Icon(Icons.cached_rounded, size: 18),
              label: Text(localization.refresh_cache),
              onPressed: () async {
                final provider =
                    Provider.of<BusinessProvider>(context, listen: false);
                await provider.ensureLoaded(forceRefresh: true);
                if (!context.mounted) return;
                Sonner.success(
                  context,
                  'Cache refreshed',
                  description: 'Listings and reviews are up to date.',
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class LanguagePicker extends StatelessWidget {
  final LocaleProvider localeProvider;

  const LanguagePicker({super.key, required this.localeProvider});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final current = localeProvider.locale.languageCode;
    const languages = [
      ('en', 'English'),
      ('am', 'አማርኛ'),
      ('fr', 'ትግርኛ'),
      ('es', 'ወላይትኛ'),
      ('nl', 'ኦሮምኛ'),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.of(context).viewPadding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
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
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(
              AppLocalizations.of(context)!.select_language,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          const SizedBox(height: 8),
          ...languages.map((entry) {
            final (code, label) = entry;
            final selected = code == current;
            return ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              title: Text(
                label,
                style: TextStyle(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? scheme.primary : scheme.onSurface,
                ),
              ),
              trailing: selected
                  ? Icon(Icons.check_rounded, color: scheme.primary)
                  : null,
              onTap: () {
                localeProvider.setLocale(Locale(code));
                Navigator.pop(context);
              },
            );
          }),
        ],
      ),
    );
  }
}
