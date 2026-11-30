import 'dart:typed_data';
import 'package:flutter/material.dart';

Widget buildDishImage({
  String? imageUrl,
  Uint8List? imageBytes,
  double width = 55,
  double height = 55,
  double borderRadius = 8,
}) {
  Widget child;
  if (imageBytes != null && imageBytes.isNotEmpty) {
    child = Image.memory(
      imageBytes,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => _errorPlaceholder(width, height),
    );
  } else if (imageUrl != null && imageUrl.isNotEmpty) {
    child = Image.network(
      imageUrl,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => _errorPlaceholder(width, height),
      loadingBuilder: (context, widget, loadingProgress) {
        if (loadingProgress == null) return widget;
        return Container(
          width: width,
          height: height,
          // Loading background color
          color: Colors.grey.shade200,
          child: const Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        );
      },
    );
  } else {
    child = _errorPlaceholder(width, height);
  }

  return ClipRRect(
    borderRadius: BorderRadius.circular(borderRadius),
    child: SizedBox(
      width: width,
      height: height,
      child: child,
    ),
  );
}

Widget _errorPlaceholder(double width, double height) {
  return Container(
    width: width,
    height: height,
    // Placeholder background color kapag walang picture o error
    color: Colors.orange.shade100,
    child: Icon(
      Icons.fastfood,
      size: width > 100 ? 50 : 26,
      // Icon color ng placeholder
      color: Colors.orange,
    ),
  );
}
