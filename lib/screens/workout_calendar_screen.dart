import 'dart:collection'; // <-- FIX: Import for LinkedHashSet
import 'package:flutter/material.dart';
import 'package:gym_tracker/data/database_helper.dart'; // <-- FIX: Import for DatabaseHelper
import 'package:gym_tracker/screens/workout_log_screen.dart';
import 'package:table_calendar/table_calendar.dart';

class WorkoutCalendarScreen extends StatefulWidget {
  const WorkoutCalendarScreen({super.key});

  @override
  State<WorkoutCalendarScreen> createState() => _WorkoutCalendarScreenState();
}

class _WorkoutCalendarScreenState extends State<WorkoutCalendarScreen> {
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  final dbHelper = DatabaseHelper();
  Set<DateTime> _workoutDays = LinkedHashSet<DateTime>(
    equals: isSameDay,
    hashCode: (key) => key.day * 1000000 + key.month * 10000 + key.year,
  );

  @override
  void initState() {
    super.initState();
    // FIX: Simplified initState, removed unused variables
    _selectedDay = _focusedDay;
    _loadWorkoutDays();
  }

  Future<void> _loadWorkoutDays() async {
    final dates = await dbHelper.getDatesWithWorkouts();
    if (mounted) {
      setState(() {
        _workoutDays = LinkedHashSet<DateTime>(
          equals: isSameDay,
          hashCode: (key) => key.day * 1000000 + key.month * 10000 + key.year,
        )..addAll(dates);
      });
    }
  }

  List<dynamic> _getEventsForDay(DateTime day) {
    if (_workoutDays.contains(day)) {
      return ['Workout Logged'];
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Gym Tracker'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Column(
        children: [
          TableCalendar(
            firstDay: DateTime.utc(2020, 1, 1),
            lastDay: DateTime.utc(2030, 12, 31),
            focusedDay: _focusedDay,
            calendarFormat: _calendarFormat,
            headerStyle: const HeaderStyle(
              formatButtonShowsNext: false,
            ),
            selectedDayPredicate: (day) {
              return isSameDay(_selectedDay, day);
            },
            eventLoader: _getEventsForDay,
            onDaySelected: (selectedDay, focusedDay) async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => WorkoutLogScreen(selectedDate: selectedDay),
                ),
              );
              _loadWorkoutDays();
            },
            onFormatChanged: (format) {
              if (_calendarFormat != format) {
                setState(() {
                  _calendarFormat = format;
                });
              }
            },
            onPageChanged: (focusedDay) {
              _focusedDay = focusedDay;
            },
          ),
          const SizedBox(height: 8.0),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(12.0),
              child: const Center(
                child: Text(
                  "Select a day to add or view workouts.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Colors.grey),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}