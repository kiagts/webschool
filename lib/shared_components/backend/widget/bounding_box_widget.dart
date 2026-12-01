import 'dart:math' as math;

import 'package:bounding_box/bounding_box.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

class BoundingBoxWidget extends StatefulWidget {
  final Widget child;
  final Offset? position;
  final Size? size;
  final bool enable;
  final ValueChanged<Map<String, dynamic>>? onChanged;

  const BoundingBoxWidget({
    super.key,
    required this.child,
    this.size,
    this.position,
    this.onChanged,
    this.enable = true,
  });

  @override
  State<BoundingBoxWidget> createState() => _BoundingBoxWidgetState();
}

class _BoundingBoxWidgetState extends State<BoundingBoxWidget> {
  late BoundingBoxController _controller;
  bool _isUpdatingFromOutside = false;

  @override
  void initState() {
    super.initState();
    _controller = BoundingBoxController(
      position: widget.position ?? const Offset(80, 220),
      size: _getValidSize(widget.size ?? const Size(100, 50)),
      strokeColor: Colors.grey,
      enable: widget.enable,
      enableRotate: false,
      customDecoration: BoxDecoration(
        border: Border.all(color: Colors.grey.withOpacity(0.6), width: 0.5),
      ),
      customHandleResize: const Icon(Remix.ri_rectangle_line, size: 12, color: Colors.grey),
      customHandleMove: const Icon(Remix.drag_move_2_line, size: 28, color: Colors.grey),
      customHandleRotate: const Icon(Remix.rotate_lock_line, size: 28, color: Colors.grey),
    );

    // MENGGUNAKAN ADD LISTENER AGAR AMAN DARI LIFECYCLE BUILD
    _controller.addListener(_onControllerChange);
  }

  Size _getValidSize(Size size) {
    // MENCEGAH CRASH: Ukuran tidak boleh minus
    return Size(math.max(0.0, size.width), math.max(0.0, size.height));
  }

  void _onControllerChange() {
    if (_isUpdatingFromOutside) return;

    // addPostFrameCallback MEMASTIKAN trigger UI hanya berjalan SETELAH Frame selesai di-render
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.onChanged != null && mounted) {
        widget.onChanged!({
          'size': _getValidSize(_controller.size),
          'position': _controller.position,
          'rotation': _controller.rotation,
        });
      }
    });
  }

  @override
  void didUpdateWidget(covariant BoundingBoxWidget oldWidget) {
    super.didUpdateWidget(oldWidget);

    Offset newPos = widget.position ?? _controller.position;
    Size newSize = _getValidSize(widget.size ?? _controller.size);

    // Update Bounding Box jika nilai dari luar (Slider Panel Kiri) diubah
    if ((newPos.dx - _controller.position.dx).abs() > 0.5 || (newPos.dy - _controller.position.dy).abs() > 0.5 || (newSize.width - _controller.size.width).abs() > 0.5 || (newSize.height - _controller.size.height).abs() > 0.5 || widget.enable != oldWidget.enable) {
      _isUpdatingFromOutside = true;
      _controller.update(
        newPosition: newPos,
        newSize: newSize,
        newEnable: widget.enable,
      );
      _isUpdatingFromOutside = false;
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onControllerChange);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BoundingBoxOverlay(
      controller: _controller,
      builder: (size, position, rotation) {
        return SizedBox(
          // PENCEGAHAN DOUBLE CHECK UNTUK UKURAN MINUS
          width: math.max(0.0, size.width),
          height: math.max(0.0, size.height),
          child: widget.child,
        );
      },
    );
  }
}
