import 'package:flutter/material.dart';
import 'package:gym_tracker/data/database_helper.dart';
import 'package:intl/intl.dart';
import 'package:gym_tracker/utils/snackbar_helper.dart'; 

class MeasurementLogScreen extends StatefulWidget {
  const MeasurementLogScreen({super.key});
  @override
  State<MeasurementLogScreen> createState() => _MeasurementLogScreenState();
}

class _MeasurementLogScreenState extends State<MeasurementLogScreen> {
  final dbHelper = DatabaseHelper();
  final Map<String, TextEditingController> _controllers = {
    'weight': TextEditingController(), 'height': TextEditingController(), 'neck': TextEditingController(),
    'shoulders': TextEditingController(), 'wrist': TextEditingController(), 'biceps': TextEditingController(),
    'forearms': TextEditingController(), 'chest': TextEditingController(), 'waist': TextEditingController(),
    'hips': TextEditingController(), 'thighs': TextEditingController(), 'calves': TextEditingController(),
    'bmi': TextEditingController(), 'body_fat_percentage': TextEditingController(), 'out_seam': TextEditingController(),
    'in_seam': TextEditingController(), 'shoe_size': TextEditingController(),
  };

  late Future<List<Map<String, dynamic>>> _measurementsFuture;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _refreshMeasurementsList();
  }

  void _refreshMeasurementsList() {
    setState(() {
      _measurementsFuture = dbHelper.getMeasurementsHistory();
    });
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
      });
    }
  }

   void _deleteMeasurement(int id) async {
    await dbHelper.deleteMeasurement(id);
    if (!mounted) return;
    // THE FIX: Replace with helper
    SnackbarHelper.showSnackbar(context, 'Measurement entry deleted.', SnackbarType.error);
    _refreshMeasurementsList();
  }

  void _showProgressDialog(String title, String message, double difference) {
    final bool isGain = difference > 0;
    final color = isGain ? Colors.green : Colors.orange;
    final icon = isGain ? Icons.trending_up : Icons.trending_down;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 8),
            Text(title),
          ],
        ),
        content: RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            // Use the default text style from the theme
            style: Theme.of(context).textTheme.bodyLarge,
            children: <TextSpan>[
              TextSpan(text: 'You have ${isGain ? 'gained' : 'lost'}\n'),
              TextSpan(
                // Highlight the number
                text: '${difference.abs().toStringAsFixed(1)} kg',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 24,
                  color: color,
                ),
              ),
              TextSpan(text: '\nsince your last weigh-in.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _saveMeasurements() async {
    final date = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final Map<String, dynamic> data = {'date': date};

    _controllers.forEach((key, controller) {
      final value = double.tryParse(controller.text);
      if (value != null) {
        data[key] = value;
      }
    });

    if (data.length > 1) {
      final newWeight = data['weight'] as double?;
      if (newWeight != null) {
        final history = await dbHelper.getMeasurementsHistory();
        final previousEntry = history.firstWhere(
          (entry) =>
              entry['weight'] != null &&
              DateTime.parse(entry['date']).isBefore(_selectedDate),
          orElse: () => {},
        );
        if (previousEntry.isNotEmpty) {
          final previousWeight = previousEntry['weight'] as double;
          final difference = newWeight - previousWeight;
          final previousDate = DateFormat.yMd().format(DateTime.parse(previousEntry['date']));
          if (difference > 0) {
            _showProgressDialog(
              'Weight Gained!',
              'Great work! You have gained ${difference.toStringAsFixed(1)} kg since $previousDate.',difference);
            
          } else if (difference < 0) {
            _showProgressDialog(
              'Weight Lost!',
              'You have lost ${(-difference).toStringAsFixed(1)} kg since $previousDate.',difference);
            
          }
        }
      }
      
      await dbHelper.addOrUpdateMeasurement(data);
      if (!mounted) return;
      SnackbarHelper.showSnackbar(context, 'Measurements saved for ${DateFormat.yMd().format(_selectedDate)}!', SnackbarType.success);
      
      _controllers.values.forEach((controller) => controller.clear());
      _refreshMeasurementsList();
    }
  }

  @override
  void dispose() {
    _controllers.values.forEach((controller) => controller.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Log & History")),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          const Text("Log Measurements",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              title: Text(
                "Date: ${DateFormat.yMMMd().format(_selectedDate)}",
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              trailing: const Icon(Icons.calendar_today),
              onTap: () => _selectDate(context),
            ),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 3.5,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: _controllers.length,
            itemBuilder: (context, index) {
              String key = _controllers.keys.elementAt(index);
              String label = key.replaceAll('_', ' ').replaceFirstMapped(
                  RegExp(r'^\w'), (match) => match.group(0)!.toUpperCase());
              return TextField(
                controller: _controllers[key],
                decoration: InputDecoration(
                  labelText: label,
                  border: const OutlineInputBorder(),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              );
            },
          ),
          const SizedBox(height: 20),
          ElevatedButton(
              onPressed: _saveMeasurements,
              style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12)),
              child: const Text('Save Log', style: TextStyle(fontSize: 16))),
          const Divider(height: 32, thickness: 1),
          const Text("History",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _measurementsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return const Center(
                    child: Padding(
                  padding: EdgeInsets.all(32.0),
                  child: Text('No history found.'),
                ));
              }
              final measurements = snapshot.data!;
              return ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: measurements.length,
                itemBuilder: (context, index) {
                  final m = measurements[index];
                  final date = DateFormat.yMMMMd().format(DateTime.parse(m['date']));
                  final details = m.entries
                      .where((e) => e.key != 'id' && e.key != 'date' && e.value != null)
                      .map((e) =>'${e.key.replaceAll('_', ' ')}: ${e.value}')
                      .join(' | ');
                  return Card(
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    child: InkWell(
                      onLongPress: () {
                        showDialog(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Delete Entry?'),
                            content: Text('Are you sure you want to delete the entry for $date?'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.of(context).pop(),
                                child: const Text('Cancel'),
                              ),
                              TextButton(
                                onPressed: () {
                                  _deleteMeasurement(m['id']); // Call the delete method
                                  Navigator.of(context).pop();
                                },
                                child: const Text('Delete', style: TextStyle(color: Colors.red)),
                              ),
                            ],
                          ),
                        );
                      },
                      child: ListTile(
                        title: Text(date, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(details),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}