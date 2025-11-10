class SetLog {
  final int? id;
  final int exerciseLogId;
  final int reps;
  final double? weight; // <-- THE FIX: Changed from 'double' to 'double?'

  SetLog({
    this.id,
    required this.exerciseLogId,
    required this.reps,
    this.weight, // <-- Now optional
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'exercise_log_id': exerciseLogId,
      'reps': reps,
      'weight': weight, // This will correctly store 'null' in the database
    };
  }

  factory SetLog.fromMap(Map<String, dynamic> map) {
    return SetLog(
      id: map['id'],
      exerciseLogId: map['exercise_log_id'],
      reps: map['reps'],
      weight: map['weight'],
    );
  }
}