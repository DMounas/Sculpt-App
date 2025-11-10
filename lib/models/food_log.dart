import 'package:sculpt/models/food.dart';

class FoodLog {
  final int? id;
  final Food food;
  final DateTime date;
  final String meal;
  final double servings;

  FoodLog({
    this.id,
    required this.food,
    required this.date,
    required this.meal,
    required this.servings,
  });

  // We will need a map that includes the full food details for display
  Map<String, dynamic> toFullMap() {
    return {
      'log_id': id,
      'food_name': food.name,
      'servings': servings,
      'calories': food.calories * servings,
      'protein': food.protein * servings,
      'carbs': (food.carbs ?? 0) * servings,
      'fats': (food.fats ?? 0) * servings,
      'meal': meal,
    };
  }
}