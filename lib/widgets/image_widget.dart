import 'dart:convert';
import 'package:flutter/foundation.dart' show kIsWeb, Uint8List;
import 'package:flutter/material.dart';
import '../services/supabase_service.dart';

Widget buildDishImage({
  String? imageUrl,
  Uint8List? imageBytes,
  double width = 55,
  double height = 55,
  double borderRadius = 8,
}) {
  // I-limit ang decoded resolution para mas mabilis mag-load at hindi mabigat sa memory
  final int? decodedWidth = width.isFinite ? (width * 2).toInt() : null;

  Widget child;
  if (imageBytes != null && imageBytes.isNotEmpty) {
    child = Image.memory(
      imageBytes,
      width: width,
      height: height,
      fit: BoxFit.cover,
      cacheWidth: decodedWidth,
      gaplessPlayback: true,
      errorBuilder: (context, error, stackTrace) => _errorPlaceholder(width, height),
    );
  } else if (imageUrl != null && imageUrl.startsWith('data:image')) {
    // Kung naka-save offline bilang base64 data URI sa SQLite, i-decode pabalik sa image bytes
    try {
      final base64Part = imageUrl.split(',').last;
      final decodedBytes = base64Decode(base64Part);
      child = Image.memory(
        decodedBytes,
        width: width,
        height: height,
        fit: BoxFit.cover,
        cacheWidth: decodedWidth,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _errorPlaceholder(width, height),
      );
    } catch (_) {
      child = _errorPlaceholder(width, height);
    }
  } else if (imageUrl != null && imageUrl.isNotEmpty) {
    if (kIsWeb) {
      child = Image.network(
        imageUrl,
        width: width,
        height: height,
        fit: BoxFit.cover,
        cacheWidth: decodedWidth,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) => _errorPlaceholder(width, height),
      );
    } else {
      // Gumamit ng local disk/memory cache para makita pa rin ang picture kahit offline
      child = _CachedNetworkDishImage(
        imageUrl: imageUrl,
        width: width,
        height: height,
        decodedWidth: decodedWidth,
      );
    }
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
    // Soft warm cream placeholder background kapag walang picture o error
    color: const Color(0xFFF3EAE3),
    child: Icon(
      Icons.fastfood,
      size: width > 100 ? 50 : 26,
      // Warm caramel brown icon color ng placeholder
      color: const Color(0xFF9E7356),
    ),
  );
}

class _CachedNetworkDishImage extends StatefulWidget {
  final String imageUrl;
  final double width;
  final double height;
  final int? decodedWidth;

  const _CachedNetworkDishImage({
    required this.imageUrl,
    required this.width,
    required this.height,
    required this.decodedWidth,
  });

  @override
  State<_CachedNetworkDishImage> createState() => _CachedNetworkDishImageState();
}

class _CachedNetworkDishImageState extends State<_CachedNetworkDishImage> {
  late Future<Uint8List?> _bytesFuture;

  @override
  void initState() {
    super.initState();
    _bytesFuture = getCachedNetworkImage(widget.imageUrl);
  }

  @override
  void didUpdateWidget(covariant _CachedNetworkDishImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _bytesFuture = getCachedNetworkImage(widget.imageUrl);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Uint8List?>(
      future: _bytesFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Container(
            width: widget.width,
            height: widget.height,
            // Loading background color
            color: Colors.grey.shade200,
          );
        }
        final bytes = snapshot.data;
        if (bytes != null && bytes.isNotEmpty) {
          return Image.memory(
            bytes,
            width: widget.width,
            height: widget.height,
            fit: BoxFit.cover,
            cacheWidth: widget.decodedWidth,
            gaplessPlayback: true,
            errorBuilder: (context, error, stackTrace) =>
                _errorPlaceholder(widget.width, widget.height),
          );
        }
        return _errorPlaceholder(widget.width, widget.height);
      },
    );
  }
}
