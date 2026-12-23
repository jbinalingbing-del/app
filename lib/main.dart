import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'pages/login_page.dart';
import 'services/supabase_service.dart';

void main() {
  // Tiyaking naka-initialize ang Flutter bindings
  WidgetsFlutterBinding.ensureInitialized();

  // Huwag maghintay sa pag-download ng font online para mabilis magbukas ang app
  GoogleFonts.config.allowRuntimeFetching = false;

  // I-run sa background ang offline cache + Supabase init para lumabas AGAD ang Login screen
  appInitFuture = Future.wait([
    initOfflineCache(),
    Supabase.initialize(
      url: 'https://qjshenmzogmjscnuermi.supabase.co',
      publishableKey: 'sb_publishable_y1Z021cOqQ-SNGdeqeLGnw_pOznTqdD',
    ),
  ]).then((_) {
    syncPendingData();
    prefetchMenu();
  });

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CanteenGo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        // Light theme para sa inner screens (ang Login/Register lang ang dark)
        brightness: Brightness.light,
        scaffoldBackgroundColor: Colors.white,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF9E7356)),
        appBarTheme: const AppBarTheme(
          // Warm caramel brown header bar na may puting text at icons
          backgroundColor: Color(0xFF9E7356),
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        // Modern at malinis na font para sa buong food app (Poppins)
        fontFamily: GoogleFonts.poppins().fontFamily,
      ),
      // Unang screen pagkabukas ng app (smooth 700ms intro bago pumasok sa Login)
      home: const _SplashScreen(),
    );
  }
}

// Maikling intro screen bago pumasok sa Login page
class _SplashScreen extends StatefulWidget {
  const _SplashScreen();

  @override
  State<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<_SplashScreen> {
  @override
  void initState() {
    super.initState();
    // Maghintay ng 700ms bago mag-fade papunta sa Login screen
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, _, _) => const LoginPage(),
          transitionDuration: const Duration(milliseconds: 300),
          transitionsBuilder: (_, anim, _, child) =>
              FadeTransition(opacity: anim, child: child),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Dark charcoal-navy background katulad ng Login screen
      backgroundColor: const Color(0xFF1D202A),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 110,
              height: 110,
              decoration: const BoxDecoration(
                // Dark slate na bilog sa paligid ng logo
                color: Color(0xFF272B38),
                shape: BoxShape.circle,
              ),
              clipBehavior: Clip.antiAlias,
              child: Image.asset(
                'canteen/canteengo_logo.png',
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.fastfood_rounded,
                  size: 64,
                  // Warm caramel brown fallback icon kung hindi ma-load ang asset
                  color: Color(0xFF9E7356),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'CanteenGo',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                // Warm caramel brown para sa app title
                color: Color(0xFF9E7356),
                letterSpacing: 1.1,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Canteen Food Ordering',
              style: TextStyle(
                fontSize: 14,
                // Soft grey para sa subtitle text
                color: Color(0xFFA0A4B0),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
