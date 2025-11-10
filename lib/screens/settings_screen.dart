import 'package:flutter/material.dart';
import 'package:gym_tracker/data/database_helper.dart';
import 'package:gym_tracker/theme_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final dbHelper = DatabaseHelper();
  late final TextEditingController _caloriesController;
  late final TextEditingController _proteinController;

  @override
  void initState() {
    super.initState();
    _caloriesController = TextEditingController();
    _proteinController = TextEditingController();
    _loadSettings();
  }

  @override
  void dispose() {
    _caloriesController.dispose();
    _proteinController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _caloriesController.text = (prefs.getDouble('targetCalories') ?? 2500).toStringAsFixed(0);
    _proteinController.text = (prefs.getDouble('targetProtein') ?? 180).toStringAsFixed(0);
  }

  Future<void> _saveSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final calories = double.tryParse(_caloriesController.text) ?? 2500;
    final protein = double.tryParse(_proteinController.text) ?? 180;
    
    await prefs.setDouble('targetCalories', calories);
    await prefs.setDouble('targetProtein', protein);
    
    if (mounted) {
      FocusScope.of(context).unfocus(); // Dismiss keyboard
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Goals saved!'), backgroundColor: Colors.green),
      );
    }
  }

  void _showWipeDataConfirmation() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Erase All Data?'),
        content: const Text(
            'This action is irreversible. All your workout logs, measurements, and food entries will be permanently deleted.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await dbHelper.wipeDatabase();
              if (!mounted) return;
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('All data has been erased. Please restart the app.'),
                  backgroundColor: Colors.red,
                  duration: Duration(seconds: 5),
                ),
              );
            },
            child: const Text('Erase Everything', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

   @override
  Widget build(BuildContext context) {
    return Consumer<ThemeProvider>(
      builder: (context, themeProvider, child) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Settings'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              // --- Theme Settings ---
              ListTile(
                title: const Text('Dark Mode'),
                trailing: Switch(
                  value: themeProvider.themeMode == ThemeMode.dark,
                  onChanged: (value) {
                    themeProvider.toggleTheme(value);
                  },
                ),
              ),
              const Divider(),
              
              // --- NEW Nutrition Goal Settings ---
              const Text('Nutrition Goals', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.blueAccent)),
              const SizedBox(height: 8),
              TextField(
                controller: _caloriesController,
                decoration: const InputDecoration(
                  labelText: 'Daily Target Calories (kcal)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _proteinController,
                decoration: const InputDecoration(
                  labelText: 'Daily Target Protein (g)',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.number,
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _saveSettings,
                child: const Text('Save Goals'),
              ),
              const Divider(height: 32),

              // --- Danger Zone ---
              ListTile(
                title: const Text('Erase All Data', style: TextStyle(color: Colors.red)),
                subtitle: const Text('Reset the app to its initial state.'),
                onTap: _showWipeDataConfirmation,
              ),
            ],
          ),
        );
      },
    );
  }
}