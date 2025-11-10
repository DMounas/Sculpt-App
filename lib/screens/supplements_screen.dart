import 'package:flutter/material.dart';
import 'package:gym_tracker/data/database_helper.dart';
import 'package:gym_tracker/models/food.dart';
import 'package:gym_tracker/utils/snackbar_helper.dart';

class SupplementsScreen extends StatefulWidget {
  const SupplementsScreen({super.key});

  @override
  State<SupplementsScreen> createState() => _SupplementsScreenState();
}

class _SupplementsScreenState extends State<SupplementsScreen> {
  final dbHelper = DatabaseHelper();
  late Future<List<Map<String, dynamic>>> _supplementsFuture;

  @override
  void initState() {
    super.initState();
    _refreshSupplements();
  }

  void _refreshSupplements() {
    setState(() {
      _supplementsFuture = dbHelper.getSupplements();
    });
  }

  void _showAddSupplementDialog() {
    showDialog(
      context: context,
      builder: (context) => _AddSupplementDialog(
        onSave: (Map<String, dynamic> data) async {
          await dbHelper.addSupplement(data);
          if (mounted) Navigator.of(context).pop();
          _refreshSupplements();
        },
      ),
    );
  }

  void _logServing(Map<String, dynamic> supplement) async {
    double remaining = supplement['servings_remaining'] - 1;
    if (remaining < 0) remaining = 0;

    await dbHelper.updateSupplementServings(supplement['id'], remaining);

    final food = await dbHelper.getOrCreateFood(Food(
      name: supplement['name'],
      calories: supplement['calories_per_serving'],
      protein: supplement['protein_per_serving'],
    ));
    await dbHelper.addFoodLog(food.id!, DateTime.now(), 'Snacks', 1.0);

    // The reminder logic is now gone.

    if (mounted) {
      SnackbarHelper.showSnackbar(context, '1 serving of ${supplement['name']} logged!', SnackbarType.info);
    }
    _refreshSupplements();
  }
  
  void _deleteSupplement(int id) async {
    await dbHelper.deleteSupplement(id);
    
    // The call to cancel the notification is now gone.

    if (mounted) {
      SnackbarHelper.showSnackbar(context, 'Supplement removed.', SnackbarType.error);
    }
    _refreshSupplements();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Supplements'),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _supplementsFuture,
        builder: (context, snapshot) {
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          if (snapshot.data!.isEmpty) return const Center(child: Text('No supplements added yet.'));
          
          final supplements = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.all(8),
            itemCount: supplements.length,
            itemBuilder: (context, index) {
              final supplement = supplements[index];
              final double total = supplement['total_servings'];
              final double remaining = supplement['servings_remaining'];
              final double percentage = total > 0 ? remaining / total : 0;

              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(supplement['name'], style: Theme.of(context).textTheme.titleMedium),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                            onPressed: () => _deleteSupplement(supplement['id']),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        value: percentage,
                        minHeight: 10,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      const SizedBox(height: 8),
                      Text('${remaining.toStringAsFixed(0)} / ${total.toStringAsFixed(0)} servings remaining'),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          onPressed: () => _logServing(supplement),
                          child: const Text('Log 1 Serving'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddSupplementDialog,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _AddSupplementDialog extends StatefulWidget {
  final Function onSave;
  const _AddSupplementDialog({required this.onSave});

  @override
  State<_AddSupplementDialog> createState() => _AddSupplementDialogState();
}

class _AddSupplementDialogState extends State<_AddSupplementDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _totalServingsController = TextEditingController();
  final _caloriesController = TextEditingController();
  final _proteinController = TextEditingController();

  void _save() {
    if (_formKey.currentState!.validate()) {
      final data = {
        'name': _nameController.text,
        'total_servings': double.parse(_totalServingsController.text),
        'servings_remaining': double.parse(_totalServingsController.text),
        'calories_per_serving': double.tryParse(_caloriesController.text) ?? 0.0,
        'protein_per_serving': double.tryParse(_proteinController.text) ?? 0.0,
      };
      widget.onSave(data);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add New Supplement'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(controller: _nameController, decoration: const InputDecoration(labelText: 'Supplement Name'), validator: (v) => v!.isEmpty ? 'Required' : null),
              TextFormField(controller: _totalServingsController, decoration: const InputDecoration(labelText: 'Total Servings'), keyboardType: TextInputType.number, validator: (v) => v!.isEmpty ? 'Required' : null),
              TextFormField(controller: _caloriesController, decoration: const InputDecoration(labelText: 'Calories per serving'), keyboardType: TextInputType.number),
              TextFormField(controller: _proteinController, decoration: const InputDecoration(labelText: 'Protein (g) per serving'), keyboardType: TextInputType.number),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        ElevatedButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}