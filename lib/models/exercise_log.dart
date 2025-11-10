import 'exercise.dart';
import 'set_log.dart';

class ExerciseLog {
  final int? id;
  final DateTime date;
  final Exercise exercise; // Holds the Exercise object
  final List<SetLog> sets; // Holds the list of sets

  ExerciseLog({
    this.id,
    required this.date,
    required this.exercise,
    required this.sets,
  });
}