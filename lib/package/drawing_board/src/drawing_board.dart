import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'drawing_controller.dart';
import 'helper/ex_value_builder.dart';
import 'helper/get_size.dart';
import 'paint_contents/circle.dart';
import 'paint_contents/eraser.dart';
import 'paint_contents/rectangle.dart';
import 'paint_contents/simple_line.dart';
import 'paint_contents/smooth_line.dart';
import 'paint_contents/straight_line.dart';
import 'painter.dart';
// Assuming Triangle and ImageContent are defined elsewhere, e.g., in paint_contents/
// import 'paint_contents/triangle.dart'; // Added for example
// import 'paint_contents/image_content.dart'; // Added for example

/// Default tools builder
typedef DefaultToolsBuilder =
    List<DefToolItem> Function(
      Type currType,
      DrawingController controller,
    );

class DrawingBoard extends StatefulWidget {
  const DrawingBoard({
    super.key,
    required this.background,
    this.controller,
    this.showDefaultActions = false,
    this.showDefaultTools = false,
    this.onPointerDown,
    this.onPointerMove,
    this.onPointerUp,
    this.clipBehavior = Clip.antiAlias,
    this.defaultToolsBuilder,
    this.boardClipBehavior = Clip.hardEdge,
    this.panAxis = PanAxis.free,
    this.boardBoundaryMargin,
    this.boardConstrained = false,
    this.maxScale = 20,
    this.minScale = 0.2,
    this.boardPanEnabled = true,
    this.boardScaleEnabled = true,
    this.boardScaleFactor = 200.0,
    this.onInteractionEnd,
    this.onInteractionStart,
    this.onInteractionUpdate,
    this.transformationController,
    this.alignment = Alignment.center,
  });

  final Widget background;
  final DrawingController? controller;
  final bool showDefaultActions;
  final bool showDefaultTools;
  final Function(PointerDownEvent)? onPointerDown;
  final Function(PointerMoveEvent)? onPointerMove;
  final Function(PointerUpEvent)? onPointerUp;
  final Clip clipBehavior;
  final DefaultToolsBuilder? defaultToolsBuilder;
  final Clip boardClipBehavior;
  final PanAxis panAxis;
  final EdgeInsets? boardBoundaryMargin;
  final bool boardConstrained;
  final double maxScale;
  final double minScale;
  final void Function(ScaleEndDetails)? onInteractionEnd;
  final void Function(ScaleStartDetails)? onInteractionStart;
  final void Function(ScaleUpdateDetails)? onInteractionUpdate;
  final bool boardPanEnabled;
  final bool boardScaleEnabled;
  final double boardScaleFactor;
  final TransformationController? transformationController;
  final AlignmentGeometry alignment;

  static List<DefToolItem> defaultTools(Type currType, DrawingController controller) {
    return <DefToolItem>[
      DefToolItem(isActive: currType == SimpleLine, icon: Icons.edit, onTap: controller.isBoardEnable ? () => controller.setPaintContent(SimpleLine()) : null),
      //DefToolItem(isActive: currType == SmoothLine, icon: Icons.brush, onTap: controller.isBoardEnable ? () => controller.setPaintContent(SmoothLine()) : null),
      DefToolItem(isActive: currType == StraightLine, icon: Icons.show_chart, onTap: controller.isBoardEnable ? () => controller.setPaintContent(StraightLine()) : null),
      DefToolItem(isActive: currType == Rectangle, icon: CupertinoIcons.stop, onTap: controller.isBoardEnable ? () => controller.setPaintContent(Rectangle()) : null),
      DefToolItem(isActive: currType == Circle, icon: CupertinoIcons.circle, onTap: controller.isBoardEnable ? () => controller.setPaintContent(Circle()) : null),
      //DefToolItem(isActive: currType == Eraser, icon: CupertinoIcons.bandage, onTap: controller.isBoardEnable ? () => controller.setPaintContent(Eraser()) : null),
    ];
  }

