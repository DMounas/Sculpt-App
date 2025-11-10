class Food {
  final int? id;
  final String name;
  final double calories;
  final double protein;
  final double? carbs;
  final double? fats;

  Food({
    this.id,
    required this.name,
    required this.calories,
    required this.protein,
    this.carbs,
    this.fats,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'calories': calories,
      'protein': protein,
      'carbs': carbs,
      'fats': fats,
    };
  }

  factory Food.fromMap(Map<String, dynamic> map) {
    return Food(
      id: map['id'],
      name: map['name'],
      calories: map['calories'],
      protein: map['protein'],
      carbs: map['carbs'],
      fats: map['fats'],
    );
  }
}