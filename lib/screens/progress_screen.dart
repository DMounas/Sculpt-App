import 'dart:math';
import 'package:collection/collection.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:gym_tracker/data/database_helper.dart';
import 'package:gym_tracker/models/exercise.dart';
import 'package:gym_tracker/models/exercise_log.dart';
import 'package:intl/intl.dart';

enum TimeFrame { week, month, year, all }

class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  final dbHelper = DatabaseHelper();
  late Future<List<dynamic>> _weightDataFuture;
  late Future<List<Exercise>> _allExercisesFuture;

  Exercise? _selectedExercise;
  Future<List<ExerciseLog>>? _exerciseHistoryFuture;

  TimeFrame _selectedWeightTimeFrame = TimeFrame.all;
  TimeFrame _selectedExerciseTimeFrame = TimeFrame.all;


  @override
  void initState() {
    super.initState();
    _refreshData();
  }

  Future<void> _refreshData() async {
    setState(() {
      _weightDataFuture = Future.wait([
        dbHelper.getMeasurementsHistory(),
        dbHelper.getFirstWeightEntry(),
        dbHelper.getLatestMeasurements(),
      ]);
      _allExercisesFuture = dbHelper.getAllExercises();
    });
  }

  void _onExerciseSelected(Exercise? exercise) {
    setState(() {
      _selectedExercise = exercise;
      if (_selectedExercise != null) {
        _exerciseHistoryFuture = dbHelper.getLogsForExercise(_selectedExercise!.id!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Progress'),
      ),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        child: ListView(
          padding: const EdgeInsets.all(16.0),
          children: [
            _buildBodyweightCard(),
            const SizedBox(height: 24),
            _buildExerciseProgressCard(),
          ],
        ),
      ),
    );
  }

    DateTime _getStartDate(TimeFrame timeFrame) {
    final now = DateTime.now();
    switch (timeFrame) {
      case TimeFrame.week:
        return now.subtract(const Duration(days: 7));
      case TimeFrame.month:
        return now.subtract(const Duration(days: 30));
      case TimeFrame.year:
        return now.subtract(const Duration(days: 365));
      case TimeFrame.all:
      default:
        return DateTime(2000); // A very early date to include all data
    }
  }
  
  Widget _buildBodyweightCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias, // To prevent chart from drawing outside card
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Bodyweight", style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            FutureBuilder<List<dynamic>>(
              future: _weightDataFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SizedBox(height: 50, child: Center(child: Text("Loading stats...")));
                }
                if (!snapshot.hasData || snapshot.data == null) return const SizedBox.shrink();
                
                final firstEntry = snapshot.data![1] as Map<String, dynamic>?;
                final latestMeasurements = snapshot.data![2] as Map<String, dynamic>;

                final currentWeightData = latestMeasurements['weight'];
                double currentWeight = 0;
                if (currentWeightData != null) {
                  currentWeight = currentWeightData['weight'];
                }

                double totalChange = 0;
                if (firstEntry != null && currentWeight > 0) {
                  totalChange = currentWeight - firstEntry['weight'];
                }

                return Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatTile("Current", "${currentWeight.toStringAsFixed(1)} kg"),
                    _buildStatTile(
                      "Change",
                      "${totalChange >= 0 ? '+' : ''}${totalChange.toStringAsFixed(1)} kg",
                      valueColor: totalChange == 0 ? null : (totalChange > 0 ? Colors.green : Colors.orange)
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 16),
            SegmentedButton<TimeFrame>(
              segments: const [
                ButtonSegment(value: TimeFrame.week, label: Text('1W')),
                ButtonSegment(value: TimeFrame.month, label: Text('1M')),
                ButtonSegment(value: TimeFrame.year, label: Text('1Y')),
                ButtonSegment(value: TimeFrame.all, label: Text('All')),
              ],
              selected: {_selectedWeightTimeFrame},
              onSelectionChanged: (newSelection) {
                setState(() {
                  _selectedWeightTimeFrame = newSelection.first;
                });
              },
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 200,
              child: _buildWeightChart(),
            ),
          ],
        ),
      ),
    );
  }

 Widget _buildWeightChart() {
  return FutureBuilder<List<dynamic>>(
    future: _weightDataFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (!snapshot.hasData || (snapshot.data![0] as List).isEmpty) {
        return const Center(child: Text("No weight data to show."));
      }
      
      final history = snapshot.data![0] as List<Map<String, dynamic>>;
      final startDate = _getStartDate(_selectedWeightTimeFrame);
      final filteredHistory = history.where((m) => DateTime.parse(m['date']).isAfter(startDate)).toList();
      final weightData = history
          .where((m) => m['weight'] != null)
          .map((m) => FlSpot(DateTime.parse(m['date']).millisecondsSinceEpoch.toDouble(), m['weight']))
          .toList()..sort((a, b) => a.x.compareTo(b.x));

      if (weightData.length < 2) {
        return const Center(child: Text("Need at least 2 weight entries to show a chart."));
      }
      
      final minY = weightData.map((d) => d.y).reduce(min);
      final maxY = weightData.map((d) => d.y).reduce(max);

      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: SizedBox(
          width: max(MediaQuery.of(context).size.width - 64, weightData.length * 60.0),
          child: LineChart(
            LineChartData(
              minY: (minY - 2).floorToDouble(),
              maxY: (maxY + 2).ceilToDouble(),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipItems: (touchedSpots) {
                    return touchedSpots.map((spot) {
                      final date = DateTime.fromMillisecondsSinceEpoch(spot.x.toInt());
                      return LineTooltipItem(
                        '${spot.y} kg\n',
                        const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        children: [
                          TextSpan(
                            text: DateFormat.yMMMd().format(date),
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      );
                    }).toList();
                  },
                ),
              ),
              gridData: const FlGridData(show: false),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 40)),
                bottomTitles: AxisTitles(
  sideTitles: SideTitles(
    showTitles: true,
    reservedSize: 30,
    // Keep a suggested interval so fl_chart can layout, but compute the interval
    // used for labeling inside the callback from meta.min/meta.max to avoid
    // relying on a meta.interval getter that may not exist in some versions.
    interval: (weightData.last.x - weightData.first.x) / 4, // Divide the total time span into 4 intervals
    getTitlesWidget: (value, meta) {
      // Compute interval from the meta range (fallback to 4 divisions)
      final interval = (meta.max - meta.min) / 4;
      // Don't draw labels for values that are not the exact interval marks (with a small tolerance)
      final diff = value - meta.min;
      final rem = interval == 0 ? 0 : diff % interval;
      if (value != meta.min && value != meta.max && rem.abs() > 1e-6) {
        return const SizedBox();
      }
      final date = DateTime.fromMillisecondsSinceEpoch(value.toInt());
      return Padding(
        padding: const EdgeInsets.only(top: 8.0, right: 8.0),
        child: Text(DateFormat('d MMM').format(date), style: const TextStyle(fontSize: 10)),
      );
    },
  ),
),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              ),
              borderData: FlBorderData(show: false),
              lineBarsData: [
                LineChartBarData(
                  spots: weightData,
                  isCurved: true,
                  barWidth: 3,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: true),
                  belowBarData: BarAreaData(
                    show: true,
                    gradient: LinearGradient(
                      colors: [
                        Theme.of(context).colorScheme.secondary.withOpacity(0.3),
                        Theme.of(context).colorScheme.secondary.withOpacity(0.0),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    )
                  ),
                  color: Theme.of(context).colorScheme.secondary,
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
  Widget _buildStatTile(String label, String value, {Color? valueColor}) {
    return Column(
      children: [
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 4),
        Text(value, style: Theme.of(context).textTheme.titleLarge?.copyWith(color: valueColor)),
      ],
    );
  }

  Widget _buildExerciseProgressCard() {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Strength Gains", style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            FutureBuilder<List<Exercise>>(
              future: _allExercisesFuture,
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                final exercises = snapshot.data!;
                return DropdownButtonFormField<Exercise>(
                  value: _selectedExercise,
                  decoration: const InputDecoration(
                    labelText: 'Select an Exercise',
                    border: OutlineInputBorder(),
                  ),
                  // THE FIX IS HERE: Added the missing 'items' and 'onChanged' parameters
                  items: exercises.map((exercise) {
                    return DropdownMenuItem<Exercise>(
                      value: exercise,
                      child: Text(exercise.name),
                    );
                  }).toList(),
                  onChanged: _onExerciseSelected,
                );
              },
            ),
            SegmentedButton<TimeFrame>(
              segments: const [
                ButtonSegment(value: TimeFrame.week, label: Text('1W')),
                ButtonSegment(value: TimeFrame.month, label: Text('1M')),
                ButtonSegment(value: TimeFrame.year, label: Text('1Y')),
                ButtonSegment(value: TimeFrame.all, label: Text('All')),
              ],
              selected: {_selectedExerciseTimeFrame},
              onSelectionChanged: (newSelection) {
                setState(() {
                  _selectedExerciseTimeFrame = newSelection.first;
                });
              },
            ),
            const SizedBox(height: 8),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: _buildExerciseChart(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExerciseChart() {
  if (_selectedExercise == null) {
    return const Center(child: Text("Please select an exercise to see progress."));
  }
  return FutureBuilder<List<ExerciseLog>>(
    future: _exerciseHistoryFuture,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Center(child: CircularProgressIndicator());
      }
      if (!snapshot.hasData || snapshot.data!.isEmpty) {
        return const Center(child: Text("No logs for this exercise."));
      }

      final exerciseLogs = snapshot.data!;
      final startDate = _getStartDate(_selectedExerciseTimeFrame);
      final filteredLogs = exerciseLogs.where((log) => log.date.isAfter(startDate)).toList();
      
      final Map<DateTime, double> dailyMaxWeight = {};
      for (var log in filteredLogs) {
        final date = DateTime(log.date.year, log.date.month, log.date.day);
        if (log.sets.isEmpty) continue;
        final maxWeightInLog = log.sets.map((s) => s.weight ?? 0).reduce(max);
        if (dailyMaxWeight.containsKey(date)) {
          dailyMaxWeight[date] = max(dailyMaxWeight[date]!, maxWeightInLog);
        } else {
          dailyMaxWeight[date] = maxWeightInLog;
        }
      }
      
      if (dailyMaxWeight.length < 1) {
        return const Center(child: Text("Not enough data for this time frame."));
      }

      final chartData = dailyMaxWeight.entries.mapIndexed((index, entry) {
        return BarChartGroupData(x: index, barRods: [
          BarChartRodData(
            toY: entry.value,
            width: 22,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(6),
              topRight: Radius.circular(6),
            ),
            color: Theme.of(context).colorScheme.secondary,
          )
        ]);
      }).toList();

      final maxY = dailyMaxWeight.values.reduce(max);

      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        child: SizedBox(
          width: max(MediaQuery.of(context).size.width - 64, dailyMaxWeight.length * 60.0),
          child: BarChart(
            BarChartData(
              maxY: (maxY * 1.2).ceilToDouble(),
              barGroups: chartData,
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: true, reservedSize: 44)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 30,
                    interval: (dailyMaxWeight.length / 4).ceilToDouble(),
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      final showEvery = max(1, (dailyMaxWeight.length / 4).ceil());
                      if (index >= 0 && index < dailyMaxWeight.length) {
                        if (index % showEvery == 0) {
                          final date = dailyMaxWeight.keys.elementAt(index);
                          return Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(DateFormat('d MMM').format(date), style: const TextStyle(fontSize: 10)),
                          );
                        }
                      }
                      return const SizedBox();
                    },
                  ),
                ),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              ),
              gridData: FlGridData(
                show: true,
                drawVerticalLine: false,
                getDrawingHorizontalLine: (value) => const FlLine(color: Colors.grey, strokeWidth: 0.5),
              ),
              borderData: FlBorderData(show: false),
              barTouchData: BarTouchData(
                touchTooltipData: BarTouchTooltipData(
                  getTooltipItem: (group, groupIndex, rod, rodIndex) {
                    final date = dailyMaxWeight.keys.elementAt(group.x);
                    return BarTooltipItem(
                      '${rod.toY} kg\n',
                      const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                       children: [
                        TextSpan(
                          text: DateFormat.yMMMd().format(date),
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        )
                       ]
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
  }