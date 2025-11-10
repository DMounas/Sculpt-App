import 'package:flutter/material.dart';

// An enum to define the type of message we want to show
enum SnackbarType { success, error, info }

class SnackbarHelper {
  static void showSnackbar(BuildContext context, String message, SnackbarType type) {
    // Clear any existing snackbars to avoid them stacking up
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    Color backgroundColor;
    switch (type) {
      case SnackbarType.success:
        backgroundColor = Colors.green;
        break;
      case SnackbarType.error:
        backgroundColor = Colors.redAccent;
        break;
      case SnackbarType.info:
      default:
        // A neutral, dark color for general info
        backgroundColor = Colors.black87;
        break;
    }

    final snackbar = SnackBar(
      content: Text(message),
      backgroundColor: backgroundColor,
      duration: const Duration(seconds: 2), // A consistent, shorter duration
      behavior: SnackBarBehavior.floating, // A more modern, floating style
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10.0),
      ),
    );

    ScaffoldMessenger.of(context).showSnackBar(snackbar);
  }
}