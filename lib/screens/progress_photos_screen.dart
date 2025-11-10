import 'dart:io';
import 'package:flutter/material.dart';
import 'package:gym_tracker/data/database_helper.dart';
import 'package:gym_tracker/screens/photo_viewer_screen.dart'; // <-- IMPORT THE NEW SCREEN
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';

class ProgressPhotosScreen extends StatefulWidget {
  const ProgressPhotosScreen({super.key});

  @override
  State<ProgressPhotosScreen> createState() => _ProgressPhotosScreenState();
}

class _ProgressPhotosScreenState extends State<ProgressPhotosScreen> {
  final dbHelper = DatabaseHelper();
  late Future<List<Map<String, dynamic>>> _photosFuture;

  @override
  void initState() {
    super.initState();
    _refreshPhotos();
  }

  void _refreshPhotos() {
    setState(() {
      _photosFuture = dbHelper.getProgressPhotos();
    });
  }

 Future<void> _addPhoto() async {
    // THE FIX: First, we ask for the date
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );

    // If the user cancels the date picker, do nothing.
    if (pickedDate == null) return;

    final ImagePicker picker = ImagePicker();
    final XFile? image = await picker.pickImage(source: ImageSource.gallery, imageQuality: 80);

    if (image != null) {
      // Now, save the photo with the date the user selected
      await dbHelper.addProgressPhoto(image.path, pickedDate);
      _refreshPhotos();
    }
  }

  void _deletePhoto(int id, String path) async {
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
    await dbHelper.deleteProgressPhoto(id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo deleted'), backgroundColor: Colors.redAccent),
      );
    }
    _refreshPhotos();
  }

  void _showDeleteConfirmation(int id, String path) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Photo?'),
        content: const Text('Are you sure you want to permanently delete this photo?'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _deletePhoto(id, path);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Progress Photos'),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _photosFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(
              child: Text(
                'No photos yet.\nTap the "+" button to add your first one!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 18, color: Colors.grey),
              ),
            );
          }
          final photos = snapshot.data!;
          // Create a list of all image paths to pass to the viewer
          photos.map((p) => p['image_path'] as String).toList();

          return GridView.builder(
            padding: const EdgeInsets.all(8.0),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 8.0,
              mainAxisSpacing: 8.0,
            ),
            itemCount: photos.length,
            itemBuilder: (context, index) {
              final photo = photos[index];
              final date = DateFormat.yMMMd().format(DateTime.parse(photo['date']));
              final imagePath = photo['image_path'];
              final id = photo['id'];

              return GridTile(
                footer: GridTileBar(
                  backgroundColor: Colors.black45,
                  title: Text(date),
                ),
                child: InkWell(
                  onLongPress: () => _showDeleteConfirmation(id, imagePath),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PhotoViewerScreen(
                          photos: photos, // Pass the full photo data
                          initialIndex: index,
                        ),
                      ),
                    );
                  },
                  child: Hero(
                    // THE FIX: The tag is now the unique ID from the database.
                    tag: 'photo_$id',
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      elevation: 4,
                      child: Image.file(
                        File(imagePath),
                        fit: BoxFit.cover,
                        frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
                          if (wasSynchronouslyLoaded) return child;
                          return AnimatedSwitcher(
                            duration: const Duration(milliseconds: 200),
                            child: frame != null ? child : const Center(child: CircularProgressIndicator()),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) {
                          return const Center(
                            child: Icon(Icons.error_outline, color: Colors.red, size: 40),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addPhoto,
        tooltip: 'Add Photo',
        child: const Icon(Icons.add_a_photo),
      ),
    );
  }
}