  static Widget buildDefaultActions(DrawingController controller, VoidCallback centerCallback) {
    return _DrawingBoardState().buildDefaultActions(controller, centerCallback);
  }

  static Widget buildDefaultTools(DrawingController controller, {DefaultToolsBuilder? defaultToolsBuilder, Axis axis = Axis.horizontal}) {
    return _DrawingBoardState().buildDefaultTools(controller, defaultToolsBuilder: defaultToolsBuilder, axis: axis);
  }

  @override
  State<DrawingBoard> createState() => _DrawingBoardState();
}

class _DrawingBoardState extends State<DrawingBoard> {
  late final DrawingController _controller;
  late final TransformationController _transformationController;
  bool _isInitialized = false;
  Size? _interactiveViewerViewportSize; // Stores the actual viewport size of InteractiveViewer

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? DrawingController();
    _transformationController = widget.transformationController ?? TransformationController();

    // Listen to drawConfig changes to center and scale when size becomes available
    _controller.drawConfig.addListener(() {
      if (!_isInitialized && _controller.drawConfig.value.size != null && _interactiveViewerViewportSize != null) {
        // Ensure both board size and IV viewport size are available
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _centerAndFitContent();
        });
      }
    });
  }

  @override
  void dispose() {
    if (widget.controller == null) {
      _controller.dispose();
    }
    if (widget.transformationController == null) {
      _transformationController.dispose();
    }
    super.dispose();
  }

  // Callback to capture the exact size of the InteractiveViewer's content area
  void _setInteractiveViewerViewportSize(Size? size) {
    if (_interactiveViewerViewportSize != size) {
      setState(() {
        _interactiveViewerViewportSize = size;
        // If the viewport size changes after initialization, recenter the content
        // Only recenter if both sizes are available
        if (_controller.drawConfig.value.size != null && _interactiveViewerViewportSize != null) {
          _centerAndFitContent();
        }
      });
    }
  }

  void _centerAndFitContent() {
    // Use the actual InteractiveViewer viewport size captured by GetSize
    final Size viewportSize = _interactiveViewerViewportSize ?? Size.zero;
    final Size? boardSize = _controller.drawConfig.value.size; // This is the exact logical size (e.g., 500x500)

    if (boardSize == null || viewportSize.width == 0 || viewportSize.height == 0) {
      if (kDebugMode) {
        debugPrint('Board size ($boardSize) or viewport size ($viewportSize) not available yet, waiting for update.');
      }
      return;
    }

    // --- CRITICAL CHANGE HERE ---
    // Calculate scale to make the board *fill* the viewport while maintaining aspect ratio.
    // This is equivalent to BoxFit.contain, whether scaling up or down.
    final double scaleX = viewportSize.width / boardSize.width;
    final double scaleY = viewportSize.height / boardSize.height;
    double initialScale = min(scaleX, scaleY); // Use the smaller ratio to ensure entire content is visible

    // Ensure the calculated scale is within the allowed min/max range
    initialScale = initialScale.clamp(widget.minScale, widget.maxScale);
    // --- END CRITICAL CHANGE ---

    // Calculate offsets to center the *scaled* board within the viewport
    final double scaledWidth = boardSize.width * initialScale;
    final double scaledHeight = boardSize.height * initialScale;
    final double offsetX = (viewportSize.width - scaledWidth) / 2;
    final double offsetY = (viewportSize.height - scaledHeight) / 2;

    // Apply the calculated transformation
    _transformationController.value = Matrix4.identity()
      ..translate(offsetX, offsetY) // Translate the content
      ..scale(initialScale); // Scale the content

    _isInitialized = true;

    if (kDebugMode) {
      debugPrint('Centered and scaled content: viewport=$viewportSize, board=$boardSize, initialScale=$initialScale, offset=($offsetX, $offsetY)');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        Widget content = Stack(
          children: [
            // GetSize captures the exact size of the InteractiveViewer's effective viewport
            GetSize(
              onChange: _setInteractiveViewerViewportSize,
              child: InteractiveViewer(
                maxScale: widget.maxScale,

                minScale: widget.minScale,
                // A reasonable boundary margin, e.g., 50% of the board's largest side
                // or a fixed large value to allow panning beyond edges.
                // Using maxScale * 100 as a placeholder if precise value is not known
                boundaryMargin: widget.boardBoundaryMargin ?? EdgeInsets.all(widget.maxScale * 100),
                clipBehavior: widget.boardClipBehavior,
                panAxis: widget.panAxis,
                constrained: widget.boardConstrained,
                onInteractionStart: widget.onInteractionStart,
                onInteractionUpdate: widget.onInteractionUpdate,
                onInteractionEnd: widget.onInteractionEnd,
                scaleFactor: widget.boardScaleFactor,
                panEnabled: widget.boardPanEnabled,
                scaleEnabled: widget.boardScaleEnabled,
                transformationController: _transformationController,
                child: _buildBoard, // This will be the exact-sized RepaintBoundary
              ),
            ),
            Positioned(
              bottom: 0, // Adjust this value to position above toolbars if needed
              left: 0,
              right: 0,
              child: Center(
                child: FloatingActionButton(
                  onPressed: _centerAndFitContent,
                  mini: true,
                  child: const Icon(Icons.center_focus_strong_outlined, color: Colors.white),
                ),
              ),
            ),
          ],
        );

        if (widget.showDefaultActions || widget.showDefaultTools) {
          content = Column(
            children: <Widget>[
              Expanded(child: content), // InteractiveViewer takes remaining space
              if (widget.showDefaultActions) buildDefaultActions(_controller, _centerAndFitContent),
              if (widget.showDefaultTools) buildDefaultTools(_controller, defaultToolsBuilder: widget.defaultToolsBuilder),
            ],
          );
        }

        return Listener(
          onPointerDown: (PointerDownEvent pde) => _controller.addFingerCount(pde.localPosition),
          onPointerUp: (PointerUpEvent pue) => _controller.reduceFingerCount(pue.localPosition),
          onPointerCancel: (PointerCancelEvent pce) => _controller.reduceFingerCount(pce.localPosition),
          child: content,
        );
      },
    );
  }

  // _buildBoard now correctly relies on its children to define its size
  Widget get _buildBoard {
    return RepaintBoundary(
      key: _controller.painterKey,
      child: ExValueBuilder<DrawConfig>(
        valueListenable: _controller.drawConfig,
        shouldRebuild: (DrawConfig p, DrawConfig n) => p.angle != n.angle || p.size != n.size,
        builder: (_, DrawConfig dc, Widget? child) {
          Widget c = child!;
          if (dc.size != null) {
            final bool isHorizontal = dc.angle.toDouble() % 2 == 0;
            final double maxSide = dc.size!.longestSide; // Consider max side for the square container
            if (!isHorizontal) {
              // This is for rotation; it ensures the rotated content fits in a square area
              // which then gets constrained by the SizedBox in _buildPainter.
              c = SizedBox(width: maxSide, height: maxSide, child: c);
            }
          }
          return Transform.rotate(angle: dc.angle * pi / 2, child: c);
        },
        child: Stack(
          alignment: Alignment.center, // Aligns _buildImage and _buildPainter within the Stack
          children: <Widget>[_buildImage, _buildPainter],
        ),
      ),
    );
  }

  // _buildImage captures the size of the background widget and sets it in the controller
  Widget get _buildImage => GetSize(
    onChange: (Size? size) => _controller.setBoardSize(size),
    child: widget.background, // This widget's size (e.g., 500x500) will determine the board's logical size
  );

  // _buildPainter uses the exact board size from the controller
  Widget get _buildPainter {
    return ExValueBuilder<DrawConfig>(
      valueListenable: _controller.drawConfig,
      shouldRebuild: (DrawConfig p, DrawConfig n) => p.size != n.size,
      builder: (_, DrawConfig dc, Widget? child) {
        // The SizedBox ensures the painter itself draws on an area of the exact board size
        return SizedBox(
          width: dc.size?.width,
          height: dc.size?.height,
          child: child,
        );
      },
      child: Painter(
        drawingController: _controller,
        onPointerDown: _controller.isBoardEnable ? widget.onPointerDown : null,
        onPointerMove: _controller.isBoardEnable ? widget.onPointerMove : null,
        onPointerUp: _controller.isBoardEnable ? widget.onPointerUp : null,
      ),
    );
  }

  Widget buildDefaultActions(DrawingController controller, VoidCallback centerCallback) {
    return Container(
      color: Theme.of(context).cardColor,
      alignment: Alignment.center,
      width: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.zero,
        child: Row(
          children: <Widget>[
            ValueListenableBuilder<DrawConfig>(
              valueListenable: controller.drawConfig,
              builder: (context, config, _) {
                return SizedBox(
                  height: 24,
                  width: 160,
                  child: Slider(
                    value: config.strokeWidth,
                    inactiveColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                    max: 50,
                    min: 1,
                    onChanged: controller.isBoardEnable ? (double v) => controller.setStyle(strokeWidth: v) : null,
                  ),
                );
              },
            ),
            IconButton(
              icon: Icon(
                CupertinoIcons.arrow_turn_up_left,
                color: controller.canUndo() ? null : Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
              ),
              onPressed: controller.isBoardEnable && controller.canUndo() ? () => controller.undo() : null,
            ),
            IconButton(
              icon: Icon(
                CupertinoIcons.arrow_turn_up_right,
                color: controller.canRedo() ? null : Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
              ),
              onPressed: controller.isBoardEnable && controller.canRedo() ? () => controller.redo() : null,
            ),
            IconButton(
              icon: const Icon(CupertinoIcons.rotate_right),
              onPressed: () => controller.turn(),
            ),
            IconButton(
              icon: const Icon(CupertinoIcons.trash),
              onPressed: controller.isBoardEnable ? () => controller.clear() : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget buildDefaultTools(
    DrawingController controller, {
    DefaultToolsBuilder? defaultToolsBuilder,
    Axis axis = Axis.horizontal,
  }) {
    return Container(
      color: Theme.of(context).cardColor,
      width: double.infinity,
      alignment: Alignment.center,
      child: SingleChildScrollView(
        scrollDirection: axis,
        padding: EdgeInsets.zero,
        child: ExValueBuilder<DrawConfig>(
          valueListenable: controller.drawConfig,
          shouldRebuild: (DrawConfig p, DrawConfig n) => p.contentType != n.contentType,
          builder: (_, DrawConfig dc, ___) {
            final Type currType = dc.contentType;
            final List<Widget> children = (defaultToolsBuilder?.call(currType, controller) ?? DrawingBoard.defaultTools(currType, controller)).map((DefToolItem item) => _DefToolItemWidget(item: item, controller: controller)).toList();

            return axis == Axis.horizontal ? Row(children: children) : Column(children: children);
          },
        ),
      ),
    );
  }
}

class DefToolItem {
  DefToolItem({
    required this.icon,
    required this.isActive,
    this.onTap,
    this.color,
    this.activeColor,
    this.iconSize,
  });

  final Function()? onTap;
  final bool isActive;
  final IconData icon;
  final double? iconSize;
  final Color? color;
  final Color? activeColor;
}

class _DefToolItemWidget extends StatelessWidget {
  const _DefToolItemWidget({required this.item, required this.controller});

  final DefToolItem item;
  final DrawingController controller;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: item.onTap,
      icon: Icon(
        item.icon,
        color: !controller.isBoardEnable
            ? Theme.of(context).colorScheme.onSurface.withOpacity(0.4)
            : item.isActive
            ? (item.activeColor ?? Theme.of(context).primaryColor)
            : item.color,
        size: item.iconSize,
      ),
    );
  }
}
