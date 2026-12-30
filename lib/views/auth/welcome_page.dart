import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'package:localbusiness/theme/app_theme.dart';
import 'package:localbusiness/widgets/brand_mark.dart';
import 'package:localbusiness/widgets/fade_slide_in.dart';
import 'package:localbusiness/widgets/locale_provider.dart';
import 'package:localbusiness/widgets/theme_provider.dart';
import 'package:provider/provider.dart';
import '../user/user_home_page.dart';
import 'auth_modal.dart';

class WelcomePage extends StatelessWidget {
  const WelcomePage({super.key});

  String _getCurrentLanguageName(String languageCode) {
    switch (languageCode) {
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

  void _openAuth(BuildContext context, String role) {
    HapticFeedback.selectionClick();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AuthModal(role: role, isBottomSheet: true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final localeProvider = Provider.of<LocaleProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context, listen: false);
    final localization = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: const Color(0xFF141413),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Full-bleed atmospheric hospitality photograph
          Image.asset(
            'assets/images/welcome_hero.png',
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                const ColoredBox(color: Color(0xFF141413)),
          ),

          // Editorial cinematic scrim for razor-sharp contrast
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.36, 0.68, 1.0],
                colors: [
                  Colors.black.withValues(alpha: 0.55),
                  Colors.black.withValues(alpha: 0.25),
                  const Color(0xFF141413).withValues(alpha: 0.86),
                  const Color(0xFF141413),
                ],
              ),
            ),
          ),

          SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                22,
                14,
                22,
                20 + MediaQuery.of(context).viewPadding.bottom * 0.2,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Top Header
                  FadeSlideIn(
                    offsetY: -8,
                    child: Row(
                      children: [
                        const BrandWordmark(
                          markSize: 28,
                          fontSize: 19,
                          color: Color(0xFFF4F1EC),
                          accentColor: Color(0xFFD4955F),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: isDark ? 'Light mode' : 'Dark mode',
                          style: IconButton.styleFrom(
                            backgroundColor:
                                Colors.white.withValues(alpha: 0.14),
                            foregroundColor: Colors.white,
                            minimumSize: const Size(38, 38),
                            side: BorderSide(
                              color: Colors.white.withValues(alpha: 0.22),
                            ),
                          ),
                          onPressed: () {
                            HapticFeedback.selectionClick();
                            themeProvider.toggleTheme();
                          },
                          icon: Icon(
                            isDark
                                ? Icons.light_mode_outlined
                                : Icons.dark_mode_outlined,
                            size: 18,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _LanguagePill(
                          label: _getCurrentLanguageName(
                            localeProvider.locale.languageCode,
                          ),
                          onSelected: (code) {
                            localeProvider.setLocale(Locale(code));
                          },
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  // Hero Editorial Copy
                  FadeSlideIn(
                    delayMs: 80,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ADDIS ABABA · DIRECTORY',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.8,
                            color: Color(0xFFD4955F),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Discover Addis,\ncurated for you.',
                          style: AppTypography.display(
                            context,
                            size: 40,
                            weight: FontWeight.w700,
                            color: const Color(0xFFF4F1EC),
                            height: 1.06,
                            letterSpacing: -0.9,
                          ),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Specialty roasteries, neighborhood dining, studios, and trusted local services — all in one refined guide.',
                          style: TextStyle(
                            fontSize: 15,
                            color: Color(0xFFD6D3D1),
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Primary Discover CTA (Warm Ivory)
                  FadeSlideIn(
                    delayMs: 150,
                    child: SizedBox(
                      height: 54,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF4F1EC),
                          foregroundColor: const Color(0xFF141413),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => _openAuth(context, 'user'),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              localization.discover_businesses,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward_rounded, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Secondary Owner Portal CTA
                  FadeSlideIn(
                    delayMs: 210,
                    child: SizedBox(
                      height: 52,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white.withValues(alpha: 0.08),
                          foregroundColor: const Color(0xFFF4F1EC),
                          side: BorderSide(
                            color: Colors.white.withValues(alpha: 0.28),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => _openAuth(context, 'owner'),
                        icon: const Icon(Icons.storefront_outlined, size: 18),
                        label: Text(
                          localization.manage_your_business,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  FadeSlideIn(
                    delayMs: 260,
                    child: Center(
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: const Color(0xFFD6D3D1),
                        ),
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const UserHomePage(
                                isGuest: true,
                                businessId: '',
                              ),
                            ),
                          );
                        },
                        child: Text(
                          localization.continue_as_guest,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            decoration: TextDecoration.underline,
                            decorationColor: Color(0x80D6D3D1),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguagePill extends StatelessWidget {
  final String label;
  final ValueChanged<String> onSelected;

  const _LanguagePill({required this.label, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: 'Change language',
      position: PopupMenuPosition.under,
      onSelected: onSelected,
      itemBuilder: (_) => const [
        PopupMenuItem<String>(value: 'en', child: Text('English')),
        PopupMenuItem<String>(value: 'am', child: Text('አማርኛ')),
        PopupMenuItem<String>(value: 'fr', child: Text('ትግርኛ')),
        PopupMenuItem<String>(value: 'es', child: Text('ወላይትኛ')),
        PopupMenuItem<String>(value: 'nl', child: Text('ኦሮምኛ')),
      ],
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.language_rounded, size: 16, color: Colors.white),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
