import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Import for SystemUiOverlayStyle
import 'features/dashboard/screens/dashboard_screen.dart';

class ZeroProxyApp extends StatelessWidget {
  const ZeroProxyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Define colors for the branded theme
    const Color primaryBlue = Color(0xFF193781);
    const Color secondaryBlue = Color(0xFF6B89B4);
    const Color accentYellow = Color(0xFFFFC72C);
    const Color accentOrange = Color(0xFFF44336);

    return MaterialApp(
      title: 'ZeroProxy Admin',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.light,
        // Use the family name directly from pubspec.yaml
        fontFamily: 'Poppins',
        colorScheme: const ColorScheme.light(
          primary: primaryBlue,
          secondary: accentYellow,
          surface: Colors.white,
          onPrimary: Colors.white,
          onSecondary: primaryBlue,
          onSurface: Colors.black87,
          error: accentOrange,
        ),
        scaffoldBackgroundColor: Colors.white,

        // App Bar Theme
        appBarTheme: const AppBarTheme(
          backgroundColor: primaryBlue,
          foregroundColor: Colors.white,
          elevation: 2,
          titleTextStyle: TextStyle(
            fontFamily: 'Poppins', // Explicitly set for consistency
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          ),
        ),

        textTheme: const TextTheme(
          headlineLarge: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: primaryBlue,
          ),
          titleMedium: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
          bodyMedium: TextStyle(fontSize: 16, color: Colors.black54),
          labelLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),

        inputDecorationTheme: const InputDecorationTheme(
          filled: true,
          fillColor: Color(0xFFF0F4F8),
          labelStyle: TextStyle(color: secondaryBlue),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
            borderSide: BorderSide(color: secondaryBlue),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(12)),
            borderSide: BorderSide(color: primaryBlue, width: 2),
          ),
        ),

        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: accentYellow,
            foregroundColor: primaryBlue,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),

        cardTheme: CardThemeData(
          elevation: 2,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade200),
          ),
        ),
      ),
      home: const AdminDashboard(),
    );
  }
}
