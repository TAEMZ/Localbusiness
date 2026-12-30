import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:localbusiness/l10n/app_localizations.dart';
import 'firebase_options.dart';
import 'views/admin/admin_dashboard.dart';
import 'views/auth/splash_screen.dart';
import 'views/auth/welcome_page.dart';
import 'views/user/user_home_page.dart';
import 'views/owner/owner_dashboard.dart';
import 'widgets/theme_provider.dart';
import 'widgets/locale_provider.dart';
import 'widgets/app_preferences_provider.dart';
import 'widgets/brand_mark.dart';
import 'providers/business_provider.dart';
import 'theme/app_theme.dart';
import 'models/firebase_notifications.dart';
import 'package:localbusiness/widgets/location_provider.dart';
import 'package:flutter_gemini/flutter_gemini.dart';
import 'consts.dart'; // ✅ Import Firebase Notifications

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Enable persistent Firestore caching for instant reloads & offline resilience.
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  // ✅ Initialize Firebase Notifications
  await FirebaseNotificationService.initialize();
  Gemini.init(apiKey: GEMINI_API_KEY);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LocaleProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => AppPreferencesProvider()),
        ChangeNotifierProvider(create: (_) => LocationProvider()),
        ChangeNotifierProvider(create: (_) => BusinessProvider()),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final localeProvider = Provider.of<LocaleProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'LocalBusiness',
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeProvider.isDarkTheme ? ThemeMode.dark : ThemeMode.light,
      locale: localeProvider.locale,
      supportedLocales: const [
        Locale('en'),
        Locale('am'),
        Locale('fr'),
        Locale('es'),
        Locale('nl'),
      ],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const AuthWrapper(),
      routes: {
        '/user_home': (context) => const UserHomePage(
              businessId: '',
            ),
        '/owner_dashboard': (context) => const OwnerDashboard(),
        '/admin_dashboard': (context) => const AdminDashboard(),
        '/welcome_page': (context) => const WelcomePage(),
      },
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  Future<Widget> determineStartPage() async {
    final User? user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const SplashScreen();
    }

    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final userData = userDoc.exists ? userDoc.data() : null;
      if ((userData?['status'] ?? 'active') == 'banned') {
        await FirebaseAuth.instance.signOut();
        return const WelcomePage();
      }
      final role = userData?['role'] ?? 'user';

      if (role == 'admin') {
        return const AdminDashboard();
      } else if (role == 'owner') {
        return const OwnerDashboard();
      } else {
        return const UserHomePage(
          businessId: '',
        );
      }
    } catch (e) {
      debugPrint('AuthWrapper Error: $e');
      return const WelcomePage();
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final locationProvider =
          Provider.of<LocationProvider>(context, listen: false);
      locationProvider.tryFetchLocation();
    });
    FirebaseNotificationService.subscribeToTopic(
        "business_updates");
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Widget>(
      future: determineStartPage(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BrandMark(size: 48),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        if (snapshot.hasData) {
          return snapshot.data!;
        }
        return const WelcomePage();
      },
    );
  }
}
