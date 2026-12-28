import 'dart:io';

import 'package:flutter/material.dart';

import '../services/mobile_sync.dart';

/// Bundled assets still work without a server. Uploaded images are immutable
/// and cached by their server-provided filename for later offline display.
class StoreImage extends StatefulWidget {
  const StoreImage(
    this.path, {
    super.key,
    required this.fit,
    this.cacheWidth,
    this.semanticLabel,
    this.alignment = Alignment.center,
    this.excludeFromSemantics = false,
  });
  final String path;
  final BoxFit fit;
  final Alignment alignment;
  final int? cacheWidth;
  final String? semanticLabel;
  final bool excludeFromSemantics;

  @override
  State<StoreImage> createState() => _StoreImageState();
}

class _StoreImageState extends State<StoreImage> {
  Future<File>? _file;
  @override
  void didUpdateWidget(StoreImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.path != oldWidget.path) _file = null;
  }

  @override
  Widget build(BuildContext context) {
    const missing = Center(child: Icon(Icons.image_not_supported_outlined));
    Widget render(ImageProvider provider) => Image(
      image: ResizeImage.resizeIfNeeded(widget.cacheWidth, null, provider),
      fit: widget.fit,
      alignment: widget.alignment,
      semanticLabel: widget.semanticLabel,
      excludeFromSemantics: widget.excludeFromSemantics,
      errorBuilder: (_, _, _) => missing,
    );
    if (!widget.path.startsWith('/uploads/')) {
      return render(AssetImage(widget.path));
    }
    return FutureBuilder<File>(
      key: ValueKey(widget.path),
      future: _file ??= MobileSync.instance.image(widget.path),
      builder: (_, snapshot) {
        if (snapshot.hasData) return render(FileImage(snapshot.requireData));
        if (snapshot.hasError) {
          return IconButton(
            onPressed: () => setState(() => _file = null),
            icon: const Icon(Icons.refresh),
          );
        }
        return const Center(child: CircularProgressIndicator.adaptive());
      },
    );
  }
}
