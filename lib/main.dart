import 'package:flutter/material.dart';
import 'package:gym_tracker/app_theme.dart';
import 'package:gym_tracker/screens/home_screen.dart';
import 'package:gym_tracker/theme_provider.dart';
import 'package:provider/provider.dart';

// No longer needs to be async
void main() {
  // We still need this line
  WidgetsFlutterBinding.ensureInitialized();
  
  // The notification initialization is now gone
  
  runApp(
    ChangeNotifierProvider(
      create: (context) => ThemeProvider(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);

    return MaterialApp(
      title: 'Gym Tracker',
      debugShowCheckedModeBanner: false,
      themeMode: themeProvider.themeMode,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      home: const HomeScreen(),
    );
  }
}