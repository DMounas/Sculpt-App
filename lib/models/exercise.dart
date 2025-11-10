class Exercise {
  final int? id;
  final String name;

  Exercise({this.id, required this.name});

  // Converts an Exercise object into a Map object.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
    };
  }

  // A factory constructor to create an Exercise from a Map.
  factory Exercise.fromMap(Map<String, dynamic> map) {
    return Exercise(
      id: map['id'],
      name: map['name'],
    );
  }
}