import 'dart:math';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Added for TextInputFormatter
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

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
      DefToolItem(isActive: currType == SimpleLine, icon: Remix.pencil_line, onTap: controller.isBoardEnable ? () => controller.setPaintContent(SimpleLine()) : null),
      DefToolItem(isActive: currType == StraightLine, icon: Icons.show_chart, onTap: controller.isBoardEnable ? () => controller.setPaintContent(StraightLine()) : null),
      DefToolItem(isActive: currType == Rectangle, icon: Remix.checkbox_blank_line, onTap: controller.isBoardEnable ? () => controller.setPaintContent(Rectangle()) : null),
      DefToolItem(isActive: currType == Circle, icon: Remix.ri_circle_line, onTap: controller.isBoardEnable ? () => controller.setPaintContent(Circle()) : null),
    ];
  }

  @override
  State<DrawingBoard> createState() => _DrawingBoardState();
}

class _DrawingBoardState extends State<DrawingBoard> {
  late final DrawingController _controller;
  late final TransformationController _transformationController;
  bool _isInitialized = false;
  Size? _interactiveViewerViewportSize;

  @override
  void initState() {
    super.initState();
    _controller = widget.controller ?? DrawingController();
    _transformationController = widget.transformationController ?? TransformationController();

    _controller.drawConfig.addListener(() {
      if (!_isInitialized && _controller.drawConfig.value.size != null && _interactiveViewerViewportSize != null) {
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

  void _setInteractiveViewerViewportSize(Size? size) {
    if (_interactiveViewerViewportSize != size) {
      setState(() {
        _interactiveViewerViewportSize = size;
        if (_controller.drawConfig.value.size != null && _interactiveViewerViewportSize != null) {
          _centerAndFitContent();
        }
      });
    }
  }

  void _centerAndFitContent() {
    final Size viewportSize = _interactiveViewerViewportSize ?? Size.zero;
    final Size? boardSize = _controller.drawConfig.value.size;

    if (boardSize == null || viewportSize.width == 0 || viewportSize.height == 0) {
      return;
    }

    final double scaleX = viewportSize.width / boardSize.width;
    final double scaleY = viewportSize.height / boardSize.height;
    double initialScale = min(scaleX, scaleY);

    initialScale = initialScale.clamp(widget.minScale, widget.maxScale);

    final double scaledWidth = boardSize.width * initialScale;
    final double scaledHeight = boardSize.height * initialScale;
    final double offsetX = (viewportSize.width - scaledWidth) / 2;
    final double offsetY = (viewportSize.height - scaledHeight) / 2;

    _transformationController.value = Matrix4.identity()
      ..translate(offsetX, offsetY)
      ..scale(initialScale);

    _isInitialized = true;
  }

  /// Shows a modal dialog to manually configure stroke width
  void _showStrokeWidthModal(BuildContext context) {
    if (!_controller.isBoardEnable) return;

    final theme = Theme.of(context);
    double tempWidth = _controller.drawConfig.value.strokeWidth;
    final TextEditingController textController = TextEditingController(
      text: tempWidth.toStringAsFixed(1),
    );

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text(AppHelper.translate("brush_configuration")),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 1. Visual Preview
                  Container(
                    width: 100,
                    height: 100,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor,
                      border: Border.all(color: theme.dividerColor),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Container(
                      width: tempWidth,
                      height: tempWidth,
                      decoration: BoxDecoration(
                        color: _controller.drawConfig.value.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  // 2. Manual Input
                  TextField(
                    controller: textController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                    ],
                    decoration: const InputDecoration(
                      labelText: 'Size (px)',
                      border: OutlineInputBorder(),
                      suffixText: 'px',
                    ),
                    onChanged: (value) {
                      final val = double.tryParse(value);
                      if (val != null) {
                        setState(() {
                          tempWidth = val.clamp(1.0, 100.0);
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 20),

                  // 3. Slider in Modal
                  Row(
                    children: [
                      const Icon(Remix.pencil_ruler_2_line, size: 16),
                      Expanded(
                        child: Slider(
                          value: tempWidth.clamp(1.0, 50.0), // Visual slider cap
                          min: 1.0,
                          max: 50.0,
                          onChanged: (v) {
                            setState(() {
                              tempWidth = v;
                              textController.text = v.toStringAsFixed(1);
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(AppHelper.translate("cancel")),
                ),
                FilledButton(
                  onPressed: () {
                    _controller.setStyle(strokeWidth: tempWidth);
                    Navigator.pop(context);
                  },
                  child: Text(AppHelper.translate("apply_label")),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    Widget content = AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return GetSize(
          onChange: _setInteractiveViewerViewportSize,
          child: InteractiveViewer(
            maxScale: widget.maxScale,
            minScale: widget.minScale,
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
            child: _buildBoard,
          ),
        );
      },
    );

    Widget boardWithListener = Listener(
      onPointerDown: (PointerDownEvent pde) => _controller.addFingerCount(pde.localPosition),
      onPointerUp: (PointerUpEvent pue) => _controller.reduceFingerCount(pue.localPosition),
      onPointerCancel: (PointerCancelEvent pce) => _controller.reduceFingerCount(pce.localPosition),
      child: content,
    );

    if (widget.showDefaultActions || widget.showDefaultTools) {
      return Stack(
        children: [
          Positioned.fill(child: boardWithListener),

          if (isDesktop)
            Positioned(
              left: 24,
              top: 24,
              bottom: 24,
              child: Center(
                child: _buildUnifiedToolbar(isVertical: true),
              ),
            )
          else
            Positioned(
              bottom: 24,
              left: 16,
              right: 16,
              child: SafeArea(
                child: Center(
                  child: _buildUnifiedToolbar(isVertical: false),
                ),
              ),
            ),
        ],
      );
    }

    return boardWithListener;
  }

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
            final double maxSide = dc.size!.longestSide;
            if (!isHorizontal) {
              c = SizedBox(width: maxSide, height: maxSide, child: c);
            }
          }
          return Transform.rotate(angle: dc.angle * pi / 2, child: c);
        },
        child: Stack(
          alignment: Alignment.center,
          children: <Widget>[_buildImage, _buildPainter],
        ),
      ),
    );
  }

  Widget get _buildImage => GetSize(
    onChange: (Size? size) => _controller.setBoardSize(size),
    child: widget.background,
  );

  Widget get _buildPainter {
    return ExValueBuilder<DrawConfig>(
      valueListenable: _controller.drawConfig,
      shouldRebuild: (DrawConfig p, DrawConfig n) => p.size != n.size,
      builder: (_, DrawConfig dc, Widget? child) {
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

  // --- UNIFIED TOOLBAR ---
  Widget _buildUnifiedToolbar({required bool isVertical}) {
    final theme = Theme.of(context);

    // 1. Stroke Slider Section
    Widget sliderSection = ValueListenableBuilder<DrawConfig>(
      valueListenable: _controller.drawConfig,
      builder: (context, config, _) {
        // The Base Slider
        Widget baseSlider = SizedBox(
          width: 120, // Reduced slightly to fit text
          height: 24,
          child: SliderTheme(
            data: SliderThemeData(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
              activeTrackColor: theme.primaryColor,
              thumbColor: theme.primaryColor,
              inactiveTrackColor: theme.dividerColor,
            ),
            child: Slider(
              value: config.strokeWidth,
              max: 50,
              min: 1,
              onChanged: _controller.isBoardEnable ? (double v) => _controller.setStyle(strokeWidth: v) : null,
            ),
          ),
        );

        // The Value Indicator (Clickable)
        Widget valueIndicator = GestureDetector(
          onTap: () => _showStrokeWidthModal(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              color: theme.primaryColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              config.strokeWidth.toStringAsFixed(1),
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 10,
                fontWeight: FontWeight.bold,
                color: theme.primaryColor,
              ),
            ),
          ),
        );

        // Wrap slider in listener for alternative trigger (Long Press)
        Widget interactiveSlider = GestureDetector(
          onLongPress: () => _showStrokeWidthModal(context),
          child: baseSlider,
        );

        if (isVertical) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RotatedBox(quarterTurns: 3, child: interactiveSlider),
              const SizedBox(height: 4),
              valueIndicator,
            ],
          );
        } else {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              interactiveSlider,
              const SizedBox(width: 4),
              valueIndicator,
            ],
          );
        }
      },
    );

    // 2. Build Tool Items List
    return Container(
      constraints: isVertical ? const BoxConstraints(maxWidth: 64, maxHeight: 600) : const BoxConstraints(maxHeight: 56, maxWidth: 650),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: SingleChildScrollView(
        scrollDirection: isVertical ? Axis.vertical : Axis.horizontal,
        padding: const EdgeInsets.all(8),
        child: Flex(
          direction: isVertical ? Axis.vertical : Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Group 1: Stroke Size
            if (widget.showDefaultActions) ...[
              // We removed the fixed SizedBox(height: 120) and replaced with the dynamic sliderSection
              sliderSection,
              _buildDivider(isVertical, theme),

              // Group 2: History (Undo/Redo)
              _ActionIcon(
                icon: Remix.arrow_go_back_line,
                tooltip: 'Undo',
                onTap: _controller.isBoardEnable && _controller.canUndo() ? () => _controller.undo() : null,
                enable: _controller.canUndo(),
              ),
              _ActionIcon(
                icon: Remix.arrow_go_forward_line,
                tooltip: 'Redo',
                onTap: _controller.isBoardEnable && _controller.canRedo() ? () => _controller.redo() : null,
                enable: _controller.canRedo(),
              ),
              _buildDivider(isVertical, theme),
            ],

            // Group 3: Tools (Dynamic)
            if (widget.showDefaultTools)
              ExValueBuilder<DrawConfig>(
                valueListenable: _controller.drawConfig,
                shouldRebuild: (DrawConfig p, DrawConfig n) => p.contentType != n.contentType,
                builder: (_, DrawConfig dc, ___) {
                  final Type currType = dc.contentType;
                  final List<Widget> tools = (widget.defaultToolsBuilder?.call(currType, _controller) ?? DrawingBoard.defaultTools(currType, _controller)).map((DefToolItem item) => _DefToolItemWidget(item: item, controller: _controller)).toList();

                  return Flex(
                    direction: isVertical ? Axis.vertical : Axis.horizontal,
                    children: tools,
                  );
                },
              ),

            // Group 4: Canvas Ops (Center, Rotate, Clear)
            if (widget.showDefaultActions) ...[
              _buildDivider(isVertical, theme),
              _ActionIcon(
                icon: Remix.focus_3_line,
                tooltip: 'Re-Center',
                onTap: _centerAndFitContent,
                enable: true,
              ),
              _ActionIcon(
                icon: Remix.anticlockwise_2_line,
                tooltip: 'Rotate Canvas',
                onTap: () => _controller.turn(),
                enable: true,
              ),
              _ActionIcon(
                icon: Remix.delete_bin_line,
                tooltip: 'Clear All',
                onTap: _controller.isBoardEnable ? () => _controller.clear() : null,
                enable: _controller.isBoardEnable,
                isDestructive: true,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDivider(bool isVertical, ThemeData theme) {
    return Container(
      width: isVertical ? 24 : 1,
      height: isVertical ? 1 : 24,
      color: theme.dividerColor.withOpacity(0.5),
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
    );
  }
}

// --- HELPER WIDGETS ---
// (No changes to _ActionIcon, DefToolItem, or _DefToolItemWidget needed)
class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final bool enable;
  final bool isDestructive;
  final String? tooltip;

  const _ActionIcon({
    required this.icon,
    required this.onTap,
    required this.enable,
    this.isDestructive = false,
    this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip ?? '',
      child: IconButton(
        visualDensity: VisualDensity.compact,
        icon: Icon(
          icon,
          size: 20,
          color: !enable
              ? theme.disabledColor
              : isDestructive
              ? theme.colorScheme.error
              : theme.iconTheme.color,
        ),
        onPressed: onTap,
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
    final theme = Theme.of(context);
    final isEnabled = controller.isBoardEnable;

    return GestureDetector(
      onTap: item.onTap,
      child: Container(
        padding: const EdgeInsets.all(4),
        margin: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: item.isActive && isEnabled ? theme.primaryColor.withOpacity(0.1) : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: Icon(
          item.icon,
          size: item.iconSize ?? 20,
          color: !isEnabled
              ? theme.disabledColor
              : item.isActive
              ? (item.activeColor ?? theme.primaryColor)
              : (item.color ?? theme.iconTheme.color?.withOpacity(0.7)),
        ),
      ),
    );
  }
}
