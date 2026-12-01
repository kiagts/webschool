import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class WebImageCropperDialog extends StatefulWidget {
  final Uint8List imageBytes;
  final double? initialAspectRatio;

  const WebImageCropperDialog({
    super.key,
    required this.imageBytes,
    this.initialAspectRatio,
  });

  static Future<Uint8List?> show(
    BuildContext context, {
    required Uint8List imageBytes,
    double? initialAspectRatio,
  }) {
    return showDialog<Uint8List>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (_) => WebImageCropperDialog(
        imageBytes: imageBytes,
        initialAspectRatio: initialAspectRatio,
      ),
    );
  }

  @override
  State<WebImageCropperDialog> createState() => _WebImageCropperDialogState();
}

class _WebImageCropperDialogState extends State<WebImageCropperDialog> {
  final CropController _cropController = CropController();
  late final ValueNotifier<double?> _aspectRatioNotifier;
  final ValueNotifier<bool> _isCroppingNotifier = ValueNotifier<bool>(false);

  final List<({String label, double? ratio})> _ratios = const [
    (label: 'free', ratio: null),
    (label: '1:1', ratio: 1.0),
    (label: '4:3', ratio: 4 / 3),
    (label: '16:9', ratio: 16 / 9),
  ];

  @override
  void initState() {
    super.initState();
    _aspectRatioNotifier = ValueNotifier<double?>(widget.initialAspectRatio);
  }

  @override
  void dispose() {
    _aspectRatioNotifier.dispose();
    _isCroppingNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final bool isDark = theme.brightness == Brightness.dark;

    final Color surfaceBg = isDark ? const Color(0xFF1E202B) : Colors.white;
    final Color softBg = isDark ? Colors.white.withValues(alpha: 0.06) : colorScheme.primary.withValues(alpha: 0.05);

    return Dialog(
      backgroundColor: surfaceBg,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Compact Header (tanpa divider)
              Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.crop_rounded,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    AppHelper.translate('crop_image').toSentenceCase(),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                    ),
                  ),
                  const Spacer(),
                  ValueListenableBuilder<bool>(
                    valueListenable: _isCroppingNotifier,
                    builder: (_, isCropping, __) => InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: isCropping ? null : () => Navigator.of(context).pop(null),
                      child: Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: softBg,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.65),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Crop Area
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    color: softBg,
                    child: Stack(
                      children: [
                        Crop(
                          image: widget.imageBytes,
                          controller: _cropController,
                          aspectRatio: widget.initialAspectRatio,
                          baseColor: Colors.transparent,
                          maskColor: Colors.black.withValues(alpha: 0.42),
                          radius: 8,
                          onCropped: (CropResult result) {
                            if (!mounted) return;
                            switch (result) {
                              case CropSuccess(:final croppedImage):
                                Navigator.of(context).pop(croppedImage);
                              case CropFailure(:final cause):
                                debugPrint('Web crop failed: $cause');
                                _isCroppingNotifier.value = false;
                            }
                          },
                        ),
                        ValueListenableBuilder<bool>(
                          valueListenable: _isCroppingNotifier,
                          builder: (_, isCropping, __) {
                            if (!isCropping) return const SizedBox.shrink();
                            return Container(
                              color: Colors.black.withValues(alpha: 0.30),
                              child: Center(
                                child: SizedBox(
                                  width: 26,
                                  height: 26,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                    color: colorScheme.primary,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // Bottom Bar: Compact Aspect Ratio Pills + Actions dalam satu baris rapi
              ValueListenableBuilder<bool>(
                valueListenable: _isCroppingNotifier,
                builder: (_, isCropping, __) {
                  return Row(
                    children: [
                      // Soft Segmented Ratio Pills (tanpa border)
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: softBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: ValueListenableBuilder<double?>(
                          valueListenable: _aspectRatioNotifier,
                          builder: (_, activeRatio, __) {
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: _ratios.map((item) {
                                final bool isSelected = activeRatio == item.ratio;
                                final String label = item.ratio == null ? AppHelper.translate(item.label).toSentenceCase() : item.label;

                                return GestureDetector(
                                  onTap: isCropping
                                      ? null
                                      : () {
                                          _aspectRatioNotifier.value = item.ratio;
                                          _cropController.aspectRatio = item.ratio;
                                        },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected ? (isDark ? colorScheme.primary.withValues(alpha: 0.22) : Colors.white) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(7),
                                      boxShadow: isSelected && !isDark
                                          ? [
                                              BoxShadow(
                                                color: Colors.black.withValues(alpha: 0.06),
                                                blurRadius: 4,
                                                offset: const Offset(0, 1),
                                              ),
                                            ]
                                          : null,
                                    ),
                                    child: Text(
                                      label,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                        color: isSelected ? colorScheme.primary : theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.65),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            );
                          },
                        ),
                      ),

                      const Spacer(),

                      // Action Buttons
                      TextButton(
                        onPressed: isCropping ? null : () => Navigator.of(context).pop(null),
                        style: TextButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          minimumSize: const Size(0, 34),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        child: Text(
                          AppHelper.translate('cancel').toSentenceCase(),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: theme.textTheme.bodyMedium?.color?.withValues(alpha: 0.7),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      FilledButton(
                        onPressed: isCropping
                            ? null
                            : () {
                                _isCroppingNotifier.value = true;
                                _cropController.crop();
                              },
                        style: FilledButton.styleFrom(
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          minimumSize: const Size(0, 34),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        child: Text(
                          AppHelper.translate('crop').toSentenceCase(),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
