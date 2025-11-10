import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:gym_tracker/data/database_helper.dart';
import 'package:gym_tracker/models/exercise.dart';
import 'package:gym_tracker/models/exercise_log.dart';
import 'package:gym_tracker/models/set_log.dart';
import 'package:intl/intl.dart';
import 'package:gym_tracker/utils/snackbar_helper.dart';

class WorkoutLogScreen extends StatefulWidget {
  final DateTime selectedDate;
  const WorkoutLogScreen({super.key, required this.selectedDate});

  @override
  State<WorkoutLogScreen> createState() => _WorkoutLogScreenState();
}

class _WorkoutLogScreenState extends State<WorkoutLogScreen> {
  late Future<List<ExerciseLog>> _exerciseLogsFuture;
  final dbHelper = DatabaseHelper();

  @override
  void initState() {
    super.initState();
    _fetchWorkouts();
  }

  void _fetchWorkouts() {
    setState(() {
      _exerciseLogsFuture = dbHelper.getExerciseLogsForDate(widget.selectedDate);
    });
  }

  void _showAddWorkoutDialog() async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AddWorkoutDialog(selectedDate: widget.selectedDate),
    );
    if (result == true) {
      _fetchWorkouts();
    }
  }

  void _deleteWorkout(int logId) async {
    await dbHelper.deleteExerciseLog(logId);
    if (!mounted) return;
    SnackbarHelper.showSnackbar(context, 'Workout deleted successfully.', SnackbarType.error);
    _fetchWorkouts();
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(DateFormat.yMMMd().format(widget.selectedDate)),
      ),
      body: FutureBuilder<List<ExerciseLog>>(
        future: _exerciseLogsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Text(
                'No workouts logged for this day.\nTap "+" to add one!',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: Colors.grey),
              ),
            );
          }

          final exerciseLogs = snapshot.data!;
          return ListView.builder(
            itemCount: exerciseLogs.length,
            itemBuilder: (context, index) {
              final log = exerciseLogs[index];
              return ExerciseLogCard(
                log: log,
                onDelete: () => _deleteWorkout(log.id!),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddWorkoutDialog,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class ExerciseLogCard extends StatelessWidget {
  final ExerciseLog log;
  final VoidCallback onDelete;

  const ExerciseLogCard({super.key, required this.log, required this.onDelete});

  void _showDeleteConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Workout?'),
          content: Text('Are you sure you want to delete the entry for "${log.exercise.name}"?'),
          actions: <Widget>[
            TextButton(
              child: const Text('Cancel'),
              onPressed: () => Navigator.of(context).pop(),
            ),
            TextButton(
              child: const Text('Delete', style: TextStyle(color: Colors.red)),
              onPressed: () {
                onDelete();
                Navigator.of(context).pop();
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onLongPress: () => _showDeleteConfirmation(context),
      child: Card(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Padding(
          padding: const EdgeInsets.all(12.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(log.exercise.name, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              DataTable(
                columns: const [
                  DataColumn(label: Text('Set')),
                  DataColumn(label: Text('Reps')),
                  DataColumn(label: Text('Weight')),
                ],
                rows: log.sets.asMap().entries.map((entry) {
                  int index = entry.key + 1;
                  SetLog set = entry.value;
                  return DataRow(cells: [
                    DataCell(Text('$index')),
                    DataCell(Text('${set.reps}')),
                    DataCell(Text(set.weight != null ? '${set.weight} kg' : 'Bodyweight')),
                  ]);
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AddWorkoutDialog extends StatefulWidget {
  final DateTime selectedDate;
  const AddWorkoutDialog({super.key, required this.selectedDate});

  @override
  State<AddWorkoutDialog> createState() => _AddWorkoutDialogState();
}

class _SetControllers {
  final TextEditingController repsController;
  final TextEditingController weightController;

  _SetControllers()
      : repsController = TextEditingController(),
        weightController = TextEditingController();

  void dispose() {
    repsController.dispose();
    weightController.dispose();
  }
}

class _AddWorkoutDialogState extends State<AddWorkoutDialog> {
  final dbHelper = DatabaseHelper();
  final _exerciseController = TextEditingController();
  final List<_SetControllers> _setControllers = [];
  late final ScrollController _scrollController;
  List<Exercise> _allExercises = [];
  bool _isSaving = false;
  bool _isBodyweight = false;
  late ConfettiController _confettiController;

  @override
  void initState() {
    super.initState();
    _confettiController = ConfettiController(duration: const Duration(seconds: 1));
    _scrollController = ScrollController();
    dbHelper.getAllExercises().then((exercises) {
      if (mounted) setState(() { _allExercises = exercises; });
    });
    _addSet();
  }

  @override
  void dispose() {
    _confettiController.dispose();
    _exerciseController.dispose();
    _scrollController.dispose();
    for (var controller in _setControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  // THE FIX for Auto-Scroll (#2)
  void _addSet() {
    setState(() {
      _setControllers.add(_SetControllers());
    });
    // This is now smarter. It waits for the UI to build, then scrolls
    // just enough to reveal the new set, keeping the top in view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        // We only scroll if the content is larger than the view
        if (_scrollController.position.maxScrollExtent > 0) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOut,
          );
        }
      }
    });
  }

  void _removeSet(int index) {
    setState(() {
      _setControllers[index].dispose();
      _setControllers.removeAt(index);
    });
  }

  void _showPRDialog(String exerciseName, double newRecord) {
    _confettiController.play();
    showDialog(
      context: context,
      builder: (context) => Stack(
        alignment: Alignment.topCenter,
        children: [
          AlertDialog(
            title: Column(
              children: const [
                Icon(Icons.star, color: Colors.amber, size: 36),
                SizedBox(height: 8),
                Text('New Personal Record!'),
              ],
            ),
            content: Text(
              'Congratulations! You\'ve set a new PR for $exerciseName:\n${newRecord.toStringAsFixed(1)} kg!',
              textAlign: TextAlign.center,
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Awesome!')),
            ],
          ),
          ConfettiWidget(
            confettiController: _confettiController,
            blastDirectionality: BlastDirectionality.explosive,
            shouldLoop: false,
            colors: const [Colors.green, Colors.blue, Colors.pink, Colors.orange, Colors.purple],
          ),
        ],
      ),
    );
  }

  Future<void> _saveWorkout() async {
    if (_isSaving) return;
    setState(() { _isSaving = true; });

    if (_exerciseController.text.isEmpty || _setControllers.isEmpty) {
      setState(() { _isSaving = false; });
      return;
    }

    final exercise = await dbHelper.getOrCreateExercise(_exerciseController.text);
    final previousRecord = await dbHelper.getHeaviestWeightForExercise(exercise.id!);
    
    final List<SetLog> sets = [];
    double currentMaxWeight = 0;

    for (var controller in _setControllers) {
      final reps = int.tryParse(controller.repsController.text) ?? 0;
      final double? weight = _isBodyweight
          ? null
          : double.tryParse(controller.weightController.text);
      
      if (weight != null && weight > currentMaxWeight) {
        currentMaxWeight = weight;
      }
      sets.add(SetLog(exerciseLogId: 0, reps: reps, weight: weight));
    }

    final exerciseLog = ExerciseLog(
      date: widget.selectedDate,
      exercise: exercise,
      sets: sets,
    );
    
    await dbHelper.addExerciseLog(exerciseLog);
    
    if (!mounted) return;
    Navigator.of(context).pop(true);

    if (currentMaxWeight > 0 && currentMaxWeight > previousRecord) {
      _showPRDialog(exercise.name, currentMaxWeight);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add Workout'),
      content: Padding(
        padding: const EdgeInsets.all(8.0),
        child: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            controller: _scrollController,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Autocomplete<Exercise>(
                  optionsViewBuilder: (context, onSelected, options) {
                    return Align(
                      alignment: Alignment.topLeft,
                      child: Material(
                        elevation: 4.0,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 200, maxWidth: 250),
                          child: ListView.builder(
                            padding: EdgeInsets.zero,
                            shrinkWrap: true,
                            itemCount: options.length,
                            itemBuilder: (context, index) {
                              final option = options.elementAt(index);
                              return ListTile(
                                title: Text(option.name),
                                onTap: () => onSelected(option),
                              );
                            },
                          ),
                        ),
                      ),
                    );
                  },
                  optionsBuilder: (textEditingValue) {
                    if (textEditingValue.text == '') {
                      return const Iterable<Exercise>.empty();
                    }
                    return _allExercises.where((Exercise option) {
                      return option.name.toLowerCase().contains(textEditingValue.text.toLowerCase());
                    });
                  },
                  displayStringForOption: (Exercise option) => option.name,
                  fieldViewBuilder: (BuildContext context, TextEditingController fieldController,
                      FocusNode fieldFocusNode, VoidCallback onFieldSubmitted) {
                    if (_exerciseController.text != fieldController.text) {
                       _exerciseController.text = fieldController.text;
                    }
                    return TextField(
                      controller: fieldController,
                      focusNode: fieldFocusNode,
                      decoration: const InputDecoration(labelText: 'Exercise Name'),
                      textCapitalization: TextCapitalization.sentences,
                    );
                  },
                  onSelected: (Exercise selection) {
                    _exerciseController.text = selection.name;
                  },
                ),
                CheckboxListTile(
                  value: _isBodyweight,
                  title: const Text("Bodyweight Exercise"),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (bool? value) {
                    setState(() {
                      _isBodyweight = value ?? false;
                      if (_isBodyweight) {
                        for (var controllers in _setControllers) {
                          controllers.weightController.clear();
                        }
                      }
                    });
                  },
                ),
                                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _setControllers.length,
                        itemBuilder: (context, index) {
                          // THE FIX for Truncated Label (#3)
                          // The row is redesigned for a cleaner look that never truncates.
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8.0),
                            child: Row(
                              children: [
                                // A dedicated label for the Set number
                                SizedBox(
                                  width: 50,
                                  child: Text(
                                    'Set ${index + 1}',
                                    style: Theme.of(context).textTheme.bodyLarge,
                                  ),
                                ),
                                // The Reps field
                                Expanded(
                                  child: TextFormField(
                                    controller: _setControllers[index].repsController,
                                    textAlign: TextAlign.center,
                                    decoration: const InputDecoration(labelText: 'Reps'),
                                    keyboardType: TextInputType.number,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                // The Weight field
                                Expanded(
                                  child: TextFormField(
                                    controller: _setControllers[index].weightController,
                                    textAlign: TextAlign.center,
                                    enabled: !_isBodyweight,
                                    decoration: const InputDecoration(labelText: 'Weight'),
                                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  ),
                                ),
                                // The Remove button
                                if (_setControllers.length > 1)
                                  IconButton(
                                    icon: const Icon(Icons.remove_circle_outline, color: Colors.redAccent),
                                    onPressed: () => _removeSet(index),
                                  )
                                else
                                  const SizedBox(width: 48), // Placeholder for alignment
                              ],
                            ),
                          );
                        },
                      ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: _addSet,
          icon: const Icon(Icons.add),
          label: const Text('Add Set'),
        ),
        const Spacer(),
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _saveWorkout,
          child: _isSaving
              ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Save'),
        ),
      ],
    );
  }
}