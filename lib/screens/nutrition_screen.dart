import 'package:flutter/material.dart';
import 'package:gym_tracker/data/database_helper.dart';
import 'package:gym_tracker/models/food.dart';
import 'package:gym_tracker/models/food_log.dart';
import 'package:gym_tracker/screens/meal_plan_screen.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_tracker/utils/snackbar_helper.dart'; 

// (Full code for MealPlanChecklistItem, NutritionScreen, _MealCard, and AddFoodDialog is included)

class MealPlanChecklistItem {
  final int planId;
  final String foodName;
  final double servings;
  final double calories;
  final double protein;
  bool isLogged;
  int? logId;

  MealPlanChecklistItem({
    required this.planId,
    required this.foodName,
    required this.servings,
    required this.calories,
    required this.protein,
    this.isLogged = false,
    this.logId,
  });
}

class NutritionScreen extends StatefulWidget {
  const NutritionScreen({super.key});

  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> {
  final dbHelper = DatabaseHelper();
  DateTime _selectedDate = DateTime.now();
  
  Map<String, List<MealPlanChecklistItem>> _checklistItemsByMeal = {};
  Map<String, List<FoodLog>> _extraFoodLogsByMeal = {};

  double _totalCalories = 0;
  double _totalProtein = 0;
  double _targetCalories = 2500;
  double _targetProtein = 180;

  // NEW state variable for water intake
  int _waterIntakeMl = 0;
  // Define a standard glass size in ml
  final int _glassSizeMl = 250;

  @override
  void initState() {
    super.initState();
    _loadTargets();
    _fetchDataForScreen();
  }
  
  Future<void> _loadTargets() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _targetCalories = prefs.getDouble('targetCalories') ?? 2500;
      _targetProtein = prefs.getDouble('targetProtein') ?? 180;
    });
  }

  Future<void> _fetchDataForScreen() async {
    // Fetch all data in parallel for speed
    final dataFutures = [
      dbHelper.getMealPlan(),
      dbHelper.getFoodLogsForDate(_selectedDate),
      dbHelper.getTotalWaterForDate(_selectedDate), // <-- Fetch water data
    ];
    
    final results = await Future.wait(dataFutures);
    
    final mealPlan = results[0] as Map<String, List<Map<String, dynamic>>>;
    final logs = results[1] as List<FoodLog>;
    final waterData = results[2] as int; // Get the water data from the results

    final newChecklistItems = <String, List<MealPlanChecklistItem>>{
      'Breakfast': [], 'Pre-Workout Meal': [], 'Post-Workout Meal': [], 'Lunch': [], 'Dinner': [],
    };
    final newExtraLogs = <String, List<FoodLog>>{
      'Breakfast': [], 'Pre-Workout Meal': [], 'Post-Workout Meal': [], 'Lunch': [], 'Dinner': [],
    };

    for (var entry in mealPlan.entries) {
      final meal = entry.key;
      final items = entry.value;
      if (newChecklistItems.containsKey(meal)) {
        for (var item in items) {
          newChecklistItems[meal]!.add(MealPlanChecklistItem(
            planId: item['id'],
            foodName: item['food_name'],
            servings: item['servings'],
            calories: item['calories'],
            protein: item['protein'],
          ));
        }
      }
    }

    double calories = 0;
    double protein = 0;

    for (var log in logs) {
      var checklistItem = newChecklistItems[log.meal]?.firstWhere(
        (item) => item.foodName.toLowerCase() == log.food.name.toLowerCase() && item.isLogged == false,
        orElse: () => MealPlanChecklistItem(planId: -1, foodName: '', servings: 0, calories: 0, protein: 0),
      );

      if (checklistItem != null && checklistItem.planId != -1) {
        checklistItem.isLogged = true;
        checklistItem.logId = log.id;
      } else {
        if (newExtraLogs.containsKey(log.meal)) {
          newExtraLogs[log.meal]!.add(log);
        }
      }
      
      calories += log.food.calories * log.servings;
      protein += log.food.protein * log.servings;
    }

    if (mounted) {
      setState(() {
        _checklistItemsByMeal = newChecklistItems;
        _extraFoodLogsByMeal = newExtraLogs;
        _totalCalories = calories;
        _totalProtein = protein;
        _waterIntakeMl = waterData; // <-- Set the water state
      });
    }
  }

  Future<void> _onPlanItemChecked(bool? isChecked, MealPlanChecklistItem item, String meal) async {
    if (isChecked == true) {
      final food = await dbHelper.getOrCreateFood(Food(
        name: item.foodName,
        calories: item.calories,
        protein: item.protein,
      ));
      await dbHelper.addFoodLog(food.id!, _selectedDate, meal, item.servings);
    } else {
      if (item.logId != null) {
        await dbHelper.deleteFoodLog(item.logId!);
      }
    }
    _fetchDataForScreen();
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() { _selectedDate = picked; });
      _fetchDataForScreen();
    }
  }

  void _showAddFoodDialog(String mealName) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AddFoodDialog(date: _selectedDate, meal: mealName),
    );
    if (result == true) {
      _fetchDataForScreen();
    }
  }

  void _deleteFoodLog(int logId) async {
    await dbHelper.deleteFoodLog(logId);
    if(mounted) {
      SnackbarHelper.showSnackbar(context, 'Food entry deleted.', SnackbarType.error);
    }
    _fetchDataForScreen();
  }

  // NEW method to add water
  Future<void> _addWater() async {
    await dbHelper.addWaterLog(_selectedDate, _glassSizeMl);
    _fetchDataForScreen(); // Refresh all data
  }

  // NEW method to remove water (for fixing mistakes)
  Future<void> _removeWater() async {
    if (_waterIntakeMl > 0) {
      await dbHelper.addWaterLog(_selectedDate, -_glassSizeMl);
      _fetchDataForScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nutrition Tracker'),
        actions: [
          
          IconButton(
            icon: const Icon(Icons.calendar_today),
            onPressed: () => _selectDate(context),
          )
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          Text(DateFormat.yMMMMd().format(_selectedDate),
              textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 16),
          _buildSummaryCard(),
          const SizedBox(height: 24),
          
          _buildWaterTrackerCard(),
          const SizedBox(height: 24),
          
          _MealCard(
            mealName: 'Breakfast',
            checklistItems: _checklistItemsByMeal['Breakfast'] ?? [],
            extraLogs: _extraFoodLogsByMeal['Breakfast'] ?? [],
            onAddFood: () => _showAddFoodDialog('Breakfast'),
            onDeleteFood: _deleteFoodLog,
            onCheckItem: (isChecked, item) => _onPlanItemChecked(isChecked, item, 'Breakfast'),
          ),
          _MealCard(
            mealName: 'Pre-Workout Meal',
            checklistItems: _checklistItemsByMeal['Pre-Workout Meal'] ?? [],
            extraLogs: _extraFoodLogsByMeal['Pre-Workout Meal'] ?? [],
            onAddFood: () => _showAddFoodDialog('Pre-Workout Meal'),
            onDeleteFood: _deleteFoodLog,
            onCheckItem: (isChecked, item) => _onPlanItemChecked(isChecked, item, 'Pre-Workout Meal'),
          ),
           _MealCard(
            mealName: 'Post-Workout Meal',
            checklistItems: _checklistItemsByMeal['Post-Workout Meal'] ?? [],
            extraLogs: _extraFoodLogsByMeal['Post-Workout Meal'] ?? [],
            onAddFood: () => _showAddFoodDialog('Post-Workout Meal'),
            onDeleteFood: _deleteFoodLog,
            onCheckItem: (isChecked, item) => _onPlanItemChecked(isChecked, item, 'Post-Workout Meal'),
          ),
          _MealCard(
            mealName: 'Lunch',
            checklistItems: _checklistItemsByMeal['Lunch'] ?? [],
            extraLogs: _extraFoodLogsByMeal['Lunch'] ?? [],
            onAddFood: () => _showAddFoodDialog('Lunch'),
            onDeleteFood: _deleteFoodLog,
            onCheckItem: (isChecked, item) => _onPlanItemChecked(isChecked, item, 'Lunch'),
          ),
          _MealCard(
            mealName: 'Dinner',
            checklistItems: _checklistItemsByMeal['Dinner'] ?? [],
            extraLogs: _extraFoodLogsByMeal['Dinner'] ?? [],
            onAddFood: () => _showAddFoodDialog('Dinner'),
            onDeleteFood: _deleteFoodLog,
            onCheckItem: (isChecked, item) => _onPlanItemChecked(isChecked, item, 'Dinner'),
          ),
          
          const Divider(height: 32),
          OutlinedButton.icon(
            icon: const Icon(Icons.edit_note),
            label: const Text("Edit Meal Plan"),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const MealPlanScreen()),
              );
              _fetchDataForScreen();
            },
          ),
        ],
      ),
    );
  }

  Widget _buildWaterTrackerCard() {
    int glasses = (_waterIntakeMl / _glassSizeMl).round();

    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.water_drop, color: Colors.blueAccent, size: 28),
                const SizedBox(width: 8),
                Text("Water Intake", style: Theme.of(context).textTheme.titleLarge),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              '$_waterIntakeMl ml  ($glasses glasses)',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Colors.blueAccent),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.surfaceVariant),
                  icon: const Icon(Icons.remove),
                  onPressed: _removeWater,
                ),
                const SizedBox(width: 24),
                IconButton.filled(
                  iconSize: 32,
                  icon: const Icon(Icons.add),
                  onPressed: _addWater,
                ),
              ],
            )
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard() {
    return Card(
      elevation: 4,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildMacroInfo('Calories', _totalCalories, _targetCalories, 'kcal'),
            const SizedBox(height: 50, child: VerticalDivider(thickness: 1)),
            _buildMacroInfo('Protein', _totalProtein, _targetProtein, 'g'),
          ],
        ),
      ),
    );
  }

  Widget _buildMacroInfo(String title, double current, double target, String unit) {
    return Column(
      children: [
        Text(title, style: Theme.of(context).textTheme.bodyMedium),
        const SizedBox(height: 4),
        Text(
          '${current.toStringAsFixed(0)} / ${target.toStringAsFixed(0)}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        Text(unit, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}

class _MealCard extends StatelessWidget {
  final String mealName;
  final List<MealPlanChecklistItem> checklistItems;
  final List<FoodLog> extraLogs;
  final VoidCallback onAddFood;
  final Function(int) onDeleteFood;
  final Function(bool?, MealPlanChecklistItem) onCheckItem;

  const _MealCard({
    required this.mealName,
    required this.checklistItems,
    required this.extraLogs,
    required this.onAddFood,
    required this.onDeleteFood,
    required this.onCheckItem,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
               Text(mealName, style: Theme.of(context).textTheme.titleMedium), 
                IconButton(
                  icon: const Icon(Icons.add_circle, color: Colors.green, size: 30),
                  onPressed: onAddFood,
                  tooltip: 'Add extra food',
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (checklistItems.isEmpty && extraLogs.isEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              alignment: Alignment.center,
              child: const Text('No food logged for this meal.', style: TextStyle(color: Colors.grey)),
            )
          else
            Column(
              children: [
                ...checklistItems.map((item) {
                  return CheckboxListTile(
                    value: item.isLogged,
                    onChanged: (isChecked) => onCheckItem(isChecked, item),
                    title: Text(item.foodName),
                    subtitle: Text('${item.servings} serving(s)  •  ${item.calories.toStringAsFixed(0)} kcal'),
                    controlAffinity: ListTileControlAffinity.leading,
                  );
                }),
                if (extraLogs.isNotEmpty) ...[
                  const Divider(),
                  ...extraLogs.map((log) {
                    return ListTile(
                      leading: const Icon(Icons.add, color: Colors.grey),
                      title: Text(log.food.name, style: const TextStyle(fontWeight: FontWeight.w500)),
                      subtitle: Text(
                          '${(log.food.calories * log.servings).toStringAsFixed(0)} kcal  •  ${(log.food.protein * log.servings).toStringAsFixed(1)}g protein'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                        onPressed: () => onDeleteFood(log.id!),
                      ),
                    );
                  }),
                ]
              ],
            ),
        ],
      ),
    );
  }
}

class AddFoodDialog extends StatefulWidget {
  final DateTime date;
  final String meal;

  const AddFoodDialog({super.key, required this.date, required this.meal});

  @override
  State<AddFoodDialog> createState() => _AddFoodDialogState();
}

class _AddFoodDialogState extends State<AddFoodDialog> {
  final dbHelper = DatabaseHelper();
  final _foodNameController = TextEditingController();
  final _servingsController = TextEditingController(text: '1');
  final _caloriesController = TextEditingController();
  final _proteinController = TextEditingController();

  List<Food> _allFoods = [];
  Food? _selectedFood;
  bool _isNewFood = false;

  @override
  void initState() {
    super.initState();
    dbHelper.getAllFoods().then((foods) {
      if (mounted) {
        setState(() { _allFoods = foods; });
      }
    });
  }

  @override
  void dispose() {
    _foodNameController.dispose();
    _servingsController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    super.dispose();
  }

  Future<void> _saveFoodLog() async {
    final servings = double.tryParse(_servingsController.text) ?? 1.0;
    if (_foodNameController.text.isEmpty) return;

    Food foodToSave;
    if (_isNewFood || _selectedFood == null || _selectedFood!.name != _foodNameController.text) {
      final calories = double.tryParse(_caloriesController.text) ?? 0;
      final protein = double.tryParse(_proteinController.text) ?? 0;
      if (calories == 0 || protein == 0) return;
      foodToSave = await dbHelper.getOrCreateFood(Food(
        name: _foodNameController.text, calories: calories, protein: protein));
    } else {
      foodToSave = _selectedFood!;
    }

    await dbHelper.addFoodLog(foodToSave.id!, widget.date, widget.meal, servings);
    
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Add Food to ${widget.meal}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Autocomplete<Food>(
              optionsBuilder: (textEditingValue) {
                if (textEditingValue.text.isEmpty) {
                  return const Iterable<Food>.empty();
                }
                return _allFoods.where((f) =>
                    f.name.toLowerCase().contains(textEditingValue.text.toLowerCase()));
              },
              displayStringForOption: (food) => food.name,
              fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                if (_foodNameController.text != controller.text) {
                  _foodNameController.text = controller.text;
                }
                return TextField(
                  controller: controller,
                  focusNode: focusNode,
                  decoration: const InputDecoration(labelText: 'Search or Create Food'),
                  onChanged: (text) {
                    if (_selectedFood != null && _selectedFood!.name != text) {
                      setState(() {
                        _selectedFood = null;
                        _isNewFood = true;
                      });
                    } else if (_allFoods.every((f) => f.name.toLowerCase() != text.toLowerCase())) {
                       setState(() { _isNewFood = true; });
                    }
                  },
                );
              },
              onSelected: (food) {
                setState(() {
                  _foodNameController.text = food.name;
                  _selectedFood = food;
                  _isNewFood = false;
                  _caloriesController.text = food.calories.toString();
                  _proteinController.text = food.protein.toString();
                });
              },
            ),
            if (_isNewFood || _selectedFood == null) ...[
              const SizedBox(height: 8),
              Text(_isNewFood ? "Creating new food entry:" : "Details for selected food:", style: Theme.of(context).textTheme.bodySmall),
              TextField(
                controller: _caloriesController,
                decoration: const InputDecoration(labelText: 'Calories per serving'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
              TextField(
                controller: _proteinController,
                decoration: const InputDecoration(labelText: 'Protein (g) per serving'),
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
              ),
            ],
            TextField(
              controller: _servingsController,
              decoration: const InputDecoration(labelText: 'Servings'),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Cancel')),
        ElevatedButton(onPressed: _saveFoodLog, child: const Text('Add to Log')),
      ],
    );
  }
}