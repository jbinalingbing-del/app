import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'login_page.dart';

Future<void> main() async {
  // Tiyaking naka-initialize ang Flutter bindings bago kumonekta sa Supabase
  WidgetsFlutterBinding.ensureInitialized();

  // Koneksyon papunta sa iyong Supabase project
  await Supabase.initialize(
    url: 'https://qjshenmzogmjscnuermi.supabase.co',
    publishableKey: 'sb_publishable_y1Z021cOqQ-SNGdeqeLGnw_pOznTqdD',
  );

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
        // Theme color ng app
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.orange),
        // Modern at malinis na font para sa buong food app (Poppins)
        fontFamily: GoogleFonts.poppins().fontFamily,
      ),
      // Unang screen pagkabukas ng app
      home: const LoginPage(),
    );
  }
}
