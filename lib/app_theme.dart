import 'package:flutter/material.dart';

class AppTheme {
  static const Color _darkBackground = Color(0xFF1A1A1A);
  static const Color _darkSurface = Color(0xFF2C2C2C);
  static const Color _lightBackground = Color(0xFFF5F5F5);
  static const Color _silver = Color(0xFFE0E0E0);
  static const Color _accentColor = Colors.amber;

  static final ThemeData darkTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: _darkBackground,
    
    colorScheme: const ColorScheme.dark(
      primary: _silver,
      onPrimary: _darkBackground,
      secondary: _accentColor,
      onSecondary: Colors.black,
      surface: _darkSurface,    // Use surface instead of background
      onSurface: _silver,      // Use onSurface instead of onBackground
    ),
    
    appBarTheme: const AppBarTheme(
      backgroundColor: _darkSurface,
      elevation: 4,
      centerTitle: true,
    ),
    
    cardTheme: const CardThemeData(
      elevation: 2,
      color: _darkSurface,
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: _accentColor,
        foregroundColor: Colors.black,
      ),
    ),
    textTheme: _buildTextTheme(_silver),
  );

  static final ThemeData lightTheme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    scaffoldBackgroundColor: _lightBackground,

    colorScheme: const ColorScheme.light(
      primary: Color(0xFF333333),
      onPrimary: Colors.white,
      secondary: _accentColor,
      onSecondary: Colors.black,
      surface: Colors.white, // Use surface instead of background
      onSurface: Color(0xFF333333), // Use onSurface instead of onBackground
    ),
    
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: Color(0xFF333333),
      elevation: 2,
      centerTitle: true,
    ),
    
    cardTheme: const CardThemeData(
      elevation: 2,
      color: Colors.white,
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: _accentColor,
        foregroundColor: Colors.black,
      ),
    ),
    textTheme: _buildTextTheme(const Color(0xFF333333)),
  );
  
  static TextTheme _buildTextTheme(Color onBackgroundColor) {
    return TextTheme(
      headlineSmall: TextStyle(fontSize: 24.0, fontWeight: FontWeight.bold, color: onBackgroundColor),
      titleLarge: TextStyle(fontSize: 20.0, fontWeight: FontWeight.w600, color: onBackgroundColor),
      titleMedium: TextStyle(fontSize: 18.0, fontWeight: FontWeight.bold, color: onBackgroundColor),
      bodyLarge: TextStyle(fontSize: 16.0, color: onBackgroundColor),
      bodyMedium: TextStyle(fontSize: 14.0, color: Colors.grey.shade500),
    ).apply(
      displayColor: onBackgroundColor,
      bodyColor: onBackgroundColor,
    );
  }
}