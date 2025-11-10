import 'package:flutter/material.dart';
import 'package:gym_tracker/screens/nutrition_screen.dart'; // <-- Import the new screen
import 'package:gym_tracker/screens/profile_screen.dart';
import 'package:gym_tracker/screens/progress_screen.dart';
import 'package:gym_tracker/screens/workout_calendar_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  // Add the new NutritionScreen to our list of widgets
  static final List<Widget> _widgetOptions = <Widget>[
    const WorkoutCalendarScreen(),
    const ProgressScreen(),
    const NutritionScreen(), // The new screen
    const ProfileScreen(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: _widgetOptions,
      ),
      bottomNavigationBar: BottomNavigationBar(
        // Important: Change type to fixed to allow more than 3 items
        type: BottomNavigationBarType.fixed,
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.calendar_today),
            label: 'Workouts',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.show_chart),
            label: 'Progress',
          ),
          // The new item for the navigation bar
          BottomNavigationBarItem(
            icon: Icon(Icons.restaurant_menu),
            label: 'Nutrition',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
        currentIndex: _selectedIndex,
        onTap: _onItemTapped,
      ),
    );
  }
}