import 'package:material_ui/material_ui.dart';

/// A picture full screen with pinch zoom; a double tap toggles the zoom.
/// Used for crops of the eBook view and pictures of eBooks.
class ImageZoomScreen extends StatefulWidget {
  const new({required this.image, this.semanticLabel, super.key});

  final ImageProvider image;
  final String? semanticLabel;

  @override
  State<ImageZoomScreen> createState() => _ImageZoomScreenState();
}

class _ImageZoomScreenState extends State<ImageZoomScreen> {
  final _controller = TransformationController();
  TapDownDetails? _doubleTap;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggleZoom() {
    if (_controller.value != Matrix4.identity()) {
      _controller.value = Matrix4.identity();
      return;
    }
    final p = _doubleTap?.localPosition ?? Offset.zero;
    _controller.value = Matrix4.identity()
      ..translateByDouble(-p.dx * 1.5, -p.dy * 1.5, 0, 1)
      ..scaleByDouble(2.5, 2.5, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: GestureDetector(
        onDoubleTapDown: (d) => _doubleTap = d,
        onDoubleTap: _toggleZoom,
        child: InteractiveViewer(
          transformationController: _controller,
          maxScale: 8,
          child: Center(
            child: Image(
              image: widget.image,
              semanticLabel: widget.semanticLabel,
            ),
          ),
        ),
      ),
    );
  }
}
