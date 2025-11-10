import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

class PhotoViewerScreen extends StatefulWidget {
  final List<Map<String, dynamic>> photos;
  final int initialIndex;
  final bool showCaption; // <-- NEW PROPERTY

  const PhotoViewerScreen({
    super.key,
    required this.photos,
    required this.initialIndex,
    this.showCaption = true, // Default to true for progress photos
  });

  @override
  State<PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<PhotoViewerScreen> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: widget.initialIndex);
    _currentIndex = widget.initialIndex;
  }

  void onPageChanged(int index) {
    setState(() {
      _currentIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    final double bottomPadding = MediaQuery.of(context).viewPadding.bottom;

    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true, 
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          '${_currentIndex + 1} of ${widget.photos.length}',
          style: const TextStyle(color: Colors.white),
        ),
        centerTitle: true,
      ),
      body: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          PhotoViewGallery.builder(
            pageController: _pageController,
            itemCount: widget.photos.length,
            onPageChanged: onPageChanged,
            builder: (context, index) {
              final photoData = widget.photos[index];
              final imagePath = photoData['image_path'];
              final id = photoData['id'];

              return PhotoViewGalleryPageOptions(
                imageProvider: FileImage(File(imagePath)),
                minScale: PhotoViewComputedScale.contained,
                maxScale: PhotoViewComputedScale.covered * 2,
                heroAttributes: PhotoViewHeroAttributes(tag: 'photo_$id'),
              );
            },
            loadingBuilder: (context, event) => const Center(child: CircularProgressIndicator()),
          ),
          
          // THE FIX: Only show the caption if the flag is true
          if (widget.showCaption)
            Positioned(
              bottom: 20 + bottomPadding,
              left: 0,
              right: 0,
              child: Builder(
                builder: (context) {
                  final currentPhotoData = widget.photos[_currentIndex];
                  final date = DateTime.parse(currentPhotoData['date']);
                  final formattedDate = DateFormat.yMMMMd().format(date);

                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    margin: const EdgeInsets.symmetric(horizontal: 24),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.6),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      "This was you on\n$formattedDate",
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 16, height: 1.5),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}