import 'dart:io';
import 'package:flutter/material.dart';
import 'package:gym_tracker/data/database_helper.dart';
import 'package:gym_tracker/screens/measurement_log_screen.dart';
import 'package:gym_tracker/screens/photo_viewer_screen.dart';
import 'package:gym_tracker/screens/progress_photos_screen.dart';
import 'package:gym_tracker/screens/settings_screen.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:gym_tracker/utils/snackbar_helper.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:gym_tracker/screens/supplements_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final dbHelper = DatabaseHelper();
  final _nameController = TextEditingController();
  final _ageController = TextEditingController();
  String? _profileImagePath;
  bool _isEditing = false;
  late Future<Map<String, dynamic>> _latestMeasurementsFuture;
  final Object _profilePicHeroTag = Object();

  @override
  void initState() {
    super.initState();
    _loadProfileData();
    _refreshLatestMeasurements();
  }

  Future<void> _loadProfileData() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _nameController.text = prefs.getString('userName') ?? '';
      _ageController.text = prefs.getString('userAge') ?? '';
      _profileImagePath = prefs.getString('profileImagePath');
      _isEditing = _nameController.text.isEmpty;
    });
  }

  Future<void> _saveProfileData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('userName', _nameController.text);
    await prefs.setString('userAge', _ageController.text);
    if (!mounted) return;
    
    // THE FIX: Replace the old SnackBar with our new helper
    SnackbarHelper.showSnackbar(context, 'Profile Saved!', SnackbarType.info);
    
    setState(() { _isEditing = false; });
    FocusScope.of(context).unfocus();
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 50);
    if (image != null) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('profileImagePath', image.path);
      setState(() {
        _profileImagePath = image.path;
      });
    }
  }

  void _refreshLatestMeasurements() {
    setState(() {
      _latestMeasurementsFuture = dbHelper.getLatestMeasurements();
    });
  }
   @override
  void dispose() {
    _nameController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('My Profile'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const SettingsScreen()),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        if (_profileImagePath != null) {
                          // THE FIX IS HERE. We now pass the 'photos' parameter.
                          // We create a temporary map to match the expected structure.
                          final photoData = [{
                            'id': _profilePicHeroTag, // Use the unique object for the tag
                            'image_path': _profileImagePath!,
                            'date': DateTime.now().toIso8601String(), // Date is required, use now()
                          }];
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => PhotoViewerScreen(
                                photos: photoData,
                                initialIndex: 0,
                                showCaption: false,
                              ),
                            ),
                          );
                        } else {
                          _pickImage();
                        }
                      },
                      child: Hero(
                        tag: 'photo_${_profileImagePath ?? _profilePicHeroTag}',
                        child: CircleAvatar(
                          radius: 40,
                          backgroundColor: Colors.grey.shade300,
                          backgroundImage: _profileImagePath != null
                              ? FileImage(File(_profileImagePath!))
                              : null,
                          child: _profileImagePath == null
                              ? const Icon(Icons.camera_alt, size: 30, color: Colors.white70)
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _isEditing
                          ? Column(
                              children: [
                                TextField(
                                    controller: _nameController,
                                    decoration: const InputDecoration(labelText: 'Name')),
                                TextField(
                                    controller: _ageController,
                                    decoration: const InputDecoration(labelText: 'Age'),
                                    keyboardType: TextInputType.number),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Name', style: TextStyle(color: Colors.grey)),
                                  subtitle: Text(
                                    _nameController.text.isNotEmpty ? _nameController.text : 'Not Set',
                                    style: Theme.of(context).textTheme.titleMedium,
                                  ),
                                ),
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Age', style: TextStyle(color: Colors.grey)),
                                  subtitle: Text(
                                    _ageController.text.isNotEmpty ? _ageController.text : 'Not Set',
                                    style: Theme.of(context).textTheme.titleMedium,
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: () {
                if (_isEditing) {
                  _saveProfileData();
                } else {
                  setState(() {
                    _isEditing = true;
                  });
                }
              },
              icon: Icon(_isEditing ? Icons.save_alt_outlined : Icons.edit_outlined),
              label: Text(_isEditing ? 'Save Profile' : 'Edit Profile'),
            ),
            const Divider(height: 32),
            Text(
              "Latest Measurements",
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            FutureBuilder<Map<String, dynamic>>(
              future: _latestMeasurementsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Text('No measurements logged yet.');
                }
                final latest = snapshot.data!;
                
                return GridView.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 200,
                    mainAxisExtent: 100,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                  ),
                  itemCount: 8,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemBuilder: (context, index) {
                    switch (index) {
                      case 0: return _buildMeasurementCard(title: 'Weight', data: latest['weight'], unit: 'kg');
                      case 1: return _buildMeasurementCard(title: 'Height', data: latest['height'], unit: 'cm');
                      case 2: return _buildMeasurementCard(title: 'BMI', data: latest['bmi'], unit: '');
                      case 3: return _buildMeasurementCard(title: 'Body Fat', data: latest['body_fat_percentage'], unit: '%');
                      case 4: return _buildMeasurementCard(title: 'Chest', data: latest['chest'], unit: 'in');
                      case 5: return _buildMeasurementCard(title: 'Waist', data: latest['waist'], unit: 'in');
                      case 6: return _buildMeasurementCard(title: 'Shoulders', data: latest['shoulders'], unit: 'in');
                      case 7: return _buildMeasurementCard(title: 'Biceps', data: latest['biceps'], unit: 'in');
                      default: return const SizedBox.shrink();
                    }
                  },
                );
              },
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              icon: const Icon(Icons.history),
              label: const Text("Log New Measurements / View History"),
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const MeasurementLogScreen()),
                );
                _refreshLatestMeasurements();
              },
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_library),
              label: const Text("View Progress Photos"),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const ProgressPhotosScreen()),
                );
              },
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.science_outlined),
              label: const Text("Track Supplements"),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const SupplementsScreen()),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMeasurementCard({required String title, Map<String, dynamic>? data, required String unit}) {
    final value = data != null ? data[title.toLowerCase().replaceAll(' ', '_')] : 'N/A';
    final date = data != null ? DateFormat('d MMM yy').format(DateTime.parse(data['date'])) : '';

    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(title, style: Theme.of(context).textTheme.bodyMedium),
            const Spacer(),
            Text('$value ${unit.isNotEmpty ? unit : ''}'.trim(),
                style: Theme.of(context).textTheme.titleMedium),
            if (date.isNotEmpty)
              Text(date, style: Theme.of(context).textTheme.bodySmall ?? const TextStyle(fontSize: 12)),
          ],
        ),
      ),
    );
  }
}