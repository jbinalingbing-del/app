import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'login_page.dart';
void main() {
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