import 'dart:math' as math;

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/setting/id_card_template_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../utils/services/storage_service.dart';
import '../controllers/student_id_card_print_controller.dart';

/// CustomPainter untuk menggambar QR Code 2D maupun Barcode 1D (Code-128) di Preview Canvas
/// menggunakan algoritma `pw.Barcode` yang 100% sama persis dengan generator PDF!
class _VectorQrCodePainter extends CustomPainter {
  final String data;
  final Color color;
  final bool isBarcode;

  const _VectorQrCodePainter({
    required this.data,
    required this.color,
    this.isBarcode = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    try {
      final pw.Barcode generator = isBarcode ? pw.Barcode.code128() : pw.Barcode.qrCode();
      final elements = generator.make(
        data.isNotEmpty ? data : 'SKULHUB',
        width: size.width,
        height: size.height,
        drawText: false,
      );
      for (final elem in elements) {
        if (elem is pw.BarcodeBar && elem.black) {
          canvas.drawRect(
            Rect.fromLTWH(elem.left, elem.top, elem.width, elem.height),
            paint,
          );
        }
      }
    } catch (_) {}
  }

  @override
  bool shouldRepaint(covariant _VectorQrCodePainter oldDelegate) {
    return oldDelegate.data != data || oldDelegate.color != color || oldDelegate.isBarcode != isBarcode;
  }
}

/// CustomPainter untuk garis putus-putus lipatan tengah PVC (antara Sisi Depan & Sisi Belakang)
class _DashedFoldLinePainter extends CustomPainter {
  final Color color;

  const _DashedFoldLinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 0.8
      ..style = PaintingStyle.stroke;

    const double dashHeight = 4.0;
    const double dashSpace = 3.0;
    double startY = 0.0;
    final double centerX = size.width / 2;
    while (startY < size.height) {
      final double endY = math.min(startY + dashHeight, size.height);
      canvas.drawLine(Offset(centerX, startY), Offset(centerX, endY), paint);
      startY += dashHeight + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedFoldLinePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

class ValueInputSlider extends StatelessWidget {
  final String label;
  final double value;
  final double max;
  final ValueChanged<double> onChanged;
  final VoidCallback? onChangeStart;

  const ValueInputSlider({
    super.key,
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
    this.onChangeStart,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textCtrl = TextEditingController(text: value.toStringAsFixed(1));

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: SizedBox(
        height: 34,
        child: Row(
          children: [
            SizedBox(
              width: 74,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurface.withOpacity(0.78),
                ),
              ),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2.5,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5.5),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                ),
                child: Slider(
                  value: value.clamp(0.0, max),
                  max: max,
                  min: 0,
                  activeColor: theme.primaryColor,
                  inactiveColor: theme.dividerColor.withOpacity(0.14),
                  onChangeStart: onChangeStart != null ? (_) => onChangeStart!() : null,
                  onChanged: onChanged,
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 56,
              height: 32,
              child: TextField(
                controller: textCtrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: AppDecoration.inputTextStyle(context)?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.primaryColor,
                  fontSize: 11.5,
                ),
                textAlign: TextAlign.center,
                decoration:
                    AppDecoration.customInputDecoration(
                      context,
                      bgColor: theme.cardColor,
                      borderRadius: 7,
                    ).copyWith(
                      isDense: true,
                      hintStyle: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w400,
                        color: theme.colorScheme.onSurface.withOpacity(0.4),
                      ),
                      contentPadding: const EdgeInsets.symmetric(vertical: 7.5, horizontal: 6),
                    ),
                onSubmitted: (val) {
                  final double? parsed = double.tryParse(val);
                  if (parsed != null) {
                    onChangeStart?.call();
                    onChanged(parsed.clamp(0.0, max));
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StudentIdCardPrintScreen extends StatelessWidget {
  const StudentIdCardPrintScreen({super.key});

  static const Color _canvaAccentColor = Color(0xFF6366F1);

  static String _tr(String key, String fallback) => StudentIdCardPrintController.tr(key, fallback);

  InputDecoration _modernInputDecoration(
    BuildContext context, {
    String? labelText,
    String? hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    Color? bgColor,
    double borderRadius = 9,
    EdgeInsetsGeometry? contentPadding,
  }) {
    final theme = Theme.of(context);
    return AppDecoration.customInputDecoration(
      context,
      labelText: labelText,
      hintText: hintText,
      prefixIcon: prefixIcon,
      bgColor: bgColor ?? theme.scaffoldBackgroundColor,
      borderRadius: borderRadius,
    ).copyWith(
      isDense: true,
      suffixIcon: suffixIcon,
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        color: theme.colorScheme.onSurface.withOpacity(0.65),
      ),
      floatingLabelStyle: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: theme.primaryColor,
      ),
      hintStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w400,
        color: theme.colorScheme.onSurface.withOpacity(0.42),
      ),
      contentPadding: contentPadding ?? const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
    );
  }

  Color _parseColor(String hexStr) {
    try {
      String hex = hexStr.replaceAll('#', '').trim();
      if (hex.length == 6) hex = 'FF$hex';
      if (hex.length == 8) return Color(int.parse(hex, radix: 16));
    } catch (_) {}
    return Colors.black;
  }

  String _alignLabel(String align) {
    if (align == 'center') return _tr("center", "Tengah");
    if (align == 'right') return _tr("right", "Kanan");
    return _tr("left", "Kiri");
  }

  IconData _categoryIcon(String category) {
    switch (category) {
      case 'exam_card':
        return Icons.assignment_outlined;
      case 'library_card':
        return Icons.menu_book_outlined;
      case 'event_card':
        return Icons.event_available_outlined;
      case 'staff_id':
        return Icons.badge_outlined;
      case 'visitor_pass':
        return Icons.verified_user_outlined;
      case 'custom':
        return Icons.auto_awesome_outlined;
      case 'student_id':
      default:
        return Icons.credit_card_outlined;
    }
  }

  Future<void> _uploadBackground(
    BuildContext context,
    StudentIdCardPrintController controller,
  ) async {
    if (controller.isUploadingBg.value) return;
    final image = await StorageService.getImage(
      source: ImageSource.gallery,
      context: context,
      disableCrop: true,
    );
    if (image != null) {
      controller.isUploadingBg.value = true;
      try {
        final path = '${controller.dbRefs.schoolId}/settings/id_card/bg_${DateTime.now().millisecondsSinceEpoch}.png';
        final snapshot = await StorageService.uploadFile(
          path: path,
          file: image,
          contentType: 'image/png',
        );
        if (snapshot != null) {
          final url = await snapshot.ref.getDownloadURL();
          controller.recordUndoSnapshot();
          controller.activeLayout.backgroundUrl = url;
          controller.syncEditorTextControllers();
          controller.refreshTemplate();
          if (context.mounted) {
            AppSnackbar.success(
              context,
              _tr("background_uploaded_successfully", "Background berhasil diunggah"),
            );
          }
        }
      } catch (e) {
        if (context.mounted) {
          AppSnackbar.error(
            context,
            '${_tr("failed_to_upload_image", "Gagal mengunggah gambar")}: $e',
          );
        }
      } finally {
        controller.isUploadingBg.value = false;
      }
    }
  }

  Future<void> _addCustomImage(
    BuildContext context,
    StudentIdCardPrintController controller,
  ) async {
    if (controller.isUploadingBg.value) return;
    final image = await StorageService.getImage(
      source: ImageSource.gallery,
      context: context,
      disableCrop: true,
    );
    if (image != null) {
      controller.isUploadingBg.value = true;
      try {
        final path = '${controller.dbRefs.schoolId}/settings/id_card/custom_${DateTime.now().millisecondsSinceEpoch}.png';
        final snapshot = await StorageService.uploadFile(
          path: path,
          file: image,
          contentType: 'image/png',
        );
        if (snapshot != null) {
          final url = await snapshot.ref.getDownloadURL();
          controller.recordUndoSnapshot();
          final int nextIdx = controller.activeLayout.customImages.length + 1;
          controller.activeLayout.customImages.add(
            IdCardElement(
              elementTitle: '${_tr("custom_image", "Gambar")} #$nextIdx',
              imageUrl: url,
              x: 10,
              y: 10,
              w: 50,
              h: 50,
              zIndex: 5,
            ),
          );
          controller.selectElementOnCanvas('custom_image_$nextIdx');
        }
      } catch (e) {
        if (context.mounted) {
          AppSnackbar.error(
            context,
            '${_tr("failed_to_upload_image", "Gagal mengunggah gambar")}: $e',
          );
        }
      } finally {
        controller.isUploadingBg.value = false;
      }
    }
  }

  void _showRenameElementDialog(
    BuildContext context,
    StudentIdCardPrintController controller,
    IdCardElement element,
    String elementKey,
  ) {
    final ctrl = TextEditingController(
      text: element.elementTitle.trim().isNotEmpty ? element.elementTitle.trim() : controller.elementDisplayLabel(elementKey),
    );
    showDialog(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(context);
        return AlertDialog(
          backgroundColor: theme.cardColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          title: Text(
            _tr("rename_element_layer", "Ubah Nama Layer Elemen"),
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
          ),
          content: SizedBox(
            width: 340,
            child: TextField(
              controller: ctrl,
              autofocus: true,
              style: AppDecoration.inputTextStyle(context)?.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
              decoration: _modernInputDecoration(
                context,
                labelText: _tr("layer_custom_name_label", "Nama Layer"),
                hintText: _tr("layer_custom_name_hint", "Contoh: Label Judul Kartu"),
                bgColor: theme.scaffoldBackgroundColor,
                borderRadius: 9,
              ),
              onSubmitted: (v) {
                controller.renameElementTitle(element, v);
                Navigator.pop(ctx);
              },
            ),
          ),
          actions: [
            if (element.elementTitle.isNotEmpty)
              TextButton(
                onPressed: () {
                  controller.renameElementTitle(element, '');
                  Navigator.pop(ctx);
                },
                child: Text(
                  _tr("reset", "Reset"),
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Colors.redAccent,
                  ),
                ),
              ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                _tr("cancel", "Batal"),
                style: const TextStyle(fontSize: 11.5),
              ),
            ),
            DynamicButton(
              onTap: () {
                controller.renameElementTitle(element, ctrl.text);
                Navigator.pop(ctx);
              },
              backgroundColor: theme.primaryColor,
              hoverColor: theme.primaryColor,
              borderRadius: BorderRadius.circular(8),
              minimumSize: const Size(84, 34),
              builder: (_) => Center(
                child: Text(
                  _tr("done", "Selesai"),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// Dialog Ekspor & Impor File `.mscard` (Tanpa form JSON copy-paste)
  void _showMscardImportExportDialog(
    BuildContext context,
    StudentIdCardPrintController controller,
  ) {
    showDialog(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(context);
        return AlertDialog(
          backgroundColor: theme.cardColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: theme.dividerColor.withOpacity(0.08)),
          ),
          title: Row(
            children: [
              Icon(
                Remix.file_transfer_line,
                size: 16,
                color: theme.primaryColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _tr("mscard_import_export_title", "Ekspor & Impor Template (.mscard)"),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _tr(
                    "mscard_format_desc",
                    "Simpan desain template kartu ke file .mscard untuk dicadangkan atau dibagikan, atau muat file .mscard dari perangkat Anda.",
                  ),
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: theme.colorScheme.onSurface.withOpacity(0.68),
                  ),
                ),
                const SizedBox(height: 16),
                DynamicButton(
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.exportCurrentTemplateAsMscard(context);
                  },
                  backgroundColor: theme.primaryColor,
                  hoverColor: theme.primaryColor,
                  borderRadius: BorderRadius.circular(9),
                  minimumSize: const Size(double.infinity, 40),
                  builder: (_) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        EvaIcons.downloadOutline,
                        size: 15,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _tr("export_mscard_btn", "Unduh / Ekspor File .mscard"),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                DynamicButton(
                  onTap: () {
                    Navigator.pop(ctx);
                    controller.importTemplateFromMscardFile(context);
                  },
                  backgroundColor: theme.scaffoldBackgroundColor,
                  hoverColor: theme.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(9),
                  minimumSize: const Size(double.infinity, 40),
                  builder: (_) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        EvaIcons.folderAddOutline,
                        size: 15,
                        color: theme.primaryColor,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _tr("import_mscard_file_btn", "Pilih & Impor File .mscard"),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: theme.primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                _tr("close", "Tutup"),
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showCreateTemplateDialog(
    BuildContext context,
    StudentIdCardPrintController controller,
  ) {
    final nameCtrl = TextEditingController();
    final customCatCtrl = TextEditingController();
    final selectedCat = 'exam_card'.obs;
    final selectedOrientation = 'horizontal'.obs;

    showDialog(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(context);
        final categories = StudentIdCardPrintController.templateCategories;
        return AlertDialog(
          backgroundColor: theme.cardColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: theme.dividerColor.withOpacity(0.08)),
          ),
          title: Text(
            _tr("create_new_card_template", "Buat Template Kartu Baru"),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          content: SizedBox(
            width: 380,
            child: Obx(
              () => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: nameCtrl,
                    style: AppDecoration.inputTextStyle(context)?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: _modernInputDecoration(
                      context,
                      labelText: _tr("template_name_label", "Nama Template"),
                      bgColor: theme.scaffoldBackgroundColor,
                      borderRadius: 9,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: selectedCat.value,
                    isExpanded: true,
                    icon: const Icon(EvaIcons.chevronDownOutline, size: 16),
                    style: AppDecoration.inputTextStyle(context)?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: _modernInputDecoration(
                      context,
                      labelText: _tr("template_purpose_category", "Kategori Keperluan"),
                      bgColor: theme.scaffoldBackgroundColor,
                      borderRadius: 9,
                    ),
                    items: categories
                        .map(
                          (c) => DropdownMenuItem<String>(
                            value: c['key'],
                            child: Text(
                              c['label'] ?? '',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        selectedCat.value = v;
                        if (v == 'exam_card' || v == 'event_card' || v == 'visitor_pass') {
                          selectedOrientation.value = 'horizontal';
                        } else {
                          selectedOrientation.value = 'vertical';
                        }
                      }
                    },
                  ),
                  if (selectedCat.value == 'custom') ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: customCatCtrl,
                      style: AppDecoration.inputTextStyle(context)?.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: _modernInputDecoration(
                        context,
                        labelText: _tr("custom_category_name_label", "Nama Kategori Kustom"),
                        hintText: _tr("custom_category_name_hint", "Contoh: Kartu Ekstrakurikuler"),
                        bgColor: theme.scaffoldBackgroundColor,
                        borderRadius: 9,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: selectedOrientation.value,
                    isExpanded: true,
                    icon: const Icon(EvaIcons.chevronDownOutline, size: 16),
                    style: AppDecoration.inputTextStyle(context)?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: _modernInputDecoration(
                      context,
                      labelText: _tr("card_orientation", "Orientasi Kartu"),
                      bgColor: theme.scaffoldBackgroundColor,
                      borderRadius: 9,
                    ),
                    items: [
                      DropdownMenuItem(
                        value: 'vertical',
                        child: Text(_tr("vertical_portrait", "Vertikal (Portrait)")),
                      ),
                      DropdownMenuItem(
                        value: 'horizontal',
                        child: Text(_tr("horizontal_landscape", "Horizontal (Landscape)")),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) {
                        selectedOrientation.value = v;
                      }
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                _tr("cancel", "Batal"),
                style: const TextStyle(fontSize: 12),
              ),
            ),
            DynamicButton(
              onTap: () {
                final fallbackLabel = categories.firstWhereOrNull((e) => e['key'] == selectedCat.value)?['label'] ?? _tr("new_card_template", "Template Baru");
                final name = nameCtrl.text.trim().isEmpty ? (customCatCtrl.text.trim().isNotEmpty ? customCatCtrl.text.trim() : fallbackLabel) : nameCtrl.text.trim();
                Navigator.pop(ctx);
                controller.createNewTemplate(
                  name: name,
                  category: selectedCat.value,
                  orientation: selectedOrientation.value,
                  customCategoryLabel: customCatCtrl.text.trim(),
                  context: context,
                );
              },
              backgroundColor: theme.primaryColor,
              hoverColor: theme.primaryColor,
              borderRadius: BorderRadius.circular(8),
              minimumSize: const Size(110, 36),
              builder: (_) => Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    _tr("create_template_btn", "Buat Template"),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showEditTemplateMetaDialog(
    BuildContext context,
    StudentIdCardPrintController controller,
    IdCardTemplateModel item,
  ) {
    final nameCtrl = TextEditingController(text: item.name);
    final customCatCtrl = TextEditingController(text: item.customCategoryLabel);
    final categories = StudentIdCardPrintController.templateCategories;
    final selectedCat = (categories.any((c) => c['key'] == item.category) ? item.category : 'custom').obs;

    showDialog(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(context);
        return AlertDialog(
          backgroundColor: theme.cardColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: theme.dividerColor.withOpacity(0.08)),
          ),
          title: Text(
            _tr("edit_template_meta", "Ubah Info Template"),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          content: SizedBox(
            width: 360,
            child: Obx(
              () => Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameCtrl,
                    style: AppDecoration.inputTextStyle(context)?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: _modernInputDecoration(
                      context,
                      labelText: _tr("template_name_label", "Nama Template"),
                      bgColor: theme.scaffoldBackgroundColor,
                      borderRadius: 9,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: selectedCat.value,
                    isExpanded: true,
                    icon: const Icon(EvaIcons.chevronDownOutline, size: 16),
                    style: AppDecoration.inputTextStyle(context)?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: _modernInputDecoration(
                      context,
                      labelText: _tr("template_purpose_category", "Kategori Keperluan"),
                      bgColor: theme.scaffoldBackgroundColor,
                      borderRadius: 9,
                    ),
                    items: categories
                        .map(
                          (c) => DropdownMenuItem<String>(
                            value: c['key'],
                            child: Text(
                              c['label'] ?? '',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) {
                        selectedCat.value = v;
                      }
                    },
                  ),
                  if (selectedCat.value == 'custom') ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: customCatCtrl,
                      style: AppDecoration.inputTextStyle(context)?.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: _modernInputDecoration(
                        context,
                        labelText: _tr("custom_category_name_label", "Nama Kategori Kustom"),
                        hintText: _tr("custom_category_name_hint", "Contoh: Kartu Ekstrakurikuler"),
                        bgColor: theme.scaffoldBackgroundColor,
                        borderRadius: 9,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                _tr("cancel", "Batal"),
                style: const TextStyle(fontSize: 12),
              ),
            ),
            DynamicButton(
              onTap: () {
                Navigator.pop(ctx);
                controller.updateTemplateMeta(
                  templateId: item.id,
                  newName: nameCtrl.text.trim(),
                  newCategory: selectedCat.value,
                  newCustomCategoryLabel: customCatCtrl.text.trim(),
                  context: context,
                );
              },
              backgroundColor: theme.primaryColor,
              hoverColor: theme.primaryColor,
              borderRadius: BorderRadius.circular(8),
              minimumSize: const Size(90, 36),
              builder: (_) => Center(
                child: Text(
                  _tr("done", "Selesai"),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showStudentSelectionDialog(
    BuildContext context,
    StudentIdCardPrintController controller,
  ) {
    controller.searchStudentQuery.value = '';
    showDialog(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(context);
        return AlertDialog(
          backgroundColor: theme.cardColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: theme.dividerColor.withOpacity(0.08)),
          ),
          titlePadding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          actionsPadding: const EdgeInsets.all(14),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  _tr("choose_specific_student", "Pilih Siswa yang Akan Dicetak"),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Obx(
                () => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: theme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    "${controller.selectedStudentIdsToPrint.length} / ${controller.availableStudentsForPrint.length}",
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.primaryColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            height: 480,
            child: Obx(() {
              if (controller.isFetchingStudents.value) {
                return const Center(child: LoadingAnimationWidget());
              }
              if (controller.availableStudentsForPrint.isEmpty) {
                return Center(
                  child: Text(
                    _tr("no_students_found_in_class", "Tidak ada siswa ditemukan di kelas ini"),
                    style: TextStyle(color: theme.disabledColor, fontSize: 12),
                  ),
                );
              }

              final filteredStudents = controller.filteredStudentsForPrint;
              final bool isAllFilteredSelected =
                  filteredStudents.isNotEmpty &&
                  filteredStudents.every(
                    (s) => controller.selectedStudentIdsToPrint.contains(s.id),
                  );

              return Column(
                children: [
                  TextField(
                    onChanged: (val) => controller.searchStudentQuery.value = val,
                    style: AppDecoration.inputTextStyle(context)?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: _modernInputDecoration(
                      context,
                      hintText: _tr("search_student_name", "Cari nama siswa..."),
                      prefixIcon: Icon(
                        EvaIcons.searchOutline,
                        color: theme.disabledColor,
                        size: 16,
                      ),
                      bgColor: theme.scaffoldBackgroundColor,
                      borderRadius: 10,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 11.5,
                        horizontal: 13,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: isAllFilteredSelected ? theme.primaryColor.withOpacity(0.05) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: CheckboxListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      title: Text(
                        _tr("select_all_search_results", "Pilih Semua Hasil Pencarian"),
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 12,
                        ),
                      ),
                      value: isAllFilteredSelected,
                      activeColor: theme.primaryColor,
                      side: BorderSide(
                        color: theme.primaryColor.withOpacity(0.3),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      onChanged: (val) {
                        if (val == true) {
                          final currentSet = controller.selectedStudentIdsToPrint.toSet();
                          for (var s in filteredStudents) {
                            if (s.id != null && !currentSet.contains(s.id)) {
                              controller.selectedStudentIdsToPrint.add(s.id!);
                            }
                          }
                        } else {
                          final removeIds = filteredStudents.map((s) => s.id).toSet();
                          controller.selectedStudentIdsToPrint.removeWhere((id) => removeIds.contains(id));
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: filteredStudents.isEmpty
                        ? Center(
                            child: Text(
                              _tr("no_matching_students", "Siswa tidak ditemukan"),
                              style: TextStyle(
                                color: theme.disabledColor,
                                fontSize: 12,
                              ),
                            ),
                          )
                        : ListView.builder(
                            physics: const BouncingScrollPhysics(),
                            itemCount: filteredStudents.length,
                            itemBuilder: (context, index) {
                              final student = filteredStudents[index];
                              final isSelected = controller.selectedStudentIdsToPrint.contains(student.id);

                              return Container(
                                margin: const EdgeInsets.only(bottom: 3),
                                decoration: BoxDecoration(
                                  color: isSelected ? theme.primaryColor.withOpacity(0.04) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: CheckboxListTile(
                                  dense: true,
                                  visualDensity: VisualDensity.compact,
                                  title: Text(
                                    student.name ?? _tr("unknown", "Tanpa Nama"),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  subtitle: Text(
                                    "${_tr("class_label", "Kelas")}: ${student.className ?? '-'}",
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: theme.colorScheme.onSurface.withOpacity(0.45),
                                    ),
                                  ),
                                  value: isSelected,
                                  activeColor: theme.primaryColor,
                                  side: BorderSide(
                                    color: theme.primaryColor.withOpacity(0.2),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  onChanged: (val) {
                                    if (student.id == null) return;
                                    if (val == true) {
                                      if (!controller.selectedStudentIdsToPrint.contains(student.id)) {
                                        controller.selectedStudentIdsToPrint.add(student.id!);
                                      }
                                    } else {
                                      controller.selectedStudentIdsToPrint.remove(student.id);
                                    }
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            }),
          ),
          actions: [
            DynamicButton(
              onTap: () => Navigator.pop(ctx),
              backgroundColor: theme.primaryColor,
              hoverColor: theme.primaryColor,
              borderRadius: BorderRadius.circular(8),
              minimumSize: const Size(84, 36),
              builder: (isHovered) => Center(
                child: Text(
                  _tr("done", "Selesai"),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showStaffSelectionDialog(
    BuildContext context,
    StudentIdCardPrintController controller,
    String roleLabel,
  ) {
    controller.searchStaffQuery.value = '';
    showDialog(
      context: context,
      builder: (ctx) {
        final theme = Theme.of(context);
        return AlertDialog(
          backgroundColor: theme.cardColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: theme.dividerColor.withOpacity(0.08)),
          ),
          titlePadding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          actionsPadding: const EdgeInsets.all(14),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  '${_tr("choose_specific", "Pilih")} $roleLabel',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Obx(
                () => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: theme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    "${controller.selectedStaffIdsToPrint.length} / ${controller.availableStaffForPrint.length}",
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.primaryColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            height: 480,
            child: Obx(() {
              if (controller.isFetchingStaff.value) {
                return const Center(child: LoadingAnimationWidget());
              }
              if (controller.availableStaffForPrint.isEmpty) {
                return Center(
                  child: Text(
                    '${_tr("no_data_found", "Tidak ada data")} $roleLabel.',
                    style: TextStyle(color: theme.disabledColor, fontSize: 12),
                  ),
                );
              }

              final filteredStaff = controller.filteredStaffForPrint;
              final bool isAllFilteredSelected =
                  filteredStaff.isNotEmpty &&
                  filteredStaff.every(
                    (u) => controller.selectedStaffIdsToPrint.contains(u.id),
                  );

              return Column(
                children: [
                  TextField(
                    onChanged: (val) => controller.searchStaffQuery.value = val,
                    style: AppDecoration.inputTextStyle(context)?.copyWith(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                    decoration: _modernInputDecoration(
                      context,
                      hintText: _tr("search_name_or_id", "Cari nama atau NIP/ID..."),
                      prefixIcon: Icon(
                        EvaIcons.searchOutline,
                        color: theme.disabledColor,
                        size: 16,
                      ),
                      bgColor: theme.scaffoldBackgroundColor,
                      borderRadius: 10,
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 11.5,
                        horizontal: 13,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: isAllFilteredSelected ? theme.primaryColor.withOpacity(0.05) : Colors.transparent,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: CheckboxListTile(
                      dense: true,
                      visualDensity: VisualDensity.compact,
                      title: Text(
                        _tr("select_all_search_results", "Pilih Semua Hasil Pencarian"),
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 12,
                        ),
                      ),
                      value: isAllFilteredSelected,
                      activeColor: theme.primaryColor,
                      side: BorderSide(
                        color: theme.primaryColor.withOpacity(0.3),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(6),
                      ),
                      onChanged: (val) {
                        if (val == true) {
                          final currentSet = controller.selectedStaffIdsToPrint.toSet();
                          for (var u in filteredStaff) {
                            if (u.id != null && !currentSet.contains(u.id)) {
                              controller.selectedStaffIdsToPrint.add(u.id!);
                            }
                          }
                        } else {
                          final removeIds = filteredStaff.map((u) => u.id).toSet();
                          controller.selectedStaffIdsToPrint.removeWhere((id) => removeIds.contains(id));
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 4),
                  Expanded(
                    child: filteredStaff.isEmpty
                        ? Center(
                            child: Text(
                              '${_tr("no_matching", "Tidak ditemukan")} $roleLabel.',
                              style: TextStyle(
                                color: theme.disabledColor,
                                fontSize: 12,
                              ),
                            ),
                          )
                        : ListView.builder(
                            physics: const BouncingScrollPhysics(),
                            itemCount: filteredStaff.length,
                            itemBuilder: (context, index) {
                              final user = filteredStaff[index];
                              final isSelected = controller.selectedStaffIdsToPrint.contains(user.id);
                              final idCode = user.teacherCode ?? user.regId ?? '-';

                              return Container(
                                margin: const EdgeInsets.only(bottom: 3),
                                decoration: BoxDecoration(
                                  color: isSelected ? theme.primaryColor.withOpacity(0.04) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: CheckboxListTile(
                                  dense: true,
                                  visualDensity: VisualDensity.compact,
                                  title: Text(
                                    user.name ?? _tr("unknown", "Tanpa Nama"),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  subtitle: Text(
                                    "ID: $idCode • ${user.occupation ?? (user.role?.toUpperCase() ?? '-')}",
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: theme.colorScheme.onSurface.withOpacity(0.45),
                                    ),
                                  ),
                                  value: isSelected,
                                  activeColor: theme.primaryColor,
                                  side: BorderSide(
                                    color: theme.primaryColor.withOpacity(0.2),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  onChanged: (val) {
                                    if (user.id == null) return;
                                    if (val == true) {
                                      if (!controller.selectedStaffIdsToPrint.contains(user.id)) {
                                        controller.selectedStaffIdsToPrint.add(user.id!);
                                      }
                                    } else {
                                      controller.selectedStaffIdsToPrint.remove(user.id);
                                    }
                                  },
                                ),
                              );
                            },
                          ),
                  ),
                ],
              );
            }),
          ),
          actions: [
            DynamicButton(
              onTap: () => Navigator.pop(ctx),
              backgroundColor: theme.primaryColor,
              hoverColor: theme.primaryColor,
              borderRadius: BorderRadius.circular(8),
              minimumSize: const Size(84, 36),
              builder: (isHovered) => Center(
                child: Text(
                  _tr("done", "Selesai"),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ===========================================================================
  // PROFESSIONAL VECTOR PRESETS + CLOUD TEMPLATE GALLERY (TANPA STATEFULBUILDER)
  // ===========================================================================
  void _showTemplateGallery(
    BuildContext context,
    StudentIdCardPrintController controller,
  ) {
    final selectedGalleryTab = 0.obs;
    final presets = IdCardTemplateModel.builtInProfessionalPresets();
    final instName = controller.setting.schoolSetting.value?.name ?? _tr("school_name_placeholder", "SMA NEGERI 1 ARJASA");
    final instLogo = StudentIdCardPrintController.normalizeValidImageUrl(
      controller.setting.schoolSetting.value?.logo,
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final theme = Theme.of(context);
        return Container(
          height: MediaQuery.of(context).size.height * 0.82,
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Container(
                width: 36,
                height: 4,
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: theme.dividerColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      _tr("choose_from_template_gallery", "Galeri Template Kartu Modern"),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Obx(
                    () => Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: theme.scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _previewTogglePill(
                            context,
                            label: _tr("pro_vector_presets", "Preset Vektor Modern"),
                            isActive: selectedGalleryTab.value == 0,
                            onTap: () => selectedGalleryTab.value = 0,
                          ),
                          _previewTogglePill(
                            context,
                            label: _tr("cloud_image_presets", "Template Cloud"),
                            isActive: selectedGalleryTab.value == 1,
                            onTap: () => selectedGalleryTab.value = 1,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Obx(() {
                  if (selectedGalleryTab.value == 0) {
                    return GridView.builder(
                      physics: const BouncingScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                        maxCrossAxisExtent: 320,
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 1.18,
                      ),
                      itemCount: presets.length,
                      itemBuilder: (ctx, idx) {
                        final preset = presets[idx];
                        final bool isVert = preset.activeOrientation == 'vertical';
                        final layout = isVert ? preset.verticalFront : preset.horizontalFront;
                        final double cardW = isVert ? 153.0 : 244.0;
                        final double cardH = isVert ? 244.0 : 153.0;

                        return Container(
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: theme.dividerColor.withOpacity(0.1),
                            ),
                          ),
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: theme.cardColor.withOpacity(0.6),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: theme.dividerColor.withOpacity(0.08),
                                    ),
                                  ),
                                  child: Center(
                                    child: FittedBox(
                                      fit: BoxFit.contain,
                                      child: RepaintBoundary(
                                        child: Container(
                                          width: cardW,
                                          height: cardH,
                                          clipBehavior: Clip.antiAlias,
                                          decoration: BoxDecoration(
                                            color: _parseColor(
                                              layout.cardBgColorHex.isNotEmpty ? layout.cardBgColorHex : '#FFFFFF',
                                            ),
                                            borderRadius: BorderRadius.circular(6),
                                            boxShadow: [
                                              BoxShadow(
                                                color: Colors.black.withOpacity(0.08),
                                                blurRadius: 8,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: _buildStaticCardPreview(
                                            controller: controller,
                                            layout: layout,
                                            instName: instName,
                                            instLogo: instLogo,
                                            realWidth: cardW,
                                            realHeight: cardH,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      preset.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: theme.primaryColor.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      isVert ? _tr("vert", "Vertikal") : _tr("horz", "Horizontal"),
                                      style: TextStyle(
                                        fontSize: 8.5,
                                        fontWeight: FontWeight.w600,
                                        color: theme.primaryColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Expanded(
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(6),
                                      onTap: () {
                                        Navigator.pop(ctx);
                                        controller.applyProfessionalPreset(
                                          preset,
                                          addAsNewTemplate: false,
                                          context: context,
                                        );
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: theme.cardColor,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(
                                            color: theme.dividerColor.withOpacity(0.12),
                                          ),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          _tr("apply_to_current", "Terapkan Disini"),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: theme.primaryColor,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(6),
                                      onTap: () {
                                        Navigator.pop(ctx);
                                        controller.applyProfessionalPreset(
                                          preset,
                                          addAsNewTemplate: true,
                                          context: context,
                                        );
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: theme.primaryColor,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        alignment: Alignment.center,
                                        child: Text(
                                          _tr("add_as_new_template", "Tambah Baru"),
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  }

                  if (controller.globalTemplates.isEmpty) {
                    return Center(
                      child: Text(
                        _tr("no_templates_available", "Belum ada template cloud tersedia"),
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    );
                  }
                  return GridView.builder(
                    physics: const BouncingScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      childAspectRatio: 0.82,
                    ),
                    itemCount: controller.globalTemplates.length,
                    itemBuilder: (ctx, idx) {
                      final t = controller.globalTemplates[idx];
                      final validThumb = StudentIdCardPrintController.normalizeValidImageUrl(
                        t.frontExampleImage,
                      );
                      return InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          controller.recordUndoSnapshot();
                          controller.activeLayout.backgroundUrl = t.frontEmptyImage;
                          if (controller.template.value != null) {
                            if (t.orientation == 'vertical') {
                              controller.template.value!.verticalBack.backgroundUrl = t.backEmptyImage;
                            } else {
                              controller.template.value!.horizontalBack.backgroundUrl = t.backEmptyImage;
                            }
                          }
                          controller.switchOrientation(t.orientation);
                          controller.syncEditorTextControllers();
                          controller.refreshTemplate();
                          Navigator.pop(ctx);
                        },
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: theme.dividerColor.withOpacity(0.1),
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(10),
                                  ),
                                  child: validThumb != null
                                      ? Image.network(
                                          validThumb,
                                          fit: BoxFit.cover,
                                          gaplessPlayback: true,
                                          filterQuality: FilterQuality.medium,
                                        )
                                      : const Center(
                                          child: Icon(EvaIcons.imageOutline, size: 24),
                                        ),
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(6),
                                child: Text(
                                  t.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                }),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showColorPicker(
    BuildContext context,
    String title,
    String currentColor,
    ValueChanged<String> onColorSelected,
  ) {
    final TextEditingController hexCtrl = TextEditingController(text: currentColor.replaceAll('#', ''));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          title,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: SizedBox(
          width: 260,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    [
                          Colors.black,
                          Colors.white,
                          const Color(0xFF0F172A),
                          const Color(0xFF1E3A8A),
                          const Color(0xFF2563EB),
                          const Color(0xFFDBEAFE),
                          const Color(0xFF064E3B),
                          const Color(0xFF10B981),
                          const Color(0xFFCCFBF1),
                          const Color(0xFF4F46E5),
                          const Color(0xFFE0E7FF),
                          const Color(0xFF2E1065),
                          const Color(0xFF8B5CF6),
                          const Color(0xFF881337),
                          const Color(0xFFE11D48),
                          const Color(0xFF0C4A6E),
                          const Color(0xFF0284C7),
                          const Color(0xFFD97706),
                          const Color(0xFFF59E0B),
                          const Color(0xFFF8FAFC),
                          Colors.red,
                          Colors.pink,
                          Colors.purple,
                          Colors.indigo,
                          Colors.blue,
                          Colors.cyan,
                          Colors.teal,
                          Colors.green,
                          Colors.orange,
                          Colors.blueGrey,
                        ]
                        .map(
                          (c) => InkWell(
                            onTap: () {
                              final String hex = '#${c.value.toRadixString(16).substring(2).toUpperCase()}';
                              onColorSelected(hex);
                              Navigator.pop(ctx);
                            },
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.grey.withOpacity(0.25),
                                ),
                              ),
                            ),
                          ),
                        )
                        .toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: hexCtrl,
                style: AppDecoration.inputTextStyle(context)?.copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
                decoration: _modernInputDecoration(
                  context,
                  labelText: _tr("enter_custom_hex", "Kode Warna Hex"),
                  hintText: "#1E3A8A",
                  bgColor: Theme.of(context).scaffoldBackgroundColor,
                ),
                onSubmitted: (val) {
                  final cleaned = val.replaceAll('#', '').trim();
                  if (cleaned.isNotEmpty) {
                    onColorSelected('#$cleaned');
                  }
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              _tr("close", "Tutup"),
              style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // TOP STRIP: MULTI-TEMPLATE LIBRARY BAR + .MSCARD IMPORT/EXPORT
  // ===========================================================================
  Widget _buildMultiTemplateLibraryBar(
    BuildContext context,
    StudentIdCardPrintController controller,
  ) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.55),
        border: Border(
          bottom: BorderSide(color: theme.dividerColor.withOpacity(0.06)),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(
                Remix.layout_masonry_line,
                size: 13.5,
                color: theme.primaryColor,
              ),
              const SizedBox(width: 6),
              Text(
                _tr("school_card_templates", "Koleksi Template Kartu"),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Obx(() {
                    final activeFilter = controller.selectedCategoryFilter.value;
                    final filters = [
                      {
                        'key': 'all',
                        'label': _tr("all_categories", "Semua"),
                      },
                      ...StudentIdCardPrintController.templateCategories,
                    ];
                    return Row(
                      children: filters.map((f) {
                        final key = f['key'] ?? 'all';
                        final isSel = activeFilter == key;
                        return Padding(
                          padding: const EdgeInsets.only(right: 5),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => controller.selectedCategoryFilter.value = key,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isSel ? theme.primaryColor.withOpacity(0.12) : theme.cardColor,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isSel ? theme.primaryColor : theme.dividerColor.withOpacity(0.08),
                                ),
                              ),
                              child: Text(
                                key == 'all' ? (f['label'] ?? '') : StudentIdCardPrintController.categoryLabel(key),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                                  color: isSel ? theme.primaryColor : theme.colorScheme.onSurface.withOpacity(0.65),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  }),
                ),
              ),
              const SizedBox(width: 6),
              InkWell(
                borderRadius: BorderRadius.circular(7),
                onTap: () => _showMscardImportExportDialog(context, controller),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(
                      color: theme.primaryColor.withOpacity(0.28),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.file_transfer_line,
                        size: 12.5,
                        color: theme.primaryColor,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        ".mscard",
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: theme.primaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 5),
              InkWell(
                borderRadius: BorderRadius.circular(7),
                onTap: () => _showCreateTemplateDialog(context, controller),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
                  decoration: BoxDecoration(
                    color: theme.primaryColor,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.add, size: 13, color: Colors.white),
                      const SizedBox(width: 3),
                      Text(
                        _tr("new_card_template", "Template Baru"),
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 44,
            child: Obx(() {
              final list = controller.filteredSchoolTemplates;
              final activeId = controller.activeTemplateId.value;
              if (list.isEmpty) {
                return Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    _tr("no_template_in_category", "Belum ada template di kategori ini"),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: theme.colorScheme.onSurface.withOpacity(0.55),
                    ),
                  ),
                );
              }
              return ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: list.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (ctx, idx) {
                  final tpl = list[idx];
                  final isSelected = tpl.id == activeId;
                  final oriText = tpl.activeOrientation == 'vertical' ? _tr("vert", "Vertikal") : _tr("horz", "Horizontal");

                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => controller.selectSchoolTemplate(tpl.id),
                    child: Container(
                      padding: const EdgeInsets.only(
                        left: 9,
                        right: 4,
                        top: 3,
                        bottom: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected ? theme.primaryColor.withOpacity(0.1) : theme.cardColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isSelected ? theme.primaryColor : theme.dividerColor.withOpacity(0.1),
                          width: isSelected ? 1.3 : 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Icon(
                            _categoryIcon(tpl.category),
                            size: 13.5,
                            color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface.withOpacity(0.6),
                          ),
                          const SizedBox(width: 6),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 165),
                                    child: Text(
                                      tpl.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        height: 1.1,
                                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                        color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface,
                                      ),
                                    ),
                                  ),
                                  if (tpl.isLegacyMigrated) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 0.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.teal.withOpacity(0.14),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        _tr("legacy_badge", "Lama"),
                                        style: const TextStyle(
                                          fontSize: 8,
                                          height: 1.05,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.teal,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 1.5),
                              Text(
                                "${StudentIdCardPrintController.categoryLabelForTemplate(tpl)} • $oriText",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9,
                                  height: 1.1,
                                  color: theme.colorScheme.onSurface.withOpacity(0.5),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 2),
                          SizedBox(
                            width: 24,
                            height: 24,
                            child: PopupMenuButton<String>(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 150),
                              icon: Icon(
                                Icons.more_vert,
                                size: 14,
                                color: theme.colorScheme.onSurface.withOpacity(0.55),
                              ),
                              onSelected: (action) {
                                if (action == 'edit') {
                                  _showEditTemplateMetaDialog(context, controller, tpl);
                                } else if (action == 'duplicate') {
                                  controller.selectSchoolTemplate(tpl.id);
                                  controller.duplicateCurrentTemplate(
                                    context: context,
                                  );
                                } else if (action == 'export_mscard') {
                                  controller.selectSchoolTemplate(tpl.id);
                                  controller.exportCurrentTemplateAsMscard(context);
                                } else if (action == 'delete') {
                                  controller.deleteSchoolTemplate(
                                    tpl.id,
                                    context,
                                  );
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'edit',
                                  height: 34,
                                  child: Text(
                                    _tr("edit_template_meta", "Ubah Nama & Kategori"),
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'duplicate',
                                  height: 34,
                                  child: Text(
                                    _tr("duplicate_template", "Duplikat Template"),
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'export_mscard',
                                  height: 34,
                                  child: Text(
                                    _tr("export_mscard_btn", "Ekspor File .mscard"),
                                    style: const TextStyle(fontSize: 11.5),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  height: 34,
                                  child: Text(
                                    _tr("delete_template", "Hapus Template"),
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.redAccent,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildUndoRedoButtons(
    BuildContext context,
    StudentIdCardPrintController controller,
  ) {
    final theme = Theme.of(context);
    return Obx(() {
      final bool hasUndo = controller.canUndo.value;
      final bool hasRedo = controller.canRedo.value;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 2),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Tooltip(
              message: _tr("undo_action", "Urungkan (Undo)"),
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: hasUndo ? controller.undo : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.arrow_go_back_line,
                        size: 13,
                        color: hasUndo ? theme.primaryColor : theme.disabledColor,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        "Undo",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: hasUndo ? theme.primaryColor : theme.disabledColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              width: 1,
              height: 14,
              color: theme.dividerColor.withOpacity(0.1),
            ),
            Tooltip(
              message: _tr("redo_action", "Ulangi (Redo)"),
              child: InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: hasRedo ? controller.redo : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Remix.arrow_go_forward_line,
                        size: 13,
                        color: hasRedo ? theme.primaryColor : theme.disabledColor,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        "Redo",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: hasRedo ? theme.primaryColor : theme.disabledColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isDesktop = MediaQuery.of(context).size.width > 860;

    return GetBuilder<StudentIdCardPrintController>(
      init: StudentIdCardPrintController(),
      builder: (controller) {
        return Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          appBar: AppBar(
            toolbarHeight: 46,
            title: Text(
              _tr("id_card_print_editor", "Editor & Cetak Kartu Identitas"),
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            elevation: 0,
            centerTitle: false,
            backgroundColor: theme.scaffoldBackgroundColor,
            foregroundColor: theme.colorScheme.onSurface,
            actions: [
              Center(child: _buildUndoRedoButtons(context, controller)),
              const SizedBox(width: 6),
              TextButton.icon(
                onPressed: () => _showMscardImportExportDialog(context, controller),
                icon: Icon(
                  Remix.file_transfer_line,
                  size: 14,
                  color: theme.primaryColor,
                ),
                label: Text(
                  _tr("mscard_import_export_short", "File .mscard"),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: theme.primaryColor,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _showTemplateGallery(context, controller),
                icon: Icon(Remix.gallery_line, size: 15, color: theme.primaryColor),
                label: Text(
                  _tr("global_template_gallery", "Galeri Template"),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: theme.primaryColor,
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: LayoutBuilder(
            builder: (context, constraints) {
              return Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 1260,
                    minHeight: constraints.maxHeight,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
                    child: Container(
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: theme.cardColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: theme.dividerColor.withOpacity(0.06),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.02),
                            blurRadius: 16,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          _buildMultiTemplateLibraryBar(context, controller),
                          Expanded(
                            child: isDesktop
                                ? Row(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      SizedBox(
                                        width: 390,
                                        child: _editorSidebar(context, controller),
                                      ),
                                      Container(
                                        width: 1,
                                        color: theme.dividerColor.withOpacity(0.06),
                                      ),
                                      Expanded(
                                        child: _previewPanel(context, controller),
                                      ),
                                    ],
                                  )
                                : Column(
                                    crossAxisAlignment: CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        flex: 5,
                                        child: _previewPanel(context, controller),
                                      ),
                                      Container(
                                        height: 1,
                                        color: theme.dividerColor.withOpacity(0.06),
                                      ),
                                      Expanded(
                                        flex: 6,
                                        child: _editorSidebar(context, controller),
                                      ),
                                    ],
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _editorSidebar(
    BuildContext context,
    StudentIdCardPrintController controller,
  ) {
    final theme = Theme.of(context);

    return Container(
      color: theme.cardColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Obx(() {
                final int activeTab = controller.activeEditorTab.value;
                final bool hasSelectedEl = controller.selectedElement.value != 'select_element_placeholder';
                return Row(
                  children: [
                    _buildMainTabButton(
                      context,
                      controller: controller,
                      index: 0,
                      activeTab: activeTab,
                      icon: Remix.printer_line,
                      label: _tr("data_and_print", "Data & Cetak"),
                    ),
                    _buildMainTabButton(
                      context,
                      controller: controller,
                      index: 1,
                      activeTab: activeTab,
                      icon: Remix.layout_masonry_line,
                      label: _tr("design_and_elements", "Desain & Layer"),
                      badge: hasSelectedEl ? "•" : null,
                    ),
                  ],
                );
              }),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              physics: const BouncingScrollPhysics(),
              child: Obx(() {
                if (controller.template.value == null) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: LoadingAnimationWidget()),
                  );
                }
                final int activeTab = controller.activeEditorTab.value;
                final bool isVert = controller.template.value!.activeOrientation == 'vertical';
                final double realWidth = isVert ? 153 : 244;
                final double realHeight = isVert ? 244 : 153;
                final String sel = controller.selectedElement.value;
                final IdCardElement? currentElement = controller.getElementByKey(sel);

                return activeTab == 0
                    ? _buildDataAndPrintTab(context, controller)
                    : _buildDesignAndElementTab(
                        context,
                        controller,
                        currentElement,
                        realWidth,
                        realHeight,
                      );
              }),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(
                top: BorderSide(color: theme.dividerColor.withOpacity(0.06)),
              ),
            ),
            child: Obx(() {
              final bool isBusy = controller.isPrinting.value || controller.isSaving.value || controller.isFetchingStudents.value || controller.isFetchingStaff.value;
              final int count = controller.activeSelectedCount;

              return Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: DynamicButton(
                      onTap: isBusy ? null : () => controller.saveSettingsOnly(context),
                      backgroundColor: theme.scaffoldBackgroundColor,
                      hoverColor: theme.scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(9),
                      minimumSize: const Size(36, 38),
                      builder: (isHovered) => Center(
                        child: controller.isSaving.value
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: LoadingAnimationWidget(),
                              )
                            : Text(
                                _tr("apply_setting", "Simpan Desain"),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: isBusy ? theme.disabledColor : theme.primaryColor,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11.5,
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 6,
                    child: DynamicButton(
                      onTap: isBusy
                          ? null
                          : () => controller.saveTemplateAndPrintIdCards(
                              context,
                              directDownload: false,
                            ),
                      backgroundColor: isBusy ? theme.disabledColor : theme.primaryColor,
                      hoverColor: isBusy ? theme.disabledColor : theme.primaryColor,
                      borderRadius: BorderRadius.circular(9),
                      minimumSize: const Size(36, 38),
                      builder: (isHovered) => Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            EvaIcons.printerOutline,
                            size: 15,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              count > 0 ? "${_tr("save_and_print", "Cetak Kartu")} ($count)" : _tr("save_and_print", "Cetak Kartu"),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 11.5,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Tooltip(
                    message: _tr("download_pdf_directly", "Unduh File PDF Langsung"),
                    child: InkWell(
                      onTap: isBusy
                          ? null
                          : () => controller.saveTemplateAndPrintIdCards(
                              context,
                              directDownload: true,
                            ),
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: theme.scaffoldBackgroundColor,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: theme.dividerColor.withOpacity(0.1),
                          ),
                        ),
                        child: Icon(
                          EvaIcons.downloadOutline,
                          size: 16,
                          color: isBusy ? theme.disabledColor : theme.primaryColor,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildMainTabButton(
    BuildContext context, {
    required StudentIdCardPrintController controller,
    required int index,
    required int activeTab,
    required IconData icon,
    required String label,
    String? badge,
  }) {
    final theme = Theme.of(context);
    final bool isSelected = index == activeTab;

    return Expanded(
      child: InkWell(
        onTap: () => controller.activeEditorTab.value = index,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
          decoration: BoxDecoration(
            color: isSelected ? theme.cardColor : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 13.5,
                color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface.withOpacity(0.55),
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface.withOpacity(0.6),
                  ),
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 4),
                Text(
                  badge,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: theme.primaryColor,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 1: DATA & PENGATURAN CETAK
  // ===========================================================================
  Widget _buildDataAndPrintTab(
    BuildContext context,
    StudentIdCardPrintController controller,
  ) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionHeader(context, _tr("card_category", "Target Pengguna Kartu")),
        const SizedBox(height: 5),
        Obx(() {
          final currentCat = controller.targetCategory.value;
          return Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              children: [
                _buildCategoryTabItem(
                  context,
                  controller,
                  _tr("student", "Siswa"),
                  'student',
                  currentCat,
                ),
                _buildCategoryTabItem(
                  context,
                  controller,
                  _tr("teacher", "Guru"),
                  'teacher',
                  currentCat,
                ),
                _buildCategoryTabItem(
                  context,
                  controller,
                  _tr("staff_tu", "Staf TU"),
                  'staff',
                  currentCat,
                ),
              ],
            ),
          );
        }),
        const SizedBox(height: 12),

        Obx(() {
          if (controller.targetCategory.value == 'student') {
            final bool hasClasses = controller.availableClassroomsForPrint.isNotEmpty;
            final bool allSelected = hasClasses && controller.selectedClassIdsToPrint.length == controller.availableClassroomsForPrint.length;

            return _compactCard(
              context,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _tr("class_data_source", "Pilih Kelas Siswa"),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (hasClasses)
                        InkWell(
                          borderRadius: BorderRadius.circular(4),
                          onTap: () {
                            if (allSelected) {
                              controller.clearClassroomSelection();
                            } else {
                              controller.selectAllClassrooms();
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 2,
                            ),
                            child: Text(
                              allSelected ? _tr("reset", "Reset") : _tr("select_all", "Pilih Semua"),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: theme.primaryColor,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (!hasClasses)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Text(
                        _tr("no_active_class", "Belum ada kelas aktif"),
                        style: TextStyle(
                          fontSize: 11,
                          fontStyle: FontStyle.italic,
                          color: theme.disabledColor,
                        ),
                      ),
                    )
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 135),
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: Wrap(
                          spacing: 5,
                          runSpacing: 5,
                          children: controller.availableClassroomsForPrint.map((c) {
                            final String cId = c.id ?? '';
                            final bool isSelected = controller.selectedClassIdsToPrint.contains(cId);
                            return InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () => controller.toggleClassroomSelection(
                                cId,
                                !isSelected,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected ? theme.primaryColor : theme.cardColor,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: isSelected ? theme.primaryColor : theme.dividerColor.withOpacity(0.1),
                                  ),
                                ),
                                child: Text(
                                  c.name ?? _tr("unknown", "Kelas"),
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w500,
                                    color: isSelected ? Colors.white : theme.colorScheme.onSurface,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  if (controller.selectedClassIdsToPrint.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: theme.cardColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: theme.dividerColor.withOpacity(0.06),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Icon(
                                  EvaIcons.peopleOutline,
                                  size: 14,
                                  color: theme.primaryColor,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    "${_tr("selected_students", "Siswa Terpilih")}: ",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                Text(
                                  "${controller.selectedStudentIdsToPrint.length}/${controller.availableStudentsForPrint.length}",
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: theme.primaryColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          InkWell(
                            onTap: controller.isFetchingStudents.value ? null : () => _showStudentSelectionDialog(context, controller),
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 3,
                              ),
                              child: Text(
                                _tr("choose_specific", "Pilih Siswa"),
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: theme.primaryColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (controller.isFetchingStudents.value) ...[
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          minHeight: 2.5,
                          color: theme.primaryColor,
                          backgroundColor: theme.primaryColor.withOpacity(0.08),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            );
          } else {
            final String label = controller.targetCategory.value == 'teacher' ? _tr("teacher", "Guru") : _tr("staff_tu", "Staf TU");
            return _compactCard(
              context,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          "$label ${_tr("selected", "Terpilih")}",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        "${controller.selectedStaffIdsToPrint.length} / ${controller.availableStaffForPrint.length}",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: theme.primaryColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DynamicButton(
                    onTap: controller.isFetchingStaff.value ? null : () => _showStaffSelectionDialog(context, controller, label),
                    backgroundColor: theme.cardColor,
                    hoverColor: theme.cardColor,
                    borderRadius: BorderRadius.circular(8),
                    minimumSize: const Size(double.infinity, 34),
                    builder: (isHovered) => Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          EvaIcons.personOutline,
                          size: 14,
                          color: theme.primaryColor,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '${_tr("choose_specific", "Pilih")} $label',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: theme.primaryColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (controller.isFetchingStaff.value) ...[
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      minHeight: 2.5,
                      color: theme.primaryColor,
                      backgroundColor: theme.primaryColor.withOpacity(0.08),
                    ),
                  ],
                ],
              ),
            );
          }
        }),
        const SizedBox(height: 12),

        _sectionHeader(context, _tr("paper_size", "Ukuran Kertas Cetak")),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              _buildPaperSizePill(context, controller, 'A4', 'A4'),
              _buildPaperSizePill(context, controller, 'F4', 'F4 / Folio'),
              _buildPaperSizePill(context, controller, 'Legal', 'Legal'),
            ],
          ),
        ),
        const SizedBox(height: 12),

        _sectionHeader(context, _tr("print_side_and_alignment", "Sisi Cetak & Mode Lipat PVC")),
        const SizedBox(height: 5),
        Obx(() {
          final bool fEnabled = controller.printFront.value;
          final bool bEnabled = controller.printBack.value;
          final bool isSideBySideFold = controller.printSideBySideFold.value;
          final String fAlign = controller.frontPrintAlign.value;
          final String bAlign = controller.backPrintAlign.value;

          return _compactCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (fEnabled && bEnabled) ...[
                  Text(
                    _tr("print_layout_mode", "Mode Tata Letak Cetak (Depan & Belakang)"),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface.withOpacity(0.85),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: theme.dividerColor.withOpacity(0.08),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => controller.setPrintSideBySideFold(true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 6,
                                horizontal: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isSideBySideFold ? theme.primaryColor : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Remix.layout_column_line,
                                    size: 12,
                                    color: isSideBySideFold ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.65),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      _tr("side_by_side_pvc_fold", "Berdampingan (Lipat PVC)"),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: isSideBySideFold ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.7),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => controller.setPrintSideBySideFold(false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 6,
                                horizontal: 6,
                              ),
                              decoration: BoxDecoration(
                                color: !isSideBySideFold ? theme.primaryColor : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Remix.file_copy_2_line,
                                    size: 12,
                                    color: !isSideBySideFold ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.65),
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      _tr("separate_duplex_pages", "Halaman Terpisah (Bolak-Balik)"),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: !isSideBySideFold ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.7),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      color: theme.primaryColor.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: theme.primaryColor.withOpacity(0.14),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isSideBySideFold ? Remix.scissors_cut_line : EvaIcons.flip2Outline,
                          size: 13,
                          color: theme.primaryColor,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            isSideBySideFold
                                ? _tr(
                                    "pvc_fold_mode_desc",
                                    "Sisi belakang dicetak persis di samping kanan sisi depan dengan garis bantu lipat tengah — siap dilipat jadi kartu PVC depan-belakang.",
                                  )
                                : _tr(
                                    "duplex_mode_desc",
                                    "Sisi depan dan sisi belakang dicetak pada lembar halaman terpisah untuk pencetakan bolak-balik (duplex).",
                                  ),
                            style: TextStyle(
                              fontSize: 9.5,
                              height: 1.35,
                              color: theme.colorScheme.onSurface.withOpacity(0.72),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (isSideBySideFold) ...[
                    const SizedBox(height: 8),
                    ValueInputSlider(
                      label: _tr("fold_gap_space", "Spasi Lipat"),
                      value: controller.foldGap.value,
                      max: 30.0,
                      onChangeStart: controller.recordUndoSnapshot,
                      onChanged: (v) => controller.setFoldGap(v),
                    ),
                    if (controller.template.value?.activeOrientation == 'vertical') ...[
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _tr(
                                    "rotate_vertical_fold_on_print",
                                    "Susun Cetak Seperti Horizontal (5 Siswa / A4)",
                                  ),
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  _tr(
                                    "rotate_vertical_fold_hint",
                                    "Putar kartu vertikal 90° saat print dengan sisi belakang di sampingnya agar A4 muat 5 siswa",
                                  ),
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: theme.colorScheme.onSurface.withOpacity(0.55),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          SizedBox(
                            height: 24,
                            child: Switch(
                              value: controller.rotateVerticalFoldOnPrint.value,
                              activeColor: theme.primaryColor,
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              onChanged: (v) => controller.setRotateVerticalFoldOnPrint(v),
                            ),
                          ),
                        ],
                      ),
                      if (controller.rotateVerticalFoldOnPrint.value) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _tr(
                                      "mirror_vertical_fold_back",
                                      "Cerminkan Arah Sisi Belakang Saat Dilipat",
                                    ),
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    _tr(
                                      "mirror_vertical_fold_back_hint",
                                      "Agar bagian atas kartu depan & belakang tetap searah saat dilipat tengah",
                                    ),
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: theme.colorScheme.onSurface.withOpacity(0.55),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            SizedBox(
                              height: 24,
                              child: Switch(
                                value: controller.mirrorBackRowOrder.value,
                                activeColor: theme.primaryColor,
                                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                onChanged: (v) => controller.mirrorBackRowOrder.value = v,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ],
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Divider(
                      height: 1,
                      color: theme.dividerColor.withOpacity(0.06),
                    ),
                  ),
                ],
                _buildPrintSideAlignRow(
                  context,
                  label: (fEnabled && bEnabled && isSideBySideFold) ? _tr("front_and_fold_align", "Sisi Depan (Posisi Kertas)") : _tr("front", "Sisi Depan"),
                  isEnabled: fEnabled,
                  currentAlign: fAlign,
                  onToggle: (v) => controller.printFront.value = v,
                  onAlignChanged: (al) => controller.frontPrintAlign.value = al,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Divider(
                    height: 1,
                    color: theme.dividerColor.withOpacity(0.06),
                  ),
                ),
                _buildPrintSideAlignRow(
                  context,
                  label: (fEnabled && bEnabled && isSideBySideFold) ? _tr("back_beside_front", "Sisi Belakang (Di Samping Depan)") : _tr("back", "Sisi Belakang"),
                  isEnabled: bEnabled,
                  currentAlign: (fEnabled && bEnabled && isSideBySideFold) ? fAlign : bAlign,
                  onToggle: (v) => controller.printBack.value = v,
                  onAlignChanged: (al) {
                    if (fEnabled && bEnabled && isSideBySideFold) {
                      controller.frontPrintAlign.value = al;
                    }
                    controller.backPrintAlign.value = al;
                  },
                ),
                if (fEnabled && bEnabled && !isSideBySideFold) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Divider(
                      height: 1,
                      color: theme.dividerColor.withOpacity(0.06),
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _tr("mirror_back_row", "Cerminkan Urutan Baris Belakang"),
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              _tr(
                                "mirror_back_row_hint",
                                "Agar sisi depan & belakang pas saat kertas dibalik (duplex)",
                              ),
                              style: TextStyle(
                                fontSize: 9.5,
                                color: theme.colorScheme.onSurface.withOpacity(0.5),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        height: 24,
                        child: Switch(
                          value: controller.mirrorBackRowOrder.value,
                          activeColor: theme.primaryColor,
                          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          onChanged: (v) => controller.mirrorBackRowOrder.value = v,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        }),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildPaperSizePill(
    BuildContext context,
    StudentIdCardPrintController controller,
    String value,
    String label,
  ) {
    final theme = Theme.of(context);
    final bool isSelected = controller.template.value?.paperSize == value;
    return Expanded(
      child: InkWell(
        onTap: () {
          if (controller.template.value != null) {
            controller.recordUndoSnapshot();
            controller.template.value!.paperSize = value;
            controller.refreshTemplate();
          }
        },
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? theme.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.65),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPrintSideAlignRow(
    BuildContext context, {
    required String label,
    required bool isEnabled,
    required String currentAlign,
    required ValueChanged<bool> onToggle,
    required ValueChanged<String> onAlignChanged,
  }) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => onToggle(!isEnabled),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: Checkbox(
                    visualDensity: VisualDensity.compact,
                    activeColor: theme.primaryColor,
                    value: isEnabled,
                    onChanged: (v) => onToggle(v ?? false),
                  ),
                ),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: isEnabled ? theme.colorScheme.onSurface : theme.disabledColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 6),
        Opacity(
          opacity: isEnabled ? 1.0 : 0.4,
          child: IgnorePointer(
            ignoring: !isEnabled,
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildPageAlignBtn(
                    context,
                    icon: Remix.align_left,
                    tooltip: _tr("align_left", "Rata Kiri"),
                    label: _tr("left_short", "Kiri"),
                    isSelected: currentAlign == 'left',
                    onTap: () => onAlignChanged('left'),
                  ),
                  _buildPageAlignBtn(
                    context,
                    icon: Remix.align_center,
                    tooltip: _tr("align_center", "Rata Tengah"),
                    label: _tr("center_short", "Tengah"),
                    isSelected: currentAlign == 'center',
                    onTap: () => onAlignChanged('center'),
                  ),
                  _buildPageAlignBtn(
                    context,
                    icon: Remix.align_right,
                    tooltip: _tr("align_right", "Rata Kanan"),
                    label: _tr("right_short", "Kanan"),
                    isSelected: currentAlign == 'right',
                    onTap: () => onAlignChanged('right'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPageAlignBtn(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required String label,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(5),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 3.5),
          decoration: BoxDecoration(
            color: isSelected ? theme.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 11,
                color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.65),
              ),
              const SizedBox(width: 2.5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w600,
                  color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.65),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 2: DESAIN, VECTOR SHAPES, DYNAMIC QR/BARCODE & RENAMABLE LAYERS
  // ===========================================================================
  Widget _buildDesignAndElementTab(
    BuildContext context,
    StudentIdCardPrintController controller,
    IdCardElement? currentElement,
    double realWidth,
    double realHeight,
  ) {
    final theme = Theme.of(context);
    final String sel = controller.selectedElement.value;
    final bool isCodeEl = controller.isCodeElementKey(sel);
    final bool isShape = sel.startsWith('custom_shape_') && !isCodeEl;
    final bool isImage = ['photo_element', 'school_logo_element'].contains(sel) || sel.startsWith('custom_image_');
    final bool isText = !isImage && !isCodeEl && !isShape;
    final IdCardLayoutModel layout = controller.activeLayout;
    final String activeSideLabel = controller.activeSide.value == 'front' ? _tr("front", "Depan") : _tr("back", "Belakang");

    final List<({String key, String label, IdCardElement el})> quickLayers = [
      (
        key: 'photo_element',
        label: controller.elementDisplayLabel('photo_element'),
        el: layout.photo,
      ),
      (
        key: 'qr_code_element',
        label: controller.elementDisplayLabel('qr_code_element'),
        el: layout.qrCode,
      ),
      (
        key: 'name_element',
        label: controller.elementDisplayLabel('name_element'),
        el: layout.name,
      ),
      (
        key: 'nisn_nip_element',
        label: controller.elementDisplayLabel('nisn_nip_element'),
        el: layout.nisn,
      ),
      (
        key: 'class_position_element',
        label: controller.elementDisplayLabel('class_position_element'),
        el: layout.className,
      ),
      (
        key: 'school_logo_element',
        label: controller.elementDisplayLabel('school_logo_element'),
        el: layout.schoolLogo,
      ),
      (
        key: 'school_name_element',
        label: controller.elementDisplayLabel('school_name_element'),
        el: layout.schoolName,
      ),
      for (int i = 0; i < layout.customLabels.length; i++)
        (
          key: 'custom_label_${i + 1}',
          label: controller.elementDisplayLabel('custom_label_${i + 1}'),
          el: layout.customLabels[i],
        ),
      for (int i = 0; i < layout.customShapes.length; i++)
        (
          key: 'custom_shape_${i + 1}',
          label: controller.elementDisplayLabel('custom_shape_${i + 1}'),
          el: layout.customShapes[i],
        ),
      for (int i = 0; i < layout.customImages.length; i++)
        (
          key: 'custom_image_${i + 1}',
          label: controller.elementDisplayLabel('custom_image_${i + 1}'),
          el: layout.customImages[i],
        ),
    ];

    final String? autoFieldDesc = controller.automaticFieldHelperDescription(sel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => controller.switchSide(0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 5.5),
                    decoration: BoxDecoration(
                      color: controller.activeSide.value == 'front' ? theme.primaryColor : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _tr("edit_front_side", "Edit Sisi Depan"),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: controller.activeSide.value == 'front' ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.65),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => controller.switchSide(1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 5.5),
                    decoration: BoxDecoration(
                      color: controller.activeSide.value == 'back' ? theme.primaryColor : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _tr("edit_back_side", "Edit Sisi Belakang"),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: controller.activeSide.value == 'back' ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.65),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        _sectionHeader(
          context,
          "${_tr("card_background", "Latar Belakang Kartu")} ($activeSideLabel)",
        ),
        const SizedBox(height: 5),
        _compactCard(
          context,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller.bgUrlTextController,
                      style: AppDecoration.inputTextStyle(context)?.copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: _modernInputDecoration(
                        context,
                        hintText: _tr("background_url_optional", "URL gambar latar (opsional)"),
                        bgColor: theme.cardColor,
                        borderRadius: 8,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10.5,
                        ),
                      ),
                      onSubmitted: (val) {
                        controller.recordUndoSnapshot();
                        layout.backgroundUrl = val.trim();
                        controller.refreshTemplate();
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  _compactIconButton(
                    context,
                    icon: EvaIcons.cloudUploadOutline,
                    tooltip: _tr("upload", "Unggah Gambar"),
                    isLoading: controller.isUploadingBg.value,
                    onTap: () => _uploadBackground(context, controller),
                  ),
                  if (layout.backgroundUrl.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    _compactIconButton(
                      context,
                      icon: EvaIcons.close,
                      tooltip: _tr("clear_background", "Hapus Latar"),
                      color: Colors.redAccent,
                      onTap: () {
                        controller.recordUndoSnapshot();
                        layout.backgroundUrl = '';
                        controller.syncEditorTextControllers();
                        controller.refreshTemplate();
                      },
                    ),
                  ],
                ],
              ),
              if (layout.backgroundUrl.isEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  _tr("vector_header_theme", "Tema Warna Header Vektor"),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: theme.colorScheme.onSurface.withOpacity(0.7),
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children:
                      [
                        {'h': '#0F172A', 'a': '#4F46E5'},
                        {'h': '#1E3A8A', 'a': '#3B82F6'},
                        {'h': '#064E3B', 'a': '#10B981'},
                        {'h': '#2E1065', 'a': '#8B5CF6'},
                        {'h': '#881337', 'a': '#E11D48'},
                        {'h': '#090D16', 'a': '#D97706'},
                        {'h': '#0C4A6E', 'a': '#0284C7'},
                        {'h': '#15803D', 'a': '#4ADE80'},
                        {'h': '', 'a': ''},
                      ].map((pair) {
                        final String hHex = pair['h']!;
                        final String aHex = pair['a']!;
                        final bool isCurrent = layout.headerBannerColorHex.toUpperCase() == hHex.toUpperCase();
                        return InkWell(
                          onTap: () {
                            controller.recordUndoSnapshot();
                            layout.headerBannerColorHex = hHex;
                            layout.accentBarColorHex = aHex;
                            if (hHex.isNotEmpty && layout.headerBannerHeight <= 0) {
                              layout.headerBannerHeight = controller.template.value?.activeOrientation == 'vertical' ? 64.0 : 44.0;
                            }
                            controller.refreshTemplate();
                          },
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: hHex.isEmpty ? Colors.white : _parseColor(hHex),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: isCurrent ? theme.primaryColor : Colors.grey.withOpacity(0.35),
                                width: isCurrent ? 2.0 : 1.0,
                              ),
                            ),
                            child: hHex.isEmpty
                                ? const Icon(
                                    EvaIcons.close,
                                    size: 12,
                                    color: Colors.redAccent,
                                  )
                                : null,
                          ),
                        );
                      }).toList(),
                ),
                if (layout.headerBannerColorHex.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  ValueInputSlider(
                    label: _tr("banner_height", "Tinggi Header"),
                    value: layout.headerBannerHeight,
                    max: realHeight,
                    onChangeStart: controller.recordUndoSnapshot,
                    onChanged: (v) {
                      layout.headerBannerHeight = v;
                      controller.refreshTemplate();
                    },
                  ),
                ],
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Quick Add Bar: Text, QR Code, Barcode, Rectangle, Circle, Line, Image
        _sectionHeader(context, _tr("add_element_or_shape", "Tambah Elemen, Bentuk & Kode")),
        const SizedBox(height: 5),
        Wrap(
          spacing: 5,
          runSpacing: 5,
          children: [
            _miniAddChip(
              context,
              icon: Remix.text,
              label: _tr("add_text_short", "+ Teks"),
              onTap: () {
                controller.recordUndoSnapshot();
                final int nextIdx = layout.customLabels.length + 1;
                layout.customLabels.add(
                  IdCardElement(
                    elementTitle: '${_tr("custom_label", "Teks Kustom")} #$nextIdx',
                    label: _tr("new_text", "Teks Baru"),
                    x: 16,
                    y: 16,
                    w: 100,
                    h: 16,
                    zIndex: 10,
                  ),
                );
                controller.selectElementOnCanvas('custom_label_$nextIdx');
              },
            ),
            _miniAddChip(
              context,
              icon: Icons.qr_code_2,
              label: "+ QR Code",
              onTap: () => controller.addVectorShape('qr'),
            ),
            _miniAddChip(
              context,
              icon: Remix.barcode_line,
              label: "+ Barcode",
              onTap: () => controller.addVectorShape('barcode'),
            ),
            _miniAddChip(
              context,
              icon: Remix.stop_line,
              label: _tr("add_rectangle_short", "+ Kotak"),
              onTap: () => controller.addVectorShape('rectangle'),
            ),
            _miniAddChip(
              context,
              icon: Remix.checkbox_blank_circle_line,
              label: _tr("add_circle_short", "+ Lingkaran"),
              onTap: () => controller.addVectorShape('circle'),
            ),
            _miniAddChip(
              context,
              icon: Remix.subtract_line,
              label: _tr("add_line_short", "+ Garis"),
              onTap: () => controller.addVectorShape('pill'),
            ),
            _miniAddChip(
              context,
              icon: Remix.image_add_line,
              label: _tr("add_image_short", "+ Gambar"),
              onTap: () => _addCustomImage(context, controller),
            ),
          ],
        ),
        const SizedBox(height: 10),

        _sectionHeader(context, _tr("card_layers_quick_toggle", "Layer Kartu (Klik untuk Pilih)")),
        const SizedBox(height: 5),

        // Quick Layer Chips
        _compactCard(
          context,
          child: Wrap(
            spacing: 5,
            runSpacing: 5,
            children: quickLayers.map((layer) {
              final bool isSel = sel == layer.key;
              final bool isVis = layer.el.isVisible;
              return InkWell(
                borderRadius: BorderRadius.circular(6),
                onTap: () {
                  if (!layer.el.isVisible) {
                    controller.recordUndoSnapshot();
                    layer.el.isVisible = true;
                  }
                  controller.selectElementOnCanvas(layer.key);
                },
                onLongPress: () => _showRenameElementDialog(context, controller, layer.el, layer.key),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isSel ? _canvaAccentColor.withOpacity(0.12) : (isVis ? theme.cardColor : theme.cardColor.withOpacity(0.45)),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: isSel ? _canvaAccentColor : theme.dividerColor.withOpacity(0.1),
                      width: isSel ? 1.2 : 1.0,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GestureDetector(
                        onTap: () {
                          controller.recordUndoSnapshot();
                          layer.el.isVisible = !layer.el.isVisible;
                          if (layer.el.isVisible) {
                            controller.selectElementOnCanvas(layer.key);
                          } else {
                            controller.refreshTemplate();
                          }
                        },
                        child: Icon(
                          isVis ? EvaIcons.eyeOutline : EvaIcons.eyeOff2Outline,
                          size: 11.5,
                          color: isSel ? _canvaAccentColor : (isVis ? theme.primaryColor : theme.disabledColor),
                        ),
                      ),
                      const SizedBox(width: 4),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 135),
                        child: Text(
                          layer.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                            color: isSel ? _canvaAccentColor : (isVis ? theme.colorScheme.onSurface : theme.disabledColor),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 10),

        if (currentElement == null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
            ),
            child: Column(
              children: [
                Icon(
                  Remix.cursor_line,
                  size: 19,
                  color: _canvaAccentColor.withOpacity(0.7),
                ),
                const SizedBox(height: 5),
                Text(
                  _tr("click_element_to_modify", "Klik elemen pada kartu atau layer di atas untuk mengatur desain"),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          )
        else
          _compactCard(
            context,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          SizedBox(
                            height: 22,
                            child: Switch(
                              value: currentElement.isVisible,
                              activeColor: theme.primaryColor,
                              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              onChanged: (val) {
                                controller.recordUndoSnapshot();
                                currentElement.isVisible = val;
                                controller.refreshTemplate();
                              },
                            ),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(5),
                              onTap: () => _showRenameElementDialog(
                                context,
                                controller,
                                currentElement,
                                sel,
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      controller.elementDisplayLabel(sel),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Icon(
                                    EvaIcons.edit2Outline,
                                    size: 12,
                                    color: theme.primaryColor.withOpacity(0.8),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (sel.startsWith('custom_label_') || sel.startsWith('custom_shape_') || sel.startsWith('custom_image_')) ...[
                          Tooltip(
                            message: _tr("duplicate_element", "Duplikat Elemen"),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: controller.duplicateSelectedCustomElement,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 3,
                                ),
                                child: Icon(
                                  Icons.copy_outlined,
                                  color: theme.primaryColor,
                                  size: 13,
                                ),
                              ),
                            ),
                          ),
                          Tooltip(
                            message: _tr("delete", "Hapus Elemen"),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () {
                                controller.recordUndoSnapshot();
                                if (sel.startsWith('custom_label_')) {
                                  final int idx =
                                      int.tryParse(
                                        sel.replaceAll('custom_label_', ''),
                                      ) ??
                                      1;
                                  if (idx - 1 >= 0 && idx - 1 < layout.customLabels.length) {
                                    layout.customLabels.removeAt(idx - 1);
                                  }
                                } else if (sel.startsWith('custom_shape_')) {
                                  final int idx =
                                      int.tryParse(
                                        sel.replaceAll('custom_shape_', ''),
                                      ) ??
                                      1;
                                  if (idx - 1 >= 0 && idx - 1 < layout.customShapes.length) {
                                    layout.customShapes.removeAt(idx - 1);
                                  }
                                } else {
                                  final int idx =
                                      int.tryParse(
                                        sel.replaceAll('custom_image_', ''),
                                      ) ??
                                      1;
                                  if (idx - 1 >= 0 && idx - 1 < layout.customImages.length) {
                                    layout.customImages.removeAt(idx - 1);
                                  }
                                }
                                controller.selectElementOnCanvas('select_element_placeholder');
                              },
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 3,
                                ),
                                child: Icon(
                                  EvaIcons.trash2Outline,
                                  color: Colors.redAccent,
                                  size: 13.5,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),

                // Penjelasan ramah pengguna untuk field otomatis (NISN, Kelas, Nama, dll)
                if (autoFieldDesc != null) ...[
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                    decoration: BoxDecoration(
                      color: theme.primaryColor.withOpacity(0.06),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: theme.primaryColor.withOpacity(0.15),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          EvaIcons.infoOutline,
                          size: 13,
                          color: theme.primaryColor,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            autoFieldDesc,
                            style: TextStyle(
                              fontSize: 10,
                              height: 1.3,
                              color: theme.colorScheme.onSurface.withOpacity(0.78),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],

                if (currentElement.isVisible) ...[
                  const SizedBox(height: 8),

                  // Simple Layering Bar: Send to Back & Send to Top
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => controller.sendElementToBack(currentElement),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 5,
                              horizontal: 6,
                            ),
                            decoration: BoxDecoration(
                              color: theme.cardColor,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: theme.dividerColor.withOpacity(0.1),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Remix.send_to_back,
                                  size: 12,
                                  color: theme.primaryColor,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    _tr("send_to_back", "Ke Paling Belakang"),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: theme.primaryColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: () => controller.sendElementToTop(currentElement),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 5,
                              horizontal: 6,
                            ),
                            decoration: BoxDecoration(
                              color: theme.cardColor,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: theme.dividerColor.withOpacity(0.1),
                              ),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Remix.bring_to_front,
                                  size: 12,
                                  color: theme.primaryColor,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    _tr("send_to_top", "Ke Paling Depan"),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: theme.primaryColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Inline Custom Layer Name Field
                  if (sel.startsWith('custom_label_') || sel.startsWith('custom_shape_') || sel.startsWith('custom_image_')) ...[
                    Text(
                      _tr("layer_custom_name_label", "Nama Layer"),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface.withOpacity(0.68),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: controller.elementTitleTextController,
                      style: AppDecoration.inputTextStyle(context)?.copyWith(
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                      decoration: _modernInputDecoration(
                        context,
                        hintText: _tr("layer_custom_name_hint", "Nama layer untuk memudahkan identifikasi"),
                        bgColor: theme.cardColor,
                        borderRadius: 8,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10.5,
                        ),
                      ),
                      onChanged: (v) {
                        currentElement.elementTitle = v.trim();
                        controller.refreshTemplate();
                      },
                    ),
                    const SizedBox(height: 10),
                  ],

                  _buildQuickAlignToolbar(
                    context,
                    controller,
                    currentElement,
                    realWidth,
                    realHeight,
                  ),

                  // ===========================================================
                  // PANEL KHUSUS QR CODE & BARCODE DINAMIS
                  // ===========================================================
                  if (isCodeEl) ...[
                    _buildDynamicCodeConfigSection(
                      context,
                      controller,
                      currentElement,
                    ),
                    const SizedBox(height: 8),
                  ],

                  // ===========================================================
                  // PANEL TEKS KUSTOM + VARIABEL DINAMIS YANG MUDAH DIPAHAMI
                  // ===========================================================
                  if (sel.startsWith('custom_label_')) ...[
                    Text(
                      _tr("text_content", "Isi Teks"),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface.withOpacity(0.68),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: controller.customLabelTextController,
                      style: AppDecoration.inputTextStyle(context)?.copyWith(
                        fontWeight: FontWeight.w500,
                        fontSize: 12,
                      ),
                      maxLines: 3,
                      minLines: 1,
                      decoration: _modernInputDecoration(
                        context,
                        hintText: _tr("text_content", "Ketik teks atau sisipkan data otomatis di bawah"),
                        bgColor: theme.cardColor,
                        borderRadius: 8,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10.5,
                        ),
                      ),
                      onChanged: (v) {
                        currentElement.label = v;
                        controller.refreshTemplate();
                      },
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _tr("insert_dynamic_variable", "Sisipkan Data Otomatis (Klik untuk Menambahkan):"),
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface.withOpacity(0.65),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: controller.dynamicVariableChips.map((chip) {
                        return Tooltip(
                          message: '${chip.desc} (${chip.token})',
                          child: InkWell(
                            borderRadius: BorderRadius.circular(6),
                            onTap: () => controller.insertVariableIntoSelectedText(
                              currentElement,
                              chip.token,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: _canvaAccentColor.withOpacity(0.09),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: _canvaAccentColor.withOpacity(0.26),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.add_circle_outline,
                                    size: 11,
                                    color: _canvaAccentColor,
                                  ),
                                  const SizedBox(width: 3.5),
                                  Text(
                                    chip.label,
                                    style: const TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: _canvaAccentColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                  ],

                  if (isShape) ...[
                    Row(
                      children: [
                        _buildShapeTypeChip(
                          context,
                          controller,
                          currentElement,
                          'rectangle',
                          _tr("shape_rectangle", "Kotak"),
                          Remix.stop_line,
                        ),
                        const SizedBox(width: 4),
                        _buildShapeTypeChip(
                          context,
                          controller,
                          currentElement,
                          'circle',
                          _tr("shape_circle", "Lingkaran"),
                          Remix.checkbox_blank_circle_line,
                        ),
                        const SizedBox(width: 4),
                        _buildShapeTypeChip(
                          context,
                          controller,
                          currentElement,
                          'pill',
                          _tr("shape_line_pill", "Garis/Pil"),
                          Remix.subtract_line,
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _colorInput(
                      context,
                      controller,
                      'shape_fill',
                      _tr("shape_fill_color", "Warna Isi"),
                      currentElement.colorHex,
                      (val) {
                        controller.recordUndoSnapshot();
                        currentElement.colorHex = val;
                      },
                      allowClear: true,
                    ),
                    _colorInput(
                      context,
                      controller,
                      'shape_border',
                      _tr("line_color", "Warna Garis"),
                      currentElement.borderColorHex,
                      (val) {
                        controller.recordUndoSnapshot();
                        currentElement.borderColorHex = val;
                      },
                      allowClear: true,
                    ),
                    ValueInputSlider(
                      label: _tr("line_thickness", "Tebal Garis"),
                      value: currentElement.borderWidth,
                      max: 20,
                      onChangeStart: controller.recordUndoSnapshot,
                      onChanged: (v) {
                        currentElement.borderWidth = v;
                        controller.refreshTemplate();
                      },
                    ),
                    if (currentElement.shapeType != 'circle')
                      ValueInputSlider(
                        label: _tr("radius", "Radius Sudut"),
                        value: currentElement.borderRadius,
                        max: 100,
                        onChangeStart: controller.recordUndoSnapshot,
                        onChanged: (v) {
                          currentElement.borderRadius = v;
                          controller.refreshTemplate();
                        },
                      ),
                  ],

                  if (isText) ...[
                    _buildCompactTextStyleBar(context, controller, currentElement),
                    const SizedBox(height: 6),
                    _colorInput(
                      context,
                      controller,
                      'text_bg',
                      _tr("badge_bg_color", "Latar Teks"),
                      currentElement.bgColorHex,
                      (val) {
                        controller.recordUndoSnapshot();
                        currentElement.bgColorHex = val;
                      },
                      allowClear: true,
                    ),
                  ],

                  ValueInputSlider(
                    label: _tr("position_x", "Posisi X"),
                    value: currentElement.x,
                    max: realWidth,
                    onChangeStart: controller.recordUndoSnapshot,
                    onChanged: (v) {
                      currentElement.x = v;
                      controller.refreshTemplate();
                    },
                  ),
                  ValueInputSlider(
                    label: _tr("position_y", "Posisi Y"),
                    value: currentElement.y,
                    max: realHeight,
                    onChangeStart: controller.recordUndoSnapshot,
                    onChanged: (v) {
                      currentElement.y = v;
                      controller.refreshTemplate();
                    },
                  ),
                  ValueInputSlider(
                    label: _tr("width_w", "Lebar (W)"),
                    value: currentElement.w,
                    max: 300,
                    onChangeStart: controller.recordUndoSnapshot,
                    onChanged: (v) {
                      currentElement.w = v;
                      if (isCodeEl && currentElement.codeType != 'barcode' && currentElement.shapeType != 'barcode') {
                        currentElement.h = v;
                      }
                      controller.refreshTemplate();
                    },
                  ),
                  if (isImage || isCodeEl || isShape)
                    ValueInputSlider(
                      label: _tr("height_h", "Tinggi (H)"),
                      value: currentElement.h,
                      max: 300,
                      onChangeStart: controller.recordUndoSnapshot,
                      onChanged: (v) {
                        currentElement.h = v;
                        if (isCodeEl && currentElement.codeType != 'barcode' && currentElement.shapeType != 'barcode') {
                          currentElement.w = v;
                        }
                        controller.refreshTemplate();
                      },
                    ),
                  if (isText)
                    ValueInputSlider(
                      label: _tr("font_size", "Ukuran Huruf"),
                      value: currentElement.fontSize,
                      max: 50,
                      onChangeStart: controller.recordUndoSnapshot,
                      onChanged: (v) {
                        currentElement.fontSize = v;
                        controller.refreshTemplate();
                      },
                    ),
                  ValueInputSlider(
                    label: _tr("rotation", "Rotasi (°)"),
                    value: currentElement.rotation,
                    max: 360,
                    onChangeStart: controller.recordUndoSnapshot,
                    onChanged: (v) {
                      currentElement.rotation = v;
                      controller.refreshTemplate();
                    },
                  ),

                  if (isImage) ...[
                    ValueInputSlider(
                      label: _tr("radius", "Radius Sudut"),
                      value: currentElement.borderRadius,
                      max: 100,
                      onChangeStart: controller.recordUndoSnapshot,
                      onChanged: (v) {
                        currentElement.borderRadius = v;
                        controller.refreshTemplate();
                      },
                    ),
                    ValueInputSlider(
                      label: _tr("line_thickness", "Tebal Bingkai"),
                      value: currentElement.borderWidth,
                      max: 20,
                      onChangeStart: controller.recordUndoSnapshot,
                      onChanged: (v) {
                        currentElement.borderWidth = v;
                        controller.refreshTemplate();
                      },
                    ),
                    const SizedBox(height: 4),
                    _colorInput(
                      context,
                      controller,
                      'img_border',
                      _tr("line_color", "Warna Bingkai"),
                      currentElement.borderColorHex,
                      (val) {
                        controller.recordUndoSnapshot();
                        currentElement.borderColorHex = val;
                      },
                    ),
                  ],

                  if (isCodeEl) ...[
                    const SizedBox(height: 4),
                    _colorInput(
                      context,
                      controller,
                      'qr_fg',
                      _tr("qr_color", "Warna Kode"),
                      currentElement.colorHex,
                      (val) {
                        controller.recordUndoSnapshot();
                        currentElement.colorHex = val;
                      },
                    ),
                    _colorInput(
                      context,
                      controller,
                      'qr_bg',
                      _tr("badge_bg_color", "Latar Kode"),
                      currentElement.bgColorHex,
                      (val) {
                        controller.recordUndoSnapshot();
                        currentElement.bgColorHex = val;
                      },
                      allowClear: true,
                    ),
                  ],
                ],
              ],
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  /// Panel konfigurasi QR Code & Barcode Dinamis (Pilih Tipe 2D/1D, Pilih Sumber Data, atau Ketik Kustom)
  Widget _buildDynamicCodeConfigSection(
    BuildContext context,
    StudentIdCardPrintController controller,
    IdCardElement codeEl,
  ) {
    final theme = Theme.of(context);
    final bool isBarcode = codeEl.codeType == 'barcode' || codeEl.shapeType == 'barcode';
    final String activeTemplate = codeEl.codeData.trim().isNotEmpty ? codeEl.codeData.trim() : '{user_id}';
    final String instName = controller.setting.schoolSetting.value?.name ?? _tr("school_name_placeholder", "SMA NEGERI 1 ARJASA");
    final String resolvedPreview = StudentIdCardPrintController.resolveDynamicCodePayload(
      codeEl,
      item: controller.currentPreviewItem,
      schoolName: instName,
      runningYear: controller.activeRunningYear,
    );

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: _canvaAccentColor.withOpacity(0.22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isBarcode ? Remix.barcode_line : Icons.qr_code_2,
                size: 14,
                color: _canvaAccentColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  "Pengaturan QR Code & Barcode Dinamis",
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Pilihan Tipe Kode: QR Code (2D) vs Barcode (1D)
          Row(
            children: [
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => controller.setElementCodeType(codeEl, 'qr'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: !isBarcode ? theme.primaryColor : theme.scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.qr_code_2,
                          size: 13,
                          color: !isBarcode ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.7),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          "QR Code (2D)",
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: !isBarcode ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => controller.setElementCodeType(codeEl, 'barcode'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: isBarcode ? theme.primaryColor : theme.scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Remix.barcode_line,
                          size: 13,
                          color: isBarcode ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.7),
                        ),
                        const SizedBox(width: 5),
                        Text(
                          "Barcode (1D)",
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: isBarcode ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.75),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          Text(
            "Pilih Sumber Data Kode:",
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface.withOpacity(0.75),
            ),
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: controller.qrDataPresets.map((preset) {
              final bool isPresetSelected = activeTemplate == preset.template || (preset.key == 'official_id' && activeTemplate == '{id}') || (preset.key == 'full_name' && activeTemplate == '{name}') || (preset.key == 'class_or_role' && activeTemplate == '{class}');
              return Tooltip(
                message: preset.subtitle,
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => controller.setElementCodeData(codeEl, preset.template),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4.5),
                    decoration: BoxDecoration(
                      color: isPresetSelected ? _canvaAccentColor : theme.scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: isPresetSelected ? _canvaAccentColor : theme.dividerColor.withOpacity(0.12),
                      ),
                    ),
                    child: Text(
                      preset.label,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: isPresetSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.8),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 8),

          Text(
            "Format Isi Data QR/Barcode (Bisa Diedit Bebas):",
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface.withOpacity(0.68),
            ),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: controller.codeDataTextController,
            style: AppDecoration.inputTextStyle(context)?.copyWith(
              fontWeight: FontWeight.w500,
              fontSize: 11.5,
            ),
            decoration: _modernInputDecoration(
              context,
              hintText: "Contoh: {student_id} atau {student_id} - {student_name}",
              bgColor: theme.scaffoldBackgroundColor,
              borderRadius: 7,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            ),
            onChanged: (v) {
              codeEl.codeData = v;
              if (codeEl.shapeType == 'qr' || codeEl.shapeType == 'barcode') {
                codeEl.label = v;
              }
              controller.refreshTemplate();
            },
          ),
          const SizedBox(height: 5),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: controller.dynamicVariableChips.map((chip) {
              return InkWell(
                borderRadius: BorderRadius.circular(5),
                onTap: () => controller.insertVariableIntoCodeData(codeEl, chip.token),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                  decoration: BoxDecoration(
                    color: _canvaAccentColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(color: _canvaAccentColor.withOpacity(0.22)),
                  ),
                  child: Text(
                    '+ ${chip.label}',
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: _canvaAccentColor,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              "Hasil Scan Pratinjau: $resolvedPreview",
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w600,
                color: theme.primaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShapeTypeChip(
    BuildContext context,
    StudentIdCardPrintController controller,
    IdCardElement el,
    String typeKey,
    String label,
    IconData icon,
  ) {
    final theme = Theme.of(context);
    final bool isSelected = el.shapeType == typeKey || (typeKey == 'rectangle' && el.shapeType.isEmpty);
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () {
          controller.recordUndoSnapshot();
          el.shapeType = typeKey;
          controller.refreshTemplate();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
          decoration: BoxDecoration(
            color: isSelected ? theme.primaryColor : theme.cardColor,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isSelected ? theme.primaryColor : theme.dividerColor.withOpacity(0.1),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 11.5,
                color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.7),
              ),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.75),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickAlignToolbar(
    BuildContext context,
    StudentIdCardPrintController controller,
    IdCardElement el,
    double realWidth,
    double realHeight,
  ) {
    final double elemH = el.h > 0 ? el.h : (el.fontSize > 0 ? el.fontSize * 1.3 : 16.0);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _tr("quick_position", "Perataan Cepat di Kartu"),
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _buildQuickAlignIconBtn(
                context,
                icon: Remix.align_left,
                tooltip: _tr("align_left_edge", "Tepi Kiri"),
                onTap: () {
                  controller.recordUndoSnapshot();
                  el.x = 4.0;
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 4),
              _buildQuickAlignIconBtn(
                context,
                icon: Remix.align_center,
                tooltip: _tr("align_center_horizontal", "Tengah Horizontal"),
                onTap: () {
                  controller.recordUndoSnapshot();
                  el.x = math.max(0.0, (realWidth - el.w) / 2);
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 4),
              _buildQuickAlignIconBtn(
                context,
                icon: Remix.align_right,
                tooltip: _tr("align_right_edge", "Tepi Kanan"),
                onTap: () {
                  controller.recordUndoSnapshot();
                  el.x = math.max(0.0, realWidth - el.w - 4.0);
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 4),
              _buildQuickAlignIconBtn(
                context,
                icon: Remix.align_top,
                tooltip: _tr("align_top_edge", "Tepi Atas"),
                onTap: () {
                  controller.recordUndoSnapshot();
                  el.y = 4.0;
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 4),
              _buildQuickAlignIconBtn(
                context,
                icon: Remix.align_vertically,
                tooltip: _tr("align_center_vertical", "Tengah Vertikal"),
                onTap: () {
                  controller.recordUndoSnapshot();
                  el.y = math.max(0.0, (realHeight - elemH) / 2);
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 4),
              _buildQuickAlignIconBtn(
                context,
                icon: Remix.align_bottom,
                tooltip: _tr("align_bottom_edge", "Tepi Bawah"),
                onTap: () {
                  controller.recordUndoSnapshot();
                  el.y = math.max(0.0, realHeight - elemH - 4.0);
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 4),
              _buildQuickAlignIconBtn(
                context,
                icon: Remix.focus_2_line,
                tooltip: _tr("center_exactly_on_card", "Tepat di Tengah Kartu"),
                onTap: () {
                  controller.recordUndoSnapshot();
                  el.x = math.max(0.0, (realWidth - el.w) / 2);
                  el.y = math.max(0.0, (realHeight - elemH) / 2);
                  controller.refreshTemplate();
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAlignIconBtn(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Expanded(
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(6),
          child: Container(
            height: 26,
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
            ),
            child: Icon(icon, size: 13, color: theme.primaryColor),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactTextStyleBar(
    BuildContext context,
    StudentIdCardPrintController controller,
    IdCardElement element,
  ) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _miniStyleToggleBtn(
                context,
                icon: Remix.align_left,
                isActive: element.textAlign == 'left',
                onTap: () {
                  controller.recordUndoSnapshot();
                  element.textAlign = 'left';
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 3),
              _miniStyleToggleBtn(
                context,
                icon: Remix.align_center,
                isActive: element.textAlign == 'center',
                onTap: () {
                  controller.recordUndoSnapshot();
                  element.textAlign = 'center';
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 3),
              _miniStyleToggleBtn(
                context,
                icon: Remix.align_right,
                isActive: element.textAlign == 'right',
                onTap: () {
                  controller.recordUndoSnapshot();
                  element.textAlign = 'right';
                  controller.refreshTemplate();
                },
              ),
            ],
          ),
          Container(
            width: 1,
            height: 18,
            color: theme.dividerColor.withOpacity(0.1),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _miniStyleToggleBtn(
                context,
                icon: Remix.bold,
                isActive: element.isBold,
                onTap: () {
                  controller.recordUndoSnapshot();
                  element.isBold = !element.isBold;
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 3),
              _miniStyleToggleBtn(
                context,
                icon: Remix.italic,
                isActive: element.isItalic,
                onTap: () {
                  controller.recordUndoSnapshot();
                  element.isItalic = !element.isItalic;
                  controller.refreshTemplate();
                },
              ),
            ],
          ),
          Container(
            width: 1,
            height: 18,
            color: theme.dividerColor.withOpacity(0.1),
          ),
          Flexible(
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () {
                _showColorPicker(
                  context,
                  _tr("text_color", "Warna Teks"),
                  element.colorHex,
                  (newColor) {
                    controller.recordUndoSnapshot();
                    element.colorHex = newColor;
                    controller.refreshTemplate();
                  },
                );
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: _parseColor(element.colorHex),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: Colors.grey.withOpacity(0.3)),
                    ),
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      element.colorHex.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStyleToggleBtn(
    BuildContext context, {
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: isActive ? theme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(5),
        ),
        child: Icon(
          icon,
          size: 13,
          color: isActive ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.65),
        ),
      ),
    );
  }

  Widget _colorInput(
    BuildContext context,
    StudentIdCardPrintController controller,
    String ctrlKey,
    String label,
    String value,
    ValueChanged<String> onChanged, {
    bool allowClear = false,
  }) {
    final theme = Theme.of(context);
    final textCtrl = controller.colorTextControllerFor(ctrlKey, value);

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 74,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.onSurface.withOpacity(0.78),
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: textCtrl,
              style: AppDecoration.inputTextStyle(context)?.copyWith(
                fontWeight: FontWeight.w500,
                fontSize: 11.5,
              ),
              decoration: _modernInputDecoration(
                context,
                hintText: "#FFFFFF",
                bgColor: theme.cardColor,
                borderRadius: 7,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 9,
                ),
              ),
              onSubmitted: (newVal) {
                onChanged(newVal.trim());
                controller.refreshTemplate();
              },
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            borderRadius: BorderRadius.circular(7),
            onTap: () {
              _showColorPicker(
                context,
                '${_tr("choose", "Pilih")} $label',
                value,
                (newColor) {
                  onChanged(newColor);
                  controller.refreshTemplate();
                },
              );
            },
            child: Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: value.isEmpty ? Colors.white : _parseColor(value),
                border: Border.all(color: Colors.grey.withOpacity(0.28)),
                borderRadius: BorderRadius.circular(7),
              ),
              child: value.isEmpty
                  ? const Icon(
                      Icons.format_color_reset_outlined,
                      size: 14,
                      color: Colors.grey,
                    )
                  : null,
            ),
          ),
          if (allowClear && value.isNotEmpty) ...[
            const SizedBox(width: 4),
            InkWell(
              onTap: () {
                onChanged('');
                controller.refreshTemplate();
              },
              child: const Icon(
                EvaIcons.close,
                size: 15,
                color: Colors.redAccent,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String title) {
    return Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.75),
      ),
    );
  }

  Widget _compactCard(BuildContext context, {required Widget child}) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
      ),
      child: child,
    );
  }

  Widget _compactIconButton(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    Color? color,
    bool isLoading = false,
  }) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: isLoading ? null : onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
          ),
          alignment: Alignment.center,
          child: isLoading
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: LoadingAnimationWidget(),
                )
              : Icon(icon, size: 15, color: color ?? theme.primaryColor),
        ),
      ),
    );
  }

  Widget _miniAddChip(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3.5),
        decoration: BoxDecoration(
          color: theme.primaryColor.withOpacity(0.08),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: theme.primaryColor),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: theme.primaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryTabItem(
    BuildContext context,
    StudentIdCardPrintController controller,
    String title,
    String categoryKey,
    String currentCat,
  ) {
    final theme = Theme.of(context);
    final bool isSelected = currentCat == categoryKey;
    return Expanded(
      child: InkWell(
        onTap: () => controller.setTargetCategory(categoryKey),
        borderRadius: BorderRadius.circular(7),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? theme.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(7),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.65),
            ),
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // CANVA-STYLE MINIMALIST SELECTION BORDER & MICRO-HANDLES ON CARD CANVAS
  // ===========================================================================
  Widget _buildCanvaCornerDot() {
    return Container(
      width: 3.4,
      height: 3.4,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(0.75),
        border: Border.all(color: _canvaAccentColor, width: 0.45),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.14),
            blurRadius: 1.0,
          ),
        ],
      ),
    );
  }

  Widget _wrapSelectable(
    BuildContext context,
    StudentIdCardPrintController controller,
    IdCardElement el,
    String elementName,
    Widget child, {
    required double realWidth,
    required double realHeight,
    String cardSide = 'front',
    bool isText = false,
    bool isShape = false,
  }) {
    if (!el.isVisible) return const SizedBox.shrink();

    final bool isSelected = controller.activeSide.value == cardSide && controller.selectedElement.value == elementName;
    final bool isCodeEl = controller.isCodeElementKey(elementName);
    final bool isSquareQr = isCodeEl && el.codeType != 'barcode' && el.shapeType != 'barcode';

    final Widget content = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.selectElementOnCanvasSide(cardSide, elementName),
      onDoubleTap: () {
        controller.selectElementOnCanvasSide(cardSide, elementName);
        _showRenameElementDialog(context, controller, el, elementName);
      },
      onPanStart: (_) {
        controller.selectElementOnCanvasSide(cardSide, elementName);
        controller.recordUndoSnapshot();
      },
      onPanUpdate: (details) {
        controller.moveElementByDelta(
          el,
          details.delta.dx,
          details.delta.dy,
          realWidth,
          realHeight,
          isText: isText,
          isShape: isShape,
        );
      },
      onPanEnd: (_) => controller.clearSnapGuides(),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Transform.rotate(
            angle: el.rotation * math.pi / 180,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: math.max(0.0, el.w),
                  height: isText ? null : math.max(0.0, el.h),
                  padding: (isText && el.bgColorHex.isNotEmpty) ? const EdgeInsets.symmetric(horizontal: 4, vertical: 2) : null,
                  decoration: (isText && el.bgColorHex.isNotEmpty)
                      ? BoxDecoration(
                          color: _parseColor(el.bgColorHex),
                          borderRadius: BorderRadius.circular(
                            el.borderRadius > 0 ? el.borderRadius : 2.0,
                          ),
                        )
                      : null,
                  child: isText ? SizedBox(width: math.max(0.0, el.w), child: child) : SizedBox.expand(child: child),
                ),
                if (isSelected)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.transparent,
                          border: Border.all(
                            color: _canvaAccentColor,
                            width: 0.45,
                          ),
                          borderRadius: BorderRadius.circular(0.6),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),

          if (isSelected)
            Positioned(
              left: -1.7,
              top: -1.7,
              child: IgnorePointer(child: _buildCanvaCornerDot()),
            ),
          if (isSelected)
            Positioned(
              right: -1.7,
              top: -1.7,
              child: IgnorePointer(child: _buildCanvaCornerDot()),
            ),
          if (isSelected)
            Positioned(
              left: -1.7,
              bottom: -1.7,
              child: IgnorePointer(child: _buildCanvaCornerDot()),
            ),

          if (isSelected && !isSquareQr)
            Positioned(
              right: -5.5,
              top: 0,
              bottom: 0,
              child: Center(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) => controller.recordUndoSnapshot(),
                  onPanUpdate: (details) {
                    controller.resizeElementByDelta(
                      el,
                      details.delta.dx,
                      0,
                      realWidth,
                      realHeight,
                      isText: isText,
                      isQR: isCodeEl,
                      isShape: isShape,
                      widthOnly: true,
                    );
                  },
                  child: Container(
                    width: 11,
                    height: 14,
                    color: Colors.transparent,
                    alignment: Alignment.center,
                    child: Container(
                      width: 1.5,
                      height: 5.2,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(1.0),
                        border: Border.all(
                          color: _canvaAccentColor,
                          width: 0.45,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          if (isSelected)
            Positioned(
              right: -6.0,
              bottom: -6.0,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) => controller.recordUndoSnapshot(),
                onPanUpdate: (details) {
                  controller.resizeElementByDelta(
                    el,
                    details.delta.dx,
                    details.delta.dy,
                    realWidth,
                    realHeight,
                    isText: isText,
                    isQR: isCodeEl,
                    isShape: isShape,
                  );
                },
                child: Container(
                  width: 12,
                  height: 12,
                  color: Colors.transparent,
                  alignment: Alignment.center,
                  child: _buildCanvaCornerDot(),
                ),
              ),
            ),
        ],
      ),
    );

    return Positioned(left: el.x, top: el.y, child: content);
  }

  // ===========================================================================
  // CANVA-STYLE FLOATING CONTEXTUAL TOOLBAR ABOVE CARD CANVAS
  // ===========================================================================
  Widget _buildCanvaFloatingToolbar(
    BuildContext context,
    StudentIdCardPrintController controller,
    IdCardElement currentElement,
    double realWidth,
    double realHeight,
  ) {
    final theme = Theme.of(context);
    final String sel = controller.selectedElement.value;
    final bool isCodeEl = controller.isCodeElementKey(sel);
    final bool isShape = sel.startsWith('custom_shape_') && !isCodeEl;
    final bool isImage = ['photo_element', 'school_logo_element'].contains(sel) || sel.startsWith('custom_image_');
    final bool isText = !isImage && !isCodeEl && !isShape;
    final bool isCustom = sel.startsWith('custom_label_') || sel.startsWith('custom_shape_') || sel.startsWith('custom_image_');

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: Center(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: _canvaAccentColor.withOpacity(0.28),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: _canvaAccentColor.withOpacity(0.08),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _showRenameElementDialog(
                    context,
                    controller,
                    currentElement,
                    sel,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: _canvaAccentColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          controller.elementDisplayLabel(sel),
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _canvaAccentColor,
                          ),
                        ),
                        const SizedBox(width: 3),
                        const Icon(
                          EvaIcons.edit2Outline,
                          size: 10,
                          color: _canvaAccentColor,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),

                if (isCodeEl) ...[
                  _canvaToolbarBtn(
                    context,
                    icon: Icons.qr_code_2,
                    tooltip: "Mode QR Code (2D)",
                    isActive: currentElement.codeType != 'barcode' && currentElement.shapeType != 'barcode',
                    onTap: () => controller.setElementCodeType(currentElement, 'qr'),
                  ),
                  _canvaToolbarBtn(
                    context,
                    icon: Remix.barcode_line,
                    tooltip: "Mode Barcode (1D)",
                    isActive: currentElement.codeType == 'barcode' || currentElement.shapeType == 'barcode',
                    onTap: () => controller.setElementCodeType(currentElement, 'barcode'),
                  ),
                  _toolbarDivider(theme),
                ],

                if (isText) ...[
                  _canvaToolbarBtn(
                    context,
                    icon: Icons.remove,
                    tooltip: _tr("decrease_font", "Perkecil Huruf"),
                    onTap: () {
                      controller.recordUndoSnapshot();
                      currentElement.fontSize = double.parse(
                        (currentElement.fontSize - 0.5).clamp(5.0, 42.0).toStringAsFixed(1),
                      );
                      controller.refreshTemplate();
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Text(
                      currentElement.fontSize.toStringAsFixed(1),
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  _canvaToolbarBtn(
                    context,
                    icon: Icons.add,
                    tooltip: _tr("increase_font", "Perbesar Huruf"),
                    onTap: () {
                      controller.recordUndoSnapshot();
                      currentElement.fontSize = double.parse(
                        (currentElement.fontSize + 0.5).clamp(5.0, 42.0).toStringAsFixed(1),
                      );
                      controller.refreshTemplate();
                    },
                  ),
                  _toolbarDivider(theme),
                  _canvaToolbarBtn(
                    context,
                    icon: Remix.bold,
                    tooltip: "Bold",
                    isActive: currentElement.isBold,
                    onTap: () {
                      controller.recordUndoSnapshot();
                      currentElement.isBold = !currentElement.isBold;
                      controller.refreshTemplate();
                    },
                  ),
                  _canvaToolbarBtn(
                    context,
                    icon: Remix.italic,
                    tooltip: "Italic",
                    isActive: currentElement.isItalic,
                    onTap: () {
                      controller.recordUndoSnapshot();
                      currentElement.isItalic = !currentElement.isItalic;
                      controller.refreshTemplate();
                    },
                  ),
                  _canvaToolbarBtn(
                    context,
                    icon: currentElement.textAlign == 'center' ? Remix.align_center : (currentElement.textAlign == 'right' ? Remix.align_right : Remix.align_left),
                    tooltip: _tr("text_alignment", "Perataan Teks"),
                    onTap: () {
                      controller.recordUndoSnapshot();
                      if (currentElement.textAlign == 'left') {
                        currentElement.textAlign = 'center';
                      } else if (currentElement.textAlign == 'center') {
                        currentElement.textAlign = 'right';
                      } else {
                        currentElement.textAlign = 'left';
                      }
                      controller.refreshTemplate();
                    },
                  ),
                  const SizedBox(width: 3),
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      _showColorPicker(
                        context,
                        _tr("text_color", "Warna Teks"),
                        currentElement.colorHex,
                        (c) {
                          controller.recordUndoSnapshot();
                          currentElement.colorHex = c;
                          controller.refreshTemplate();
                        },
                      );
                    },
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: _parseColor(currentElement.colorHex),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.grey.withOpacity(0.35),
                        ),
                      ),
                    ),
                  ),
                  _toolbarDivider(theme),
                ],

                if (isShape) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      _showColorPicker(
                        context,
                        _tr("shape_fill_color", "Warna Isi"),
                        currentElement.colorHex,
                        (c) {
                          controller.recordUndoSnapshot();
                          currentElement.colorHex = c;
                          controller.refreshTemplate();
                        },
                      );
                    },
                    child: Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: currentElement.colorHex.isEmpty ? Colors.white : _parseColor(currentElement.colorHex),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.grey.withOpacity(0.35),
                        ),
                      ),
                    ),
                  ),
                  _toolbarDivider(theme),
                ],

                _canvaToolbarBtn(
                  context,
                  icon: Remix.align_center,
                  tooltip: _tr("align_center_horizontal", "Tengah Horizontal"),
                  onTap: () {
                    controller.recordUndoSnapshot();
                    currentElement.x = double.parse(
                      math.max(0.0, (realWidth - currentElement.w) / 2).toStringAsFixed(1),
                    );
                    controller.refreshTemplate();
                  },
                ),
                _canvaToolbarBtn(
                  context,
                  icon: Remix.align_vertically,
                  tooltip: _tr("align_center_vertical", "Tengah Vertikal"),
                  onTap: () {
                    controller.recordUndoSnapshot();
                    final double eh = currentElement.h > 0 ? currentElement.h : currentElement.fontSize * 1.3;
                    currentElement.y = double.parse(
                      math.max(0.0, (realHeight - eh) / 2).toStringAsFixed(1),
                    );
                    controller.refreshTemplate();
                  },
                ),
                _canvaToolbarBtn(
                  context,
                  icon: Remix.send_to_back,
                  tooltip: _tr("send_to_back", "Ke Paling Belakang"),
                  onTap: () => controller.sendElementToBack(currentElement),
                ),
                _canvaToolbarBtn(
                  context,
                  icon: Remix.bring_to_front,
                  tooltip: _tr("send_to_top", "Ke Paling Depan"),
                  onTap: () => controller.sendElementToTop(currentElement),
                ),
                if (isCustom)
                  _canvaToolbarBtn(
                    context,
                    icon: Icons.copy_outlined,
                    tooltip: _tr("duplicate_element", "Duplikat Elemen"),
                    onTap: controller.duplicateSelectedCustomElement,
                  ),
                _canvaToolbarBtn(
                  context,
                  icon: isCustom ? EvaIcons.trash2Outline : EvaIcons.eyeOff2Outline,
                  tooltip: isCustom ? _tr("delete", "Hapus Elemen") : _tr("hide_element", "Sembunyikan Elemen"),
                  color: Colors.redAccent,
                  onTap: () {
                    controller.recordUndoSnapshot();
                    final layout = controller.activeLayout;
                    if (sel.startsWith('custom_label_')) {
                      final idx = int.tryParse(sel.replaceAll('custom_label_', '')) ?? 1;
                      if (idx - 1 >= 0 && idx - 1 < layout.customLabels.length) {
                        layout.customLabels.removeAt(idx - 1);
                      }
                    } else if (sel.startsWith('custom_shape_')) {
                      final idx = int.tryParse(sel.replaceAll('custom_shape_', '')) ?? 1;
                      if (idx - 1 >= 0 && idx - 1 < layout.customShapes.length) {
                        layout.customShapes.removeAt(idx - 1);
                      }
                    } else if (sel.startsWith('custom_image_')) {
                      final idx = int.tryParse(sel.replaceAll('custom_image_', '')) ?? 1;
                      if (idx - 1 >= 0 && idx - 1 < layout.customImages.length) {
                        layout.customImages.removeAt(idx - 1);
                      }
                    } else {
                      currentElement.isVisible = false;
                    }
                    controller.selectElementOnCanvas('select_element_placeholder');
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _toolbarDivider(ThemeData theme) {
    return Container(
      width: 1,
      height: 14,
      margin: const EdgeInsets.symmetric(horizontal: 5),
      color: theme.dividerColor.withOpacity(0.12),
    );
  }

  Widget _canvaToolbarBtn(
    BuildContext context, {
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    bool isActive = false,
    Color? color,
  }) {
    final theme = Theme.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          width: 22,
          height: 22,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            color: isActive ? _canvaAccentColor.withOpacity(0.15) : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Icon(
            icon,
            size: 12.5,
            color: color ?? (isActive ? _canvaAccentColor : theme.colorScheme.onSurface.withOpacity(0.75)),
          ),
        ),
      ),
    );
  }

  /// Chip komponen di bagian atas pratinjau:
  /// - Klik (`onTap`): memilih elemen jika sudah ada di kartu (tanpa menggeser/menghilangkannya!),
  ///   atau menampilkan kembali jika sedang tersembunyi.
  /// - Seret (`Draggable`): memindahkan elemen ke posisi yang di-drop di kartu.
  Widget _buildDraggableToolboxChip(
    BuildContext context, {
    required StudentIdCardPrintController controller,
    required String elementType,
    required String label,
    required IconData icon,
    required double realWidth,
    required double realHeight,
    bool isAlreadyVisibleOnCard = false,
    bool isCurrentlySelected = false,
  }) {
    final theme = Theme.of(context);
    final chip = Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isCurrentlySelected ? _canvaAccentColor.withOpacity(0.12) : theme.cardColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isCurrentlySelected ? _canvaAccentColor : theme.dividerColor.withOpacity(0.1),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 11.5,
            color: isCurrentlySelected ? _canvaAccentColor : theme.primaryColor,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: isCurrentlySelected ? FontWeight.w600 : FontWeight.w500,
              color: isCurrentlySelected ? _canvaAccentColor : theme.colorScheme.onSurface,
            ),
          ),
          if (isAlreadyVisibleOnCard) ...[
            const SizedBox(width: 4),
            Container(
              width: 5,
              height: 5,
              decoration: const BoxDecoration(
                color: Color(0xFF10B981),
                shape: BoxShape.circle,
              ),
            ),
          ],
        ],
      ),
    );

    return Padding(
      padding: const EdgeInsets.only(right: 5),
      child: Draggable<String>(
        data: elementType,
        feedback: Material(
          color: Colors.transparent,
          child: Opacity(opacity: 0.9, child: chip),
        ),
        childWhenDragging: Opacity(opacity: 0.4, child: chip),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () {
            controller.onTapToolboxChip(
              elementType: elementType,
              cardW: realWidth,
              cardH: realHeight,
            );
          },
          child: chip,
        ),
      ),
    );
  }

  Widget _previewPanel(
    BuildContext context,
    StudentIdCardPrintController controller,
  ) {
    final theme = Theme.of(context);

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: Obx(() {
        if (controller.template.value == null) {
          return const Center(child: LoadingAnimationWidget());
        }

        final String instName = controller.setting.schoolSetting.value?.name ?? _tr("school_name_placeholder", "SMA NEGERI 1 ARJASA");
        final String? instLogo = StudentIdCardPrintController.normalizeValidImageUrl(
          controller.setting.schoolSetting.value?.logo,
        );
        final bool isVert = controller.template.value!.activeOrientation == 'vertical';
        final double realWidth = isVert ? 153 : 244;
        final double realHeight = isVert ? 244 : 153;
        final IdCardLayoutModel layout = controller.activeLayout;
        final String sel = controller.selectedElement.value;
        final IdCardElement? currentElement = controller.getElementByKey(sel);

        final String paper = controller.template.value?.paperSize ?? 'A4';
        final String fAlign = _alignLabel(controller.frontPrintAlign.value);
        final String bAlign = _alignLabel(controller.backPrintAlign.value);
        final bool snapOn = controller.snapToCenterEnabled.value;
        final previewList = controller.activePreviewItems;
        final int totalPreview = previewList.length;
        final int currIdx = totalPreview > 0 ? (controller.previewItemIndex.value.clamp(0, totalPreview - 1) + 1) : 0;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _previewTogglePill(
                              context,
                              label: _tr("side_by_side_short", "Depan + Belakang (Lipat PVC)"),
                              isActive: controller.previewSideBySide.value,
                              onTap: () => controller.previewSideBySide.value = true,
                            ),
                            _previewTogglePill(
                              context,
                              label: _tr("front", "Depan Saja"),
                              isActive: !controller.previewSideBySide.value && controller.activeSide.value == 'front',
                              onTap: () {
                                controller.previewSideBySide.value = false;
                                controller.switchSide(0);
                              },
                            ),
                            _previewTogglePill(
                              context,
                              label: _tr("back", "Belakang Saja"),
                              isActive: !controller.previewSideBySide.value && controller.activeSide.value == 'back',
                              onTap: () {
                                controller.previewSideBySide.value = false;
                                controller.switchSide(1);
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      _buildUndoRedoButtons(context, controller),
                    ],
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (totalPreview > 0) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: theme.cardColor,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: theme.dividerColor.withOpacity(0.08),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  InkWell(
                                    onTap: controller.prevPreviewItem,
                                    child: Icon(
                                      Icons.chevron_left,
                                      size: 15,
                                      color: theme.primaryColor,
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Text(
                                      "$currIdx/$totalPreview",
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w600,
                                        color: theme.primaryColor,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: controller.nextPreviewItem,
                                    child: Icon(
                                      Icons.chevron_right,
                                      size: 15,
                                      color: theme.primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                          ],
                          InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => controller.snapToCenterEnabled.value = !snapOn,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: snapOn ? theme.primaryColor.withOpacity(0.12) : theme.cardColor,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: snapOn ? theme.primaryColor : theme.dividerColor.withOpacity(0.08),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Remix.focus_2_line,
                                    size: 11.5,
                                    color: snapOn ? theme.primaryColor : theme.disabledColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    _tr("magnetic_snap", "Snap Tengah"),
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w600,
                                      color: snapOn ? theme.primaryColor : theme.disabledColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: theme.cardColor,
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color: theme.dividerColor.withOpacity(0.06),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Remix.file_paper_2_line,
                                  size: 12,
                                  color: theme.primaryColor,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  (controller.printFront.value && controller.printBack.value && controller.printSideBySideFold.value) ? "$paper • ${_tr("pvc_fold_badge", "Lipat PVC Berdampingan")} ($fAlign)" : "$paper • ${_tr("front", "Depan")}: $fAlign | ${_tr("back", "Belakang")}: $bAlign",
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w500,
                                    color: theme.colorScheme.onSurface.withOpacity(0.7),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _previewTogglePill(
                          context,
                          label: _tr("vert", "Vertikal"),
                          isActive: isVert,
                          onTap: () => controller.switchOrientation('vertical'),
                        ),
                        _previewTogglePill(
                          context,
                          label: _tr("horz", "Horizontal"),
                          isActive: !isVert,
                          onTap: () => controller.switchOrientation('horizontal'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // DRAGGABLE TOOLBOX CHIPS (KLIK UNTUK PILIH TANPA MENGHILANGKAN ELEMEN!)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    Text(
                      _tr("drag_component_to_card", "Komponen Kartu:"),
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface.withOpacity(0.6),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _buildDraggableToolboxChip(
                      context,
                      controller: controller,
                      elementType: 'photo_element',
                      label: controller.dynamicPhotoFieldLabel,
                      icon: EvaIcons.personOutline,
                      realWidth: realWidth,
                      realHeight: realHeight,
                      isAlreadyVisibleOnCard: layout.photo.isVisible,
                      isCurrentlySelected: sel == 'photo_element',
                    ),
                    _buildDraggableToolboxChip(
                      context,
                      controller: controller,
                      elementType: 'qr_code_element',
                      label: layout.qrCode.codeType == 'barcode' ? "Barcode Utama" : _tr("user_qr_code_field_label", "QR Code Utama"),
                      icon: layout.qrCode.codeType == 'barcode' ? Remix.barcode_line : Icons.qr_code_2,
                      realWidth: realWidth,
                      realHeight: realHeight,
                      isAlreadyVisibleOnCard: layout.qrCode.isVisible,
                      isCurrentlySelected: sel == 'qr_code_element',
                    ),
                    _buildDraggableToolboxChip(
                      context,
                      controller: controller,
                      elementType: 'name_element',
                      label: controller.dynamicNameFieldLabel,
                      icon: Remix.text,
                      realWidth: realWidth,
                      realHeight: realHeight,
                      isAlreadyVisibleOnCard: layout.name.isVisible,
                      isCurrentlySelected: sel == 'name_element',
                    ),
                    _buildDraggableToolboxChip(
                      context,
                      controller: controller,
                      elementType: 'nisn_nip_element',
                      label: controller.dynamicIdFieldLabel,
                      icon: Icons.tag,
                      realWidth: realWidth,
                      realHeight: realHeight,
                      isAlreadyVisibleOnCard: layout.nisn.isVisible,
                      isCurrentlySelected: sel == 'nisn_nip_element',
                    ),
                    _buildDraggableToolboxChip(
                      context,
                      controller: controller,
                      elementType: 'class_position_element',
                      label: controller.dynamicClassOrRoleFieldLabel,
                      icon: EvaIcons.peopleOutline,
                      realWidth: realWidth,
                      realHeight: realHeight,
                      isAlreadyVisibleOnCard: layout.className.isVisible,
                      isCurrentlySelected: sel == 'class_position_element',
                    ),
                    _buildDraggableToolboxChip(
                      context,
                      controller: controller,
                      elementType: 'school_logo_element',
                      label: _tr("school_logo_field_label", "Logo Sekolah"),
                      icon: EvaIcons.shield,
                      realWidth: realWidth,
                      realHeight: realHeight,
                      isAlreadyVisibleOnCard: layout.schoolLogo.isVisible,
                      isCurrentlySelected: sel == 'school_logo_element',
                    ),
                    _buildDraggableToolboxChip(
                      context,
                      controller: controller,
                      elementType: 'school_name_element',
                      label: _tr("school_name_field_label", "Nama Sekolah"),
                      icon: Remix.building_4_line,
                      realWidth: realWidth,
                      realHeight: realHeight,
                      isAlreadyVisibleOnCard: layout.schoolName.isVisible,
                      isCurrentlySelected: sel == 'school_name_element',
                    ),
                    _buildDraggableToolboxChip(
                      context,
                      controller: controller,
                      elementType: 'new_custom_qr',
                      label: "+ QR Code",
                      icon: Icons.qr_code_2,
                      realWidth: realWidth,
                      realHeight: realHeight,
                    ),
                    _buildDraggableToolboxChip(
                      context,
                      controller: controller,
                      elementType: 'new_custom_barcode',
                      label: "+ Barcode",
                      icon: Remix.barcode_line,
                      realWidth: realWidth,
                      realHeight: realHeight,
                    ),
                    _buildDraggableToolboxChip(
                      context,
                      controller: controller,
                      elementType: 'new_custom_label',
                      label: _tr("add_text_short", "+ Teks"),
                      icon: Remix.text,
                      realWidth: realWidth,
                      realHeight: realHeight,
                    ),
                    _buildDraggableToolboxChip(
                      context,
                      controller: controller,
                      elementType: 'new_shape_rectangle',
                      label: _tr("add_rectangle_short", "+ Kotak"),
                      icon: Remix.stop_line,
                      realWidth: realWidth,
                      realHeight: realHeight,
                    ),
                    _buildDraggableToolboxChip(
                      context,
                      controller: controller,
                      elementType: 'new_shape_circle',
                      label: _tr("add_circle_short", "+ Lingkaran"),
                      icon: Remix.checkbox_blank_circle_line,
                      realWidth: realWidth,
                      realHeight: realHeight,
                    ),
                  ],
                ),
              ),
            ),

            if (currentElement != null && currentElement.isVisible)
              _buildCanvaFloatingToolbar(
                context,
                controller,
                currentElement,
                realWidth,
                realHeight,
              ),

            // ISOLATED REPAINTBOUNDARY CARD CANVAS (MENDUKUNG MODE BERDAMPINGAN DEPAN-BELAKANG PVC LIPAT)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: SizedBox.expand(
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: controller.previewSideBySide.value
                        ? _buildSideBySideCanvasPair(
                            context,
                            controller: controller,
                            frontLayout: controller.activeFrontLayout,
                            backLayout: controller.activeBackLayout,
                            instName: instName,
                            instLogo: instLogo,
                            realWidth: realWidth,
                            realHeight: realHeight,
                          )
                        : _buildInteractiveSingleCardCanvas(
                            context,
                            controller: controller,
                            cardKey: controller.cardCanvasGlobalKey,
                            cardSide: controller.activeSide.value,
                            layout: layout,
                            instName: instName,
                            instLogo: instLogo,
                            realWidth: realWidth,
                            realHeight: realHeight,
                          ),
                  ),
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                _tr(
                  "canvas_drag_hint",
                  "Tip: Klik elemen pada kartu untuk mengedit, geser untuk memindahkan, atau gunakan tombol Undo/Redo di atas.",
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  color: theme.colorScheme.onSurface.withOpacity(0.45),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }

  Widget _buildSideBySideCanvasPair(
    BuildContext context, {
    required StudentIdCardPrintController controller,
    required IdCardLayoutModel frontLayout,
    required IdCardLayoutModel backLayout,
    required String instName,
    required String? instLogo,
    required double realWidth,
    required double realHeight,
  }) {
    final theme = Theme.of(context);
    final bool isFrontActive = controller.activeSide.value == 'front';
    final bool isBackActive = controller.activeSide.value == 'back';
    final double gapPt = controller.foldGap.value.clamp(0.0, 40.0);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Header indikator Sisi Depan & Sisi Belakang
        SizedBox(
          width: (realWidth * 2) + gapPt,
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => controller.switchSide(0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
                    decoration: BoxDecoration(
                      color: isFrontActive ? theme.primaryColor.withOpacity(0.14) : Colors.black.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: isFrontActive ? theme.primaryColor : Colors.transparent,
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.credit_card,
                          size: 8.5,
                          color: isFrontActive ? theme.primaryColor : theme.colorScheme.onSurface.withOpacity(0.55),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          _tr("front_side_header", "SISI DEPAN"),
                          style: TextStyle(
                            fontSize: 5.5,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.4,
                            color: isFrontActive ? theme.primaryColor : theme.colorScheme.onSurface.withOpacity(0.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              SizedBox(width: math.max(4.0, gapPt)),
              Expanded(
                child: GestureDetector(
                  onTap: () => controller.switchSide(1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 6),
                    decoration: BoxDecoration(
                      color: isBackActive ? theme.primaryColor.withOpacity(0.14) : Colors.black.withOpacity(0.04),
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: isBackActive ? theme.primaryColor : Colors.transparent,
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          EvaIcons.flip2Outline,
                          size: 8.5,
                          color: isBackActive ? theme.primaryColor : theme.colorScheme.onSurface.withOpacity(0.55),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          _tr("back_side_header", "SISI BELAKANG (SEBELAHAN)"),
                          style: TextStyle(
                            fontSize: 5.5,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.4,
                            color: isBackActive ? theme.primaryColor : theme.colorScheme.onSurface.withOpacity(0.55),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        // Pasangan Kartu Depan & Belakang Berdampingan dengan Garis Lipat Tengah PVC
        Container(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.09),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              _buildInteractiveSingleCardCanvas(
                context,
                controller: controller,
                cardKey: controller.cardFrontCanvasGlobalKey,
                cardSide: 'front',
                layout: frontLayout,
                instName: instName,
                instLogo: instLogo,
                realWidth: realWidth,
                realHeight: realHeight,
                withOuterShadow: false,
                isActiveSideInPair: isFrontActive,
              ),
              // Spasi & Garis bantu lipat tengah PVC (sesuai foldGap default 5.0 pt)
              Container(
                width: gapPt,
                height: realHeight,
                color: theme.scaffoldBackgroundColor.withOpacity(0.85),
                child: CustomPaint(
                  size: Size(gapPt, realHeight),
                  painter: _DashedFoldLinePainter(
                    color: theme.primaryColor.withOpacity(0.65),
                  ),
                ),
              ),
              _buildInteractiveSingleCardCanvas(
                context,
                controller: controller,
                cardKey: controller.cardBackCanvasGlobalKey,
                cardSide: 'back',
                layout: backLayout,
                instName: instName,
                instLogo: instLogo,
                realWidth: realWidth,
                realHeight: realHeight,
                withOuterShadow: false,
                isActiveSideInPair: isBackActive,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInteractiveSingleCardCanvas(
    BuildContext context, {
    required StudentIdCardPrintController controller,
    required GlobalKey cardKey,
    required String cardSide,
    required IdCardLayoutModel layout,
    required String instName,
    required String? instLogo,
    required double realWidth,
    required double realHeight,
    bool withOuterShadow = true,
    bool isActiveSideInPair = false,
  }) {
    final theme = Theme.of(context);
    return DragTarget<String>(
      onAcceptWithDetails: (details) {
        final renderBox = cardKey.currentContext?.findRenderObject() as RenderBox?;
        if (renderBox != null) {
          final localOffset = renderBox.globalToLocal(details.offset);
          controller.dropToolboxElementOntoCanvas(
            elementType: details.data,
            localPositionOnCard: localOffset,
            cardW: realWidth,
            cardH: realHeight,
            targetSide: cardSide,
          );
        }
      },
      builder: (context, candidateData, rejectedData) {
        final bool isHoveringDrop = candidateData.isNotEmpty;
        return GestureDetector(
          onTap: () {
            controller.selectElementOnCanvasSide(
              cardSide,
              'select_element_placeholder',
            );
          },
          child: RepaintBoundary(
            child: Container(
              key: cardKey,
              width: realWidth,
              height: realHeight,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: _parseColor(
                  layout.cardBgColorHex.isNotEmpty ? layout.cardBgColorHex : '#FFFFFF',
                ),
                border: isHoveringDrop
                    ? Border.all(
                        color: _canvaAccentColor,
                        width: 1.2,
                      )
                    : (isActiveSideInPair
                          ? Border.all(
                              color: theme.primaryColor.withOpacity(0.45),
                              width: 0.7,
                            )
                          : Border.all(
                              color: Colors.black.withOpacity(0.08),
                              width: 0.4,
                            )),
                boxShadow: withOuterShadow
                    ? [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.08),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ]
                    : null,
              ),
              child: _buildCardPreview(
                context,
                controller,
                layout,
                instName,
                instLogo,
                realWidth,
                realHeight,
                cardSide: cardSide,
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _previewTogglePill(
    BuildContext context, {
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
        decoration: BoxDecoration(
          color: isActive ? theme.primaryColor : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : theme.disabledColor,
            fontWeight: FontWeight.w600,
            fontSize: 10.5,
          ),
        ),
      ),
    );
  }

  Widget _buildCodeBoxWidget({
    required IdCardElement codeEl,
    required IdCardPrintItem previewItem,
    required String instName,
    required String runningYear,
  }) {
    final bool isBarcode = codeEl.codeType == 'barcode' || codeEl.shapeType == 'barcode';
    final String payload = StudentIdCardPrintController.resolveDynamicCodePayload(
      codeEl,
      item: previewItem,
      schoolName: instName,
      runningYear: runningYear,
    );

    return Container(
      padding: codeEl.bgColorHex.isNotEmpty ? const EdgeInsets.all(2) : EdgeInsets.zero,
      decoration: BoxDecoration(
        color: codeEl.bgColorHex.isNotEmpty ? _parseColor(codeEl.bgColorHex) : Colors.transparent,
        borderRadius: BorderRadius.circular(
          codeEl.borderRadius > 0 ? codeEl.borderRadius : 3,
        ),
      ),
      child: CustomPaint(
        painter: _VectorQrCodePainter(
          data: payload,
          color: _parseColor(codeEl.colorHex),
          isBarcode: isBarcode,
        ),
      ),
    );
  }

  /// Mini static preview renderer untuk Galeri Template
  Widget _buildStaticCardPreview({
    required StudentIdCardPrintController controller,
    required IdCardLayoutModel layout,
    required String instName,
    required String? instLogo,
    required double realWidth,
    required double realHeight,
  }) {
    final previewItem = controller.currentPreviewItem;
    final String runningYear = controller.activeRunningYear;
    final List<Map<String, dynamic>> renderLayers = [];

    for (int i = 0; i < layout.customShapes.length; i++) {
      final IdCardElement shapeEl = layout.customShapes[i];
      if (!shapeEl.isVisible) continue;

      if (shapeEl.shapeType == 'qr' || shapeEl.shapeType == 'barcode') {
        renderLayers.add({
          'z': shapeEl.zIndex,
          'w': Positioned(
            left: shapeEl.x,
            top: shapeEl.y,
            child: SizedBox(
              width: shapeEl.w,
              height: shapeEl.h,
              child: _buildCodeBoxWidget(
                codeEl: shapeEl,
                previewItem: previewItem,
                instName: instName,
                runningYear: runningYear,
              ),
            ),
          ),
        });
        continue;
      }

      final bool isCircle = shapeEl.shapeType == 'circle';
      final bool isPill = shapeEl.shapeType == 'pill' || shapeEl.shapeType == 'line';
      final BorderRadius shapeRadius = isCircle
          ? BorderRadius.all(
              Radius.elliptical(
                math.max(1.0, shapeEl.w / 2.0),
                math.max(1.0, shapeEl.h / 2.0),
              ),
            )
          : BorderRadius.circular(
              isPill ? math.min(shapeEl.w, shapeEl.h) / 2.0 : shapeEl.borderRadius,
            );

      renderLayers.add({
        'z': shapeEl.zIndex,
        'w': Positioned(
          left: shapeEl.x,
          top: shapeEl.y,
          child: Transform.rotate(
            angle: shapeEl.rotation * math.pi / 180,
            child: Container(
              width: math.max(0.0, shapeEl.w),
              height: math.max(0.0, shapeEl.h),
              decoration: BoxDecoration(
                color: shapeEl.colorHex.trim().isNotEmpty ? _parseColor(shapeEl.colorHex) : Colors.transparent,
                borderRadius: shapeRadius,
                border: (shapeEl.borderWidth > 0 && shapeEl.borderColorHex.trim().isNotEmpty)
                    ? Border.all(
                        color: _parseColor(shapeEl.borderColorHex),
                        width: shapeEl.borderWidth,
                      )
                    : null,
              ),
            ),
          ),
        ),
      });
    }

    if (layout.photo.isVisible) {
      renderLayers.add({
        'z': layout.photo.zIndex,
        'w': Positioned(
          left: layout.photo.x,
          top: layout.photo.y,
          child: Container(
            width: layout.photo.w,
            height: layout.photo.h,
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(layout.photo.borderRadius),
              border: layout.photo.borderWidth > 0
                  ? Border.all(
                      color: _parseColor(layout.photo.borderColorHex),
                      width: layout.photo.borderWidth,
                    )
                  : null,
            ),
            child: const Center(
              child: Icon(EvaIcons.person, color: Colors.white, size: 22),
            ),
          ),
        ),
      });
    }

    if (layout.schoolLogo.isVisible) {
      renderLayers.add({
        'z': layout.schoolLogo.zIndex,
        'w': Positioned(
          left: layout.schoolLogo.x,
          top: layout.schoolLogo.y,
          child: SizedBox(
            width: layout.schoolLogo.w,
            height: layout.schoolLogo.h,
            child: instLogo != null
                ? Image.network(
                    instLogo,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, __, ___) => const Icon(
                      EvaIcons.shield,
                      color: Colors.blueGrey,
                      size: 16,
                    ),
                  )
                : const Icon(
                    EvaIcons.shield,
                    color: Colors.blueGrey,
                    size: 16,
                  ),
          ),
        ),
      });
    }

    if (layout.qrCode.isVisible) {
      renderLayers.add({
        'z': layout.qrCode.zIndex,
        'w': Positioned(
          left: layout.qrCode.x,
          top: layout.qrCode.y,
          child: SizedBox(
            width: layout.qrCode.w,
            height: layout.qrCode.h,
            child: _buildCodeBoxWidget(
              codeEl: layout.qrCode,
              previewItem: previewItem,
              instName: instName,
              runningYear: runningYear,
            ),
          ),
        ),
      });
    }

    final textItems = [
      {'el': layout.schoolName, 'text': instName.toUpperCase()},
      {'el': layout.name, 'text': previewItem.name.toUpperCase()},
      {'el': layout.nisn, 'text': previewItem.idNumber},
      {'el': layout.className, 'text': previewItem.subLabel},
      for (final lbl in layout.customLabels)
        {
          'el': lbl,
          'text': StudentIdCardPrintController.resolveDynamicCardText(
            lbl.label,
            item: previewItem,
            schoolName: instName,
            runningYear: runningYear,
          ),
        },
    ];

    for (final item in textItems) {
      final IdCardElement el = item['el'] as IdCardElement;
      if (!el.isVisible) continue;
      renderLayers.add({
        'z': el.zIndex,
        'w': Positioned(
          left: el.x,
          top: el.y,
          child: Container(
            width: math.max(0.0, el.w),
            padding: el.bgColorHex.isNotEmpty ? const EdgeInsets.symmetric(horizontal: 4, vertical: 2) : null,
            decoration: el.bgColorHex.isNotEmpty
                ? BoxDecoration(
                    color: _parseColor(el.bgColorHex),
                    borderRadius: BorderRadius.circular(
                      el.borderRadius > 0 ? el.borderRadius : 2.0,
                    ),
                  )
                : null,
            child: Text(
              item['text'].toString(),
              textAlign: el.textAlign == 'center' ? TextAlign.center : (el.textAlign == 'right' ? TextAlign.right : TextAlign.left),
              style: TextStyle(
                fontFamily: 'Helvetica',
                fontFamilyFallback: const ['Arial', 'sans-serif'],
                height: 1.2,
                fontWeight: el.isBold ? FontWeight.w700 : FontWeight.w400,
                fontStyle: el.isItalic ? FontStyle.italic : FontStyle.normal,
                fontSize: el.fontSize,
                color: _parseColor(el.colorHex),
              ),
            ),
          ),
        ),
      });
    }

    renderLayers.sort((a, b) => (a['z'] as int).compareTo(b['z'] as int));

    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (layout.headerBannerColorHex.isNotEmpty && layout.headerBannerHeight > 0)
          Positioned(
            left: 0,
            top: 0,
            right: 0,
            height: layout.headerBannerHeight.clamp(0.0, realHeight),
            child: Container(color: _parseColor(layout.headerBannerColorHex)),
          ),
        if (layout.accentBarColorHex.isNotEmpty)
          Positioned(
            left: 0,
            bottom: 0,
            right: 0,
            height: 5.0,
            child: Container(color: _parseColor(layout.accentBarColorHex)),
          ),
        ...renderLayers.map((e) => e['w'] as Widget),
      ],
    );
  }

  Widget _buildCardPreview(
    BuildContext context,
    StudentIdCardPrintController controller,
    IdCardLayoutModel layout,
    String instName,
    String? instLogo,
    double realWidth,
    double realHeight, {
    String cardSide = 'front',
  }) {
    final previewItem = controller.currentPreviewItem;
    final String runningYear = controller.activeRunningYear;
    final List<Map<String, dynamic>> renderLayers = [];

    // 0. Vector Shapes & Custom QR/Barcode Elements
    for (int i = 0; i < layout.customShapes.length; i++) {
      final IdCardElement shapeEl = layout.customShapes[i];
      if (shapeEl.shapeType == 'qr' || shapeEl.shapeType == 'barcode') {
        renderLayers.add({
          'z': shapeEl.zIndex,
          'w': _wrapSelectable(
            context,
            controller,
            shapeEl,
            'custom_shape_${i + 1}',
            _buildCodeBoxWidget(
              codeEl: shapeEl,
              previewItem: previewItem,
              instName: instName,
              runningYear: runningYear,
            ),
            realWidth: realWidth,
            realHeight: realHeight,
            cardSide: cardSide,
          ),
        });
        continue;
      }

      final bool isCircle = shapeEl.shapeType == 'circle';
      final bool isPill = shapeEl.shapeType == 'pill' || shapeEl.shapeType == 'line';
      final BorderRadius shapeRadius = isCircle
          ? BorderRadius.all(
              Radius.elliptical(
                math.max(1.0, shapeEl.w / 2.0),
                math.max(1.0, shapeEl.h / 2.0),
              ),
            )
          : BorderRadius.circular(
              isPill ? math.min(shapeEl.w, shapeEl.h) / 2.0 : shapeEl.borderRadius,
            );

      renderLayers.add({
        'z': shapeEl.zIndex,
        'w': _wrapSelectable(
          context,
          controller,
          shapeEl,
          'custom_shape_${i + 1}',
          Container(
            decoration: BoxDecoration(
              color: shapeEl.colorHex.trim().isNotEmpty ? _parseColor(shapeEl.colorHex) : Colors.transparent,
              borderRadius: shapeRadius,
              border: (shapeEl.borderWidth > 0 && shapeEl.borderColorHex.trim().isNotEmpty)
                  ? Border.all(
                      color: _parseColor(shapeEl.borderColorHex),
                      width: shapeEl.borderWidth,
                    )
                  : null,
            ),
          ),
          realWidth: realWidth,
          realHeight: realHeight,
          cardSide: cardSide,
          isShape: true,
        ),
      });
    }

    // 1. Photo Element
    final String? validPhotoUrl = StudentIdCardPrintController.normalizeValidImageUrl(previewItem.imageUrl);
    renderLayers.add({
      'z': layout.photo.zIndex,
      'w': _wrapSelectable(
        context,
        controller,
        layout.photo,
        'photo_element',
        Container(
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(layout.photo.borderRadius),
            border: layout.photo.borderWidth > 0
                ? Border.all(
                    color: _parseColor(layout.photo.borderColorHex),
                    width: layout.photo.borderWidth,
                  )
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: validPhotoUrl != null
              ? Image.network(
                  validPhotoUrl,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, __, ___) => const Center(
                    child: Icon(EvaIcons.person, color: Colors.white, size: 24),
                  ),
                )
              : const Center(
                  child: Icon(EvaIcons.person, color: Colors.white, size: 24),
                ),
        ),
        realWidth: realWidth,
        realHeight: realHeight,
        cardSide: cardSide,
      ),
    });

    // 2. School Logo
    renderLayers.add({
      'z': layout.schoolLogo.zIndex,
      'w': _wrapSelectable(
        context,
        controller,
        layout.schoolLogo,
        'school_logo_element',
        Container(
          decoration: BoxDecoration(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(layout.schoolLogo.borderRadius),
            border: layout.schoolLogo.borderWidth > 0
                ? Border.all(
                    color: _parseColor(layout.schoolLogo.borderColorHex),
                    width: layout.schoolLogo.borderWidth,
                  )
                : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: instLogo != null
              ? Image.network(
                  instLogo,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, __, ___) => const Center(
                    child: Icon(
                      EvaIcons.shield,
                      color: Colors.blueGrey,
                      size: 16,
                    ),
                  ),
                )
              : const Center(
                  child: Icon(
                    EvaIcons.shield,
                    color: Colors.blueGrey,
                    size: 16,
                  ),
                ),
        ),
        realWidth: realWidth,
        realHeight: realHeight,
        cardSide: cardSide,
      ),
    });

    // 3. Primary User QR Code / Barcode
    renderLayers.add({
      'z': layout.qrCode.zIndex,
      'w': _wrapSelectable(
        context,
        controller,
        layout.qrCode,
        'qr_code_element',
        _buildCodeBoxWidget(
          codeEl: layout.qrCode,
          previewItem: previewItem,
          instName: instName,
          runningYear: runningYear,
        ),
        realWidth: realWidth,
        realHeight: realHeight,
        cardSide: cardSide,
      ),
    });

    // 4. Text Elements
    final textItems = [
      {
        'el': layout.schoolName,
        'name': 'school_name_element',
        'text': instName.toUpperCase(),
      },
      {
        'el': layout.name,
        'name': 'name_element',
        'text': previewItem.name.toUpperCase(),
      },
      {
        'el': layout.nisn,
        'name': 'nisn_nip_element',
        'text': previewItem.idNumber,
      },
      {
        'el': layout.className,
        'name': 'class_position_element',
        'text': previewItem.subLabel,
      },
    ];

    for (final item in textItems) {
      final IdCardElement el = item['el'] as IdCardElement;
      renderLayers.add({
        'z': el.zIndex,
        'w': _wrapSelectable(
          context,
          controller,
          el,
          item['name'].toString(),
          Text(
            item['text'].toString(),
            textAlign: el.textAlign == 'center' ? TextAlign.center : (el.textAlign == 'right' ? TextAlign.right : TextAlign.left),
            style: TextStyle(
              fontFamily: 'Helvetica',
              fontFamilyFallback: const ['Arial', 'sans-serif'],
              height: 1.2,
              fontWeight: el.isBold ? FontWeight.w700 : FontWeight.w400,
              fontStyle: el.isItalic ? FontStyle.italic : FontStyle.normal,
              fontSize: el.fontSize,
              color: _parseColor(el.colorHex),
            ),
          ),
          realWidth: realWidth,
          realHeight: realHeight,
          cardSide: cardSide,
          isText: true,
        ),
      });
    }

    for (int i = 0; i < layout.customLabels.length; i++) {
      final IdCardElement el = layout.customLabels[i];
      final String resolvedLabel = StudentIdCardPrintController.resolveDynamicCardText(
        el.label,
        item: previewItem,
        schoolName: instName,
        runningYear: runningYear,
      );
      renderLayers.add({
        'z': el.zIndex,
        'w': _wrapSelectable(
          context,
          controller,
          el,
          'custom_label_${i + 1}',
          Text(
            resolvedLabel,
            textAlign: el.textAlign == 'center' ? TextAlign.center : (el.textAlign == 'right' ? TextAlign.right : TextAlign.left),
            style: TextStyle(
              fontFamily: 'Helvetica',
              fontFamilyFallback: const ['Arial', 'sans-serif'],
              height: 1.2,
              fontWeight: el.isBold ? FontWeight.w700 : FontWeight.w400,
              fontStyle: el.isItalic ? FontStyle.italic : FontStyle.normal,
              fontSize: el.fontSize,
              color: _parseColor(el.colorHex),
            ),
          ),
          realWidth: realWidth,
          realHeight: realHeight,
          cardSide: cardSide,
          isText: true,
        ),
      });
    }

    // 5. Custom Images
    for (int i = 0; i < layout.customImages.length; i++) {
      final IdCardElement el = layout.customImages[i];
      final String? validCustomUrl = StudentIdCardPrintController.normalizeValidImageUrl(el.imageUrl);
      renderLayers.add({
        'z': el.zIndex,
        'w': _wrapSelectable(
          context,
          controller,
          el,
          'custom_image_${i + 1}',
          Container(
            decoration: BoxDecoration(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(el.borderRadius),
              border: el.borderWidth > 0
                  ? Border.all(
                      color: _parseColor(el.borderColorHex),
                      width: el.borderWidth,
                    )
                  : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: validCustomUrl != null
                ? Image.network(
                    validCustomUrl,
                    fit: BoxFit.fill,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, __, ___) => Center(
                      child: Text(
                        _tr("err", "Err"),
                        style: const TextStyle(fontSize: 8),
                      ),
                    ),
                  )
                : Center(
                    child: Text(
                      _tr("err", "Err"),
                      style: const TextStyle(fontSize: 8),
                    ),
                  ),
          ),
          realWidth: realWidth,
          realHeight: realHeight,
        ),
      });
    }

    renderLayers.sort((a, b) => (a['z'] as int).compareTo(b['z'] as int));

    final List<Widget> stackChildren = [];
    final String? validBgUrl = StudentIdCardPrintController.normalizeValidImageUrl(layout.backgroundUrl);
    if (validBgUrl != null) {
      stackChildren.add(
        Positioned.fill(
          child: Image.network(
            validBgUrl,
            fit: BoxFit.fill,
            gaplessPlayback: true,
            filterQuality: FilterQuality.medium,
            errorBuilder: (_, __, ___) => Center(
              child: Text(
                _tr("bg_err", "Bg Err"),
                style: const TextStyle(fontSize: 8),
              ),
            ),
          ),
        ),
      );
    } else {
      if (layout.headerBannerColorHex.isNotEmpty && layout.headerBannerHeight > 0) {
        stackChildren.add(
          Positioned(
            left: 0,
            top: 0,
            right: 0,
            height: layout.headerBannerHeight.clamp(0.0, realHeight),
            child: Container(color: _parseColor(layout.headerBannerColorHex)),
          ),
        );
      }
      if (layout.accentBarColorHex.isNotEmpty) {
        stackChildren.add(
          Positioned(
            left: 0,
            bottom: 0,
            right: 0,
            height: 5.0,
            child: Container(color: _parseColor(layout.accentBarColorHex)),
          ),
        );
      }
    }

    stackChildren.addAll(renderLayers.map((e) => e['w'] as Widget));

    if (controller.activeSide.value == cardSide && controller.isSnappedVerticalCenter.value) {
      stackChildren.add(
        Positioned(
          left: realWidth / 2,
          top: 0,
          bottom: 0,
          child: IgnorePointer(
            child: Container(width: 0.4, color: _canvaAccentColor),
          ),
        ),
      );
    }
    if (controller.activeSide.value == cardSide && controller.isSnappedHorizontalCenter.value) {
      stackChildren.add(
        Positioned(
          top: realHeight / 2,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: Container(height: 0.4, color: _canvaAccentColor),
          ),
        ),
      );
    }

    return Stack(clipBehavior: Clip.none, children: stackChildren);
  }
}
