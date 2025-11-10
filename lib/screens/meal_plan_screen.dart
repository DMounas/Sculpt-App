import 'package:flutter/material.dart';
import 'package:gym_tracker/data/database_helper.dart';

class MealPlanScreen extends StatefulWidget {
  const MealPlanScreen({super.key});

  @override
  State<MealPlanScreen> createState() => _MealPlanScreenState();
}

class _MealPlanScreenState extends State<MealPlanScreen> {
  final dbHelper = DatabaseHelper();
  late Future<Map<String, List<Map<String, dynamic>>>> _mealPlanFuture;

  @override
  void initState() {
    super.initState();
    _refreshMealPlan();
  }

  void _refreshMealPlan() {
    setState(() {
      _mealPlanFuture = dbHelper.getMealPlan();
    });
  }

  void _showAddItemDialog(String meal) {
    final nameController = TextEditingController();
    final servingsController = TextEditingController(text: '1');
    final caloriesController = TextEditingController();
    final proteinController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Add Item to $meal Plan'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameController, decoration: const InputDecoration(labelText: 'Food Name')),
              TextField(controller: servingsController, decoration: const InputDecoration(labelText: 'Servings'), keyboardType: TextInputType.number),
              TextField(controller: caloriesController, decoration: const InputDecoration(labelText: 'Calories per serving'), keyboardType: TextInputType.number),
              TextField(controller: proteinController, decoration: const InputDecoration(labelText: 'Protein (g) per serving'), keyboardType: TextInputType.number),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final name = nameController.text;
              final servings = double.tryParse(servingsController.text) ?? 1.0;
              final calories = double.tryParse(caloriesController.text) ?? 0.0;
              final protein = double.tryParse(proteinController.text) ?? 0.0;

              if (name.isNotEmpty && calories > 0 && protein > 0) {
                await dbHelper.addMealPlanItem(meal, name, servings, calories, protein);
                if (mounted) Navigator.of(context).pop();
                _refreshMealPlan();
              }
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  void _deleteItem(int id) async {
    await dbHelper.deleteMealPlanItem(id);
    _refreshMealPlan();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Meal Plan'),
      ),
      body: FutureBuilder<Map<String, List<Map<String, dynamic>>>>(
        future: _mealPlanFuture,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final mealPlan = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(16.0),
            children: mealPlan.keys.map((meal) {
              final items = mealPlan[meal]!;
              return Card(
                margin: const EdgeInsets.symmetric(vertical: 8.0),
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(meal, style: Theme.of(context).textTheme.titleLarge),
                          IconButton(
                            icon: const Icon(Icons.add_circle, color: Colors.green),
                            onPressed: () => _showAddItemDialog(meal),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    if (items.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16.0),
                        child: Text('No items in this plan.', style: TextStyle(color: Colors.grey)),
                      )
                    else
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: items.length,
                        itemBuilder: (context, index) {
                          final item = items[index];
                          return ListTile(
                            title: Text(item['food_name']),
                            subtitle: Text('${item['servings']} serving(s)  •  ${item['calories']} kcal, ${item['protein']}g protein'),
                            trailing: IconButton(
                              icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                              onPressed: () => _deleteItem(item['id']),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}