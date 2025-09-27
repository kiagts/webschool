import 'dart:async';
import 'package:bounding_box/bounding_box.dart';
import 'package:flutter/material.dart';
import 'package:remixicon_updated/remixicon_updated.dart';

class BoundingBoxWidget extends StatefulWidget {
  final Widget child;
  final Offset? position;
  final Size? size;
  final bool enable;
  final ValueChanged<Map<String, dynamic>>? onChanged; // Callback for size, position, rotation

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
  //late BoundingBoxController boundingBoxController;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    // boundingBoxController = BoundingBoxController(
    //   position: widget.position ?? const Offset(80, 220),
    //   size: widget.size ?? const Size(660, 440),
    //   strokeColor: Colors.grey,
    //   enable: true,
    //   enableRotate: false,
    //   customDecoration: BoxDecoration(
    //     border: Border.all(color: Colors.grey.withOpacity(0.6), width: 0.5),
    //   ),
    //   customHandleResize: const Icon(Remix.ri_rectangle_line, size: 12, color: Colors.grey),
    //   customHandleMove: const Icon(Remix.drag_move_2_line, size: 28, color: Colors.grey),
    //   customHandleRotate: const Icon(Remix.rotate_lock_line, size: 28, color: Colors.grey),
    // );
    //
    // boundingBoxController.addListener(() {
    //   if (_debounceTimer?.isActive == true) return;
    //   // Cancel any existing timer
    //   _debounceTimer?.cancel();
    //   // Start a new timer to debounce the callback
    //   // _debounceTimer = Timer(const Duration(milliseconds: 1000), () {
    //   //   // Call the onChanged callback with size, position, and rotation
    //     if (widget.onChanged != null) {
    //       widget.onChanged!({
    //         'size': boundingBoxController.size,
    //         'position': boundingBoxController.position,
    //         'rotation': boundingBoxController.rotation,
    //       });
    //     }
    //   });
    // });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    //boundingBoxController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BoundingBoxOverlay(
      controller: BoundingBoxController(
        position: widget.position ?? const Offset(80, 220),
        size: widget.size ?? const Size(660, 440),
        strokeColor: Colors.grey,
        enable: widget.enable,
        enableRotate: false,

        customDecoration: BoxDecoration(
          border: Border.all(color: Colors.grey.withOpacity(0.6), width: 0.5),
        ),
        customHandleResize: const Icon(Remix.ri_rectangle_line, size: 12, color: Colors.grey),
        customHandleMove: const Icon(Remix.drag_move_2_line, size: 28, color: Colors.grey),
        customHandleRotate: const Icon(Remix.rotate_lock_line, size: 28, color: Colors.grey),
      ),
      builder: (size, position, rotation) {
        if (_debounceTimer?.isActive != true) {
          _debounceTimer?.cancel();
          if (widget.onChanged != null) {
            widget.onChanged!({
              'size': size,
              'position': position,
              'rotation': rotation,
            });
          }
        }
        return SizedBox(
          width: size.width,
          height: size.height,
          child: widget.child,
        );
      },
    );
  }
}
