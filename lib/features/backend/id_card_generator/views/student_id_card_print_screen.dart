import 'dart:math' as math;

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/setting/id_card_template_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../utils/services/storage_service.dart';
import '../controllers/student_id_card_print_controller.dart';

String _tr(String key, String fallback) {
  final res = AppHelper.translate(key);
  return (res.isEmpty || res == key) ? fallback : res;
}

class ValueInputSlider extends StatefulWidget {
  final String label;
  final double value;
  final double max;
  final Function(double) onChanged;

  const ValueInputSlider({
    super.key,
    required this.label,
    required this.value,
    required this.max,
    required this.onChanged,
  });

  @override
  State<ValueInputSlider> createState() => _ValueInputSliderState();
}

class _ValueInputSliderState extends State<ValueInputSlider> {
  late TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value.toStringAsFixed(1));
  }

  @override
  void didUpdateWidget(covariant ValueInputSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      final currentInput = double.tryParse(_ctrl.text) ?? -1;
      if ((currentInput - widget.value).abs() > 0.1) {
        _ctrl.text = widget.value.toStringAsFixed(1);
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: SizedBox(
        height: 28,
        child: Row(
          children: [
            SizedBox(
              width: 68,
              child: Text(
                widget.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.onSurface.withOpacity(0.75),
                ),
              ),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 2,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 9),
                ),
                child: Slider(
                  value: widget.value.clamp(0.0, widget.max),
                  max: widget.max,
                  min: 0,
                  activeColor: theme.primaryColor,
                  inactiveColor: theme.dividerColor.withOpacity(0.12),
                  onChanged: widget.onChanged,
                ),
              ),
            ),
            const SizedBox(width: 6),
            SizedBox(
              width: 44,
              height: 24,
              child: TextField(
                controller: _ctrl,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                style: AppDecoration.inputTextStyle(context)?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: theme.primaryColor,
                  fontSize: 10.5,
                ),
                textAlign: TextAlign.center,
                decoration:
                    AppDecoration.customInputDecoration(
                      context,
                      bgColor: theme.scaffoldBackgroundColor,
                      borderRadius: 6,
                    ).copyWith(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                    ),
                onSubmitted: (val) {
                  double? parsed = double.tryParse(val);
                  if (parsed != null) widget.onChanged(parsed.clamp(0.0, widget.max));
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StudentIdCardPrintScreen extends StatefulWidget {
  const StudentIdCardPrintScreen({super.key});
  @override
  State<StudentIdCardPrintScreen> createState() => _StudentIdCardPrintScreenState();
}

class _StudentIdCardPrintScreenState extends State<StudentIdCardPrintScreen> {
  late StudentIdCardPrintController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentIdCardPrintController());
  }

  @override
  void dispose() {
    Get.delete<StudentIdCardPrintController>();
    super.dispose();
  }

  Color _parseColor(String hexStr) {
    try {
      String hex = hexStr.replaceAll('#', '');
      if (hex.length == 6) hex = 'FF$hex';
      if (hex.length == 8) return Color(int.parse(hex, radix: 16));
    } catch (_) {}
    return Colors.black;
  }

  Alignment _getAlignment(String textAlign) {
    if (textAlign == 'center') return Alignment.center;
    if (textAlign == 'right') return Alignment.centerRight;
    return Alignment.centerLeft;
  }

  String _alignLabel(String align) {
    if (align == 'center') return _tr("center", "Tengah");
    if (align == 'right') return _tr("right", "Kanan");
    return _tr("left", "Kiri");
  }

  Future<void> _uploadBackground() async {
    if (controller.isUploadingBg.value) return;
    final image = await StorageService.getImage(source: ImageSource.gallery, context: context, disableCrop: true);
    if (image != null) {
      controller.isUploadingBg.value = true;
      try {
        final path = 'settings/id_card/bg_${DateTime.now().millisecondsSinceEpoch}.png';
        final snapshot = await StorageService.uploadFile(path: path, file: image);
        if (snapshot != null) {
          final url = await snapshot.ref.getDownloadURL();
          controller.activeLayout.backgroundUrl = url;
          controller.refreshTemplate();
          if (mounted) AppSnackbar.success(context, AppHelper.translate("background_uploaded_successfully"));
        }
      } catch (e) {
        if (mounted) AppSnackbar.error(context, '${AppHelper.translate("failed_to_upload_image")}: $e');
      } finally {
        controller.isUploadingBg.value = false;
      }
    }
  }

  Future<void> _addCustomImage() async {
    if (controller.isUploadingBg.value) return;
    final image = await StorageService.getImage(source: ImageSource.gallery, context: context, disableCrop: true);
    if (image != null) {
      controller.isUploadingBg.value = true;
      try {
        final path = 'settings/id_card/custom_${DateTime.now().millisecondsSinceEpoch}.png';
        final snapshot = await StorageService.uploadFile(path: path, file: image);
        if (snapshot != null) {
          final url = await snapshot.ref.getDownloadURL();
          controller.activeLayout.customImages.add(IdCardElement(imageUrl: url, x: 10, y: 10, w: 50, h: 50, zIndex: 5));
          controller.selectedElement.value = 'custom_image_${controller.activeLayout.customImages.length}';
          controller.activeEditorTab.value = 1;
          controller.refreshTemplate();
        }
      } catch (e) {
        if (mounted) AppSnackbar.error(context, '${AppHelper.translate("failed_to_upload_image")}: $e');
      } finally {
        controller.isUploadingBg.value = false;
      }
    }
  }

  void _showStudentSelectionDialog() {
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
              Text(AppHelper.translate("choose_specific_student"), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              Obx(
                () => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: theme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    "${controller.selectedStudentIdsToPrint.length} / ${controller.availableStudentsForPrint.length}",
                    style: TextStyle(fontSize: 11, color: theme.primaryColor, fontWeight: FontWeight.w600),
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
                    AppHelper.translate("no_students_found_in_class"),
                    style: TextStyle(color: theme.disabledColor, fontSize: 12),
                  ),
                );
              }

              final filteredStudents = controller.filteredStudentsForPrint;
              bool isAllFilteredSelected = filteredStudents.isNotEmpty && filteredStudents.every((s) => controller.selectedStudentIdsToPrint.contains(s.id));

              return Column(
                children: [
                  TextField(
                    onChanged: (val) => controller.searchStudentQuery.value = val,
                    style: AppDecoration.inputTextStyle(context)?.copyWith(fontSize: 12),
                    decoration:
                        AppDecoration.customInputDecoration(
                          context,
                          hintText: AppHelper.translate("search_student_name"),
                          prefixIcon: Icon(EvaIcons.searchOutline, color: theme.disabledColor, size: 16),
                          bgColor: theme.scaffoldBackgroundColor,
                          borderRadius: 10,
                        ).copyWith(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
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
                      title: Text(AppHelper.translate("select_all_search_results"), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12)),
                      value: isAllFilteredSelected,
                      activeColor: theme.primaryColor,
                      side: BorderSide(color: theme.primaryColor.withOpacity(0.3)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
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
                              AppHelper.translate("no_matching_students"),
                              style: TextStyle(color: theme.disabledColor, fontSize: 12),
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
                                  title: Text(student.name ?? AppHelper.translate("unknown"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                                  subtitle: Text(
                                    "${AppHelper.translate("class_label")}: ${student.className ?? '-'}",
                                    style: TextStyle(fontSize: 10.5, color: theme.colorScheme.onSurface.withOpacity(0.45)),
                                  ),
                                  value: isSelected,
                                  activeColor: theme.primaryColor,
                                  side: BorderSide(color: theme.primaryColor.withOpacity(0.2)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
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
                  AppHelper.translate("done"),
                  style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showStaffSelectionDialog(String roleLabel) {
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
              Text('${AppHelper.translate("choose_specific")} $roleLabel', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              Obx(
                () => Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: theme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    "${controller.selectedStaffIdsToPrint.length} / ${controller.availableStaffForPrint.length}",
                    style: TextStyle(fontSize: 11, color: theme.primaryColor, fontWeight: FontWeight.w600),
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
                    '${AppHelper.translate("no_data_found")} $roleLabel.',
                    style: TextStyle(color: theme.disabledColor, fontSize: 12),
                  ),
                );
              }

              final filteredStaff = controller.filteredStaffForPrint;
              bool isAllFilteredSelected = filteredStaff.isNotEmpty && filteredStaff.every((u) => controller.selectedStaffIdsToPrint.contains(u.id));

              return Column(
                children: [
                  TextField(
                    onChanged: (val) => controller.searchStaffQuery.value = val,
                    style: AppDecoration.inputTextStyle(context)?.copyWith(fontSize: 12),
                    decoration:
                        AppDecoration.customInputDecoration(
                          context,
                          hintText: AppHelper.translate("search_name_or_id"),
                          prefixIcon: Icon(EvaIcons.searchOutline, color: theme.disabledColor, size: 16),
                          bgColor: theme.scaffoldBackgroundColor,
                          borderRadius: 10,
                        ).copyWith(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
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
                      title: Text(AppHelper.translate("select_all_search_results"), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12)),
                      value: isAllFilteredSelected,
                      activeColor: theme.primaryColor,
                      side: BorderSide(color: theme.primaryColor.withOpacity(0.3)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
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
                              '${AppHelper.translate("no_matching")} $roleLabel.',
                              style: TextStyle(color: theme.disabledColor, fontSize: 12),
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
                                  title: Text(user.name ?? AppHelper.translate("unknown"), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                                  subtitle: Text(
                                    "${AppHelper.translate("nip_id")}: $idCode • ${user.occupation ?? (user.role?.toUpperCase() ?? '-')}",
                                    style: TextStyle(fontSize: 10.5, color: theme.colorScheme.onSurface.withOpacity(0.45)),
                                  ),
                                  value: isSelected,
                                  activeColor: theme.primaryColor,
                                  side: BorderSide(color: theme.primaryColor.withOpacity(0.2)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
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
                  AppHelper.translate("done"),
                  style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 12),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showTemplateGallery() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        height: MediaQuery.of(context).size.height * 0.78,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).dividerColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Text(AppHelper.translate("choose_from_template_gallery"), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            Expanded(
              child: Obx(() {
                if (controller.globalTemplates.isEmpty) {
                  return Center(
                    child: Text(AppHelper.translate("no_templates_available"), style: const TextStyle(color: Colors.grey, fontSize: 12)),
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
                    return InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        controller.activeLayout.backgroundUrl = t.frontEmptyImage;
                        if (controller.template.value != null) {
                          if (t.orientation == 'vertical') {
                            controller.template.value!.verticalBack.backgroundUrl = t.backEmptyImage;
                          } else {
                            controller.template.value!.horizontalBack.backgroundUrl = t.backEmptyImage;
                          }
                        }
                        controller.switchOrientation(t.orientation);
                        controller.refreshTemplate();
                        Navigator.pop(ctx);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                                child: Image.network(t.frontExampleImage, fit: BoxFit.cover),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.all(6),
                              child: Text(
                                t.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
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
      ),
    );
  }

  void _showColorPicker(String title, String currentColor, Function(String) onColorSelected) {
    TextEditingController hexCtrl = TextEditingController(text: currentColor.replaceAll('#', ''));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
                          Colors.red,
                          Colors.pink,
                          Colors.purple,
                          Colors.deepPurple,
                          Colors.indigo,
                          Colors.blue,
                          Colors.lightBlue,
                          Colors.cyan,
                          Colors.teal,
                          Colors.green,
                          Colors.lightGreen,
                          Colors.lime,
                          Colors.yellow,
                          Colors.amber,
                          Colors.orange,
                          Colors.deepOrange,
                          Colors.brown,
                          Colors.grey,
                          Colors.blueGrey,
                        ]
                        .map(
                          (c) => InkWell(
                            onTap: () {
                              String hex = '#${c.value.toRadixString(16).substring(2).toUpperCase()}';
                              onColorSelected(hex);
                              Navigator.pop(ctx);
                            },
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.grey.withOpacity(0.25)),
                              ),
                            ),
                          ),
                        )
                        .toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: hexCtrl,
                style: AppDecoration.inputTextStyle(context)?.copyWith(fontSize: 12),
                decoration: AppDecoration.customInputDecoration(
                  context,
                  labelText: AppHelper.translate("enter_custom_hex"),
                  bgColor: Theme.of(context).scaffoldBackgroundColor,
                ).copyWith(isDense: true),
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
            child: Text(AppHelper.translate("close"), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final instName = controller.setting.schoolSetting.value?.name ?? AppHelper.translate("school_name_placeholder");
    final instLogo = controller.setting.schoolSetting.value?.logo;
    final bool isDesktop = MediaQuery.of(context).size.width > 860;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: AppBar(
        toolbarHeight: 46,
        title: Text(
          AppHelper.translate("id_card_print_editor"),
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
        elevation: 0,
        centerTitle: false,
        backgroundColor: theme.scaffoldBackgroundColor,
        foregroundColor: theme.colorScheme.onSurface,
        actions: [
          TextButton.icon(
            onPressed: _showTemplateGallery,
            icon: Icon(Remix.gallery_line, size: 15, color: theme.primaryColor),
            label: Text(
              _tr("global_template_gallery", "Galeri Template"),
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: theme.primaryColor),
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
              constraints: BoxConstraints(maxWidth: 1260, minHeight: constraints.maxHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 12),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 16, offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Obx(() {
                    if (controller.template.value == null) {
                      return const Center(child: LoadingAnimationWidget());
                    }

                    final bool isVert = controller.template.value!.activeOrientation == 'vertical';
                    final double realWidth = isVert ? 153 : 244;
                    final double realHeight = isVert ? 244 : 153;

                    IdCardElement? currentElement;
                    final String sel = controller.selectedElement.value;
                    final IdCardLayoutModel layout = controller.activeLayout;

                    if (sel.startsWith('custom_label_')) {
                      int idx = int.tryParse(sel.replaceAll('custom_label_', '')) ?? 1;
                      if (idx - 1 >= 0 && idx - 1 < layout.customLabels.length) {
                        currentElement = layout.customLabels[idx - 1];
                      }
                    } else if (sel.startsWith('custom_image_')) {
                      int idx = int.tryParse(sel.replaceAll('custom_image_', '')) ?? 1;
                      if (idx - 1 >= 0 && idx - 1 < layout.customImages.length) {
                        currentElement = layout.customImages[idx - 1];
                      }
                    } else {
                      switch (sel) {
                        case 'photo_element':
                          currentElement = layout.photo;
                          break;
                        case 'qr_code_element':
                          currentElement = layout.qrCode;
                          break;
                        case 'name_element':
                          currentElement = layout.name;
                          break;
                        case 'nisn_nip_element':
                          currentElement = layout.nisn;
                          break;
                        case 'class_position_element':
                          currentElement = layout.className;
                          break;
                        case 'school_logo_element':
                          currentElement = layout.schoolLogo;
                          break;
                        case 'school_name_element':
                          currentElement = layout.schoolName;
                          break;
                      }
                    }

                    final List<String> elementOptions = [
                      'select_element_placeholder',
                      'photo_element',
                      'qr_code_element',
                      'name_element',
                      'nisn_nip_element',
                      'class_position_element',
                      'school_logo_element',
                      'school_name_element',
                    ];
                    for (int i = 0; i < layout.customLabels.length; i++) {
                      elementOptions.add('custom_label_${i + 1}');
                    }
                    for (int i = 0; i < layout.customImages.length; i++) {
                      elementOptions.add('custom_image_${i + 1}');
                    }

                    return isDesktop
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(
                                width: 370,
                                child: _editorSidebar(currentElement, elementOptions, realWidth, realHeight),
                              ),
                              Container(width: 1, color: theme.dividerColor.withOpacity(0.06)),
                              Expanded(
                                child: _previewPanel(instName, instLogo, realWidth, realHeight, isVert),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                flex: 4,
                                child: _previewPanel(instName, instLogo, realWidth, realHeight, isVert),
                              ),
                              Container(height: 1, color: theme.dividerColor.withOpacity(0.06)),
                              Expanded(
                                flex: 6,
                                child: _editorSidebar(currentElement, elementOptions, realWidth, realHeight),
                              ),
                            ],
                          );
                  }),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _editorSidebar(
    IdCardElement? currentElement,
    List<String> elementOptions,
    double realWidth,
    double realHeight,
  ) {
    final theme = Theme.of(context);
    final int activeTab = controller.activeEditorTab.value;

    return Container(
      color: theme.cardColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // --- COMPACT TOP TAB SWITCHER ---
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: theme.scaffoldBackgroundColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  _buildMainTabButton(
                    index: 0,
                    activeTab: activeTab,
                    icon: Remix.printer_line,
                    label: _tr("data_and_print", "Data & Cetak"),
                  ),
                  _buildMainTabButton(
                    index: 1,
                    activeTab: activeTab,
                    icon: Remix.layout_masonry_line,
                    label: _tr("design_and_elements", "Desain & Layer"),
                    badge: currentElement != null ? "•" : null,
                  ),
                ],
              ),
            ),
          ),

          // --- SCROLLABLE TAB CONTENT ---
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              physics: const BouncingScrollPhysics(),
              child: activeTab == 0 ? _buildDataAndPrintTab() : _buildDesignAndElementTab(currentElement, elementOptions, realWidth, realHeight),
            ),
          ),

          // --- STICKY COMPACT ACTION BAR ---
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(
              color: theme.cardColor,
              border: Border(top: BorderSide(color: theme.dividerColor.withOpacity(0.06))),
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
                            ? const SizedBox(width: 14, height: 14, child: LoadingAnimationWidget())
                            : Text(
                                AppHelper.translate("apply_setting"),
                                style: TextStyle(
                                  color: isBusy ? theme.disabledColor : theme.primaryColor,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 11.5,
                                ),
                              ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 6,
                    child: DynamicButton(
                      onTap: isBusy ? null : () => controller.saveTemplateAndPrintIdCards(context),
                      backgroundColor: isBusy ? theme.disabledColor : theme.primaryColor,
                      hoverColor: isBusy ? theme.disabledColor : theme.primaryColor,
                      borderRadius: BorderRadius.circular(9),
                      minimumSize: const Size(36, 38),
                      builder: (isHovered) => Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(EvaIcons.printerOutline, size: 15, color: Colors.white),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              count > 0 ? "${AppHelper.translate("save_and_print")} ($count)" : AppHelper.translate("save_and_print"),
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
                ],
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildMainTabButton({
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
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 8),
          decoration: BoxDecoration(
            color: isSelected ? theme.cardColor : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            boxShadow: isSelected ? [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 4, offset: const Offset(0, 1))] : null,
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
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface.withOpacity(0.6),
                ),
              ),
              if (badge != null) ...[
                const SizedBox(width: 4),
                Text(
                  badge,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: theme.primaryColor),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 1: DATA & PENGATURAN CETAK (COMPACT & MODERN)
  // ===========================================================================
  Widget _buildDataAndPrintTab() {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Target Category Pill Selector
        _sectionHeader(_tr("card_category", "Kategori Kartu")),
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
                _buildCategoryTabItem(AppHelper.translate("student"), 'student', currentCat),
                _buildCategoryTabItem(AppHelper.translate("teacher"), 'teacher', currentCat),
                _buildCategoryTabItem(AppHelper.translate("staff_tu"), 'staff', currentCat),
              ],
            ),
          );
        }),
        const SizedBox(height: 12),

        // 2. Data Source Selection (Classrooms / Staff)
        Obx(() {
          if (controller.targetCategory.value == 'student') {
            final bool hasClasses = controller.availableClassroomsForPrint.isNotEmpty;
            final bool allSelected = hasClasses && controller.selectedClassIdsToPrint.length == controller.availableClassroomsForPrint.length;

            return _compactCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppHelper.translate("class_data_source"),
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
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
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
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
                        AppHelper.translate("no_active_class"),
                        style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: theme.disabledColor),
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
                              onTap: () => controller.toggleClassroomSelection(cId, !isSelected),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 120),
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                                decoration: BoxDecoration(
                                  color: isSelected ? theme.primaryColor : theme.cardColor,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: isSelected ? theme.primaryColor : theme.dividerColor.withOpacity(0.1),
                                  ),
                                ),
                                child: Text(
                                  c.name ?? AppHelper.translate("unknown"),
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
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: theme.cardColor,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(EvaIcons.peopleOutline, size: 14, color: theme.primaryColor),
                              const SizedBox(width: 6),
                              Text(
                                "${AppHelper.translate("selected_students")}: ",
                                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w500),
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
                          InkWell(
                            onTap: controller.isFetchingStudents.value ? null : _showStudentSelectionDialog,
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                              child: Text(
                                AppHelper.translate("choose_specific"),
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
            String label = controller.targetCategory.value == 'teacher' ? AppHelper.translate("teacher") : AppHelper.translate("staff_tu");
            return _compactCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        "$label ${AppHelper.translate("selected")}",
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        "${controller.selectedStaffIdsToPrint.length} / ${controller.availableStaffForPrint.length}",
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: theme.primaryColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DynamicButton(
                    onTap: controller.isFetchingStaff.value ? null : () => _showStaffSelectionDialog(label),
                    backgroundColor: theme.cardColor,
                    hoverColor: theme.cardColor,
                    borderRadius: BorderRadius.circular(8),
                    minimumSize: const Size(double.infinity, 34),
                    builder: (isHovered) => Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(EvaIcons.personOutline, size: 14, color: theme.primaryColor),
                        const SizedBox(width: 6),
                        Text(
                          '${AppHelper.translate("choose_specific")} $label',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: theme.primaryColor),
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

        // 3. Paper Size Pill Selector
        _sectionHeader(AppHelper.translate("paper_size")),
        const SizedBox(height: 5),
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            children: [
              _buildPaperSizePill('A4', 'A4'),
              _buildPaperSizePill('F4', 'F4 / Folio'),
              _buildPaperSizePill('Legal', 'Legal'),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // 4. Print Side & Page Alignment (Solves Front Left vs Back Right Duplex Alignment)
        _sectionHeader(_tr("print_side_and_alignment", "Sisi Cetak & Align Kertas")),
        const SizedBox(height: 5),
        Obx(() {
          final bool fEnabled = controller.printFront.value;
          final bool bEnabled = controller.printBack.value;
          final String fAlign = controller.frontPrintAlign.value;
          final String bAlign = controller.backPrintAlign.value;

          return _compactCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Front Side Row
                _buildPrintSideAlignRow(
                  label: AppHelper.translate("front"),
                  isEnabled: fEnabled,
                  currentAlign: fAlign,
                  onToggle: (v) => controller.printFront.value = v,
                  onAlignChanged: (al) => controller.frontPrintAlign.value = al,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Divider(height: 1, color: theme.dividerColor.withOpacity(0.06)),
                ),
                // Back Side Row
                _buildPrintSideAlignRow(
                  label: AppHelper.translate("back"),
                  isEnabled: bEnabled,
                  currentAlign: bAlign,
                  onToggle: (v) => controller.printBack.value = v,
                  onAlignChanged: (al) => controller.backPrintAlign.value = al,
                ),

                // Duplex Helper Preset & Row Mirror Option
                if (fEnabled && bEnabled) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Divider(height: 1, color: theme.dividerColor.withOpacity(0.06)),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _tr("mirror_back_row", "Mirror Urutan Baris Belakang"),
                              style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              _tr(
                                "mirror_back_row_hint",
                                "Balik urutan kartu per baris agar pas saat kertas dibalik",
                              ),
                              style: TextStyle(
                                fontSize: 9.5,
                                color: theme.colorScheme.onSurface.withOpacity(0.5),
                              ),
                            ),
                          ],
                        ),
                      ),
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

  Widget _buildPaperSizePill(String value, String label) {
    final theme = Theme.of(context);
    final bool isSelected = controller.template.value?.paperSize == value;
    return Expanded(
      child: InkWell(
        onTap: () {
          if (controller.template.value != null) {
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

  Widget _buildPrintSideAlignRow({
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
        InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => onToggle(!isEnabled),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: Checkbox(
                  visualDensity: VisualDensity.compact,
                  activeColor: theme.primaryColor,
                  value: isEnabled,
                  onChanged: (v) => onToggle(v ?? false),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isEnabled ? theme.colorScheme.onSurface : theme.disabledColor,
                ),
              ),
            ],
          ),
        ),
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
                    icon: Remix.align_left,
                    tooltip: _tr("align_left", "Rata Kiri"),
                    label: _tr("left_short", "Kiri"),
                    isSelected: currentAlign == 'left',
                    onTap: () => onAlignChanged('left'),
                  ),
                  _buildPageAlignBtn(
                    icon: Remix.align_center,
                    tooltip: _tr("align_center", "Rata Tengah"),
                    label: _tr("center_short", "Tengah"),
                    isSelected: currentAlign == 'center',
                    onTap: () => onAlignChanged('center'),
                  ),
                  _buildPageAlignBtn(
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

  Widget _buildPageAlignBtn({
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
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: isSelected ? theme.primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 12,
                color: isSelected ? Colors.white : theme.colorScheme.onSurface.withOpacity(0.65),
              ),
              const SizedBox(width: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 9.5,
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
  // TAB 2: DESAIN & INSPEKTOR ELEMEN (COMPACT & MODERN)
  // ===========================================================================
  Widget _buildDesignAndElementTab(
    IdCardElement? currentElement,
    List<String> elementOptions,
    double realWidth,
    double realHeight,
  ) {
    final theme = Theme.of(context);
    final String sel = controller.selectedElement.value;
    final bool isImage = ['photo_element', 'school_logo_element'].contains(sel) || sel.startsWith('custom_image_');
    final bool isQR = sel == 'qr_code_element';
    final bool isText = !isImage && !isQR;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Compact Background Row
        _sectionHeader(_tr("card_background", "Background Sisi Aktif (${controller.activeSide.value == 'front' ? 'Depan' : 'Belakang'})")),
        const SizedBox(height: 5),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 32,
                child: TextFormField(
                  key: Key('${controller.activeSide.value}_${controller.activeLayout.backgroundUrl}'),
                  initialValue: controller.activeLayout.backgroundUrl,
                  style: AppDecoration.inputTextStyle(context)?.copyWith(fontSize: 11),
                  decoration:
                      AppDecoration.customInputDecoration(
                        context,
                        hintText: AppHelper.translate("background_url_optional"),
                        bgColor: theme.scaffoldBackgroundColor,
                        borderRadius: 8,
                      ).copyWith(
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      ),
                  onFieldSubmitted: (val) {
                    controller.activeLayout.backgroundUrl = val.trim();
                    controller.refreshTemplate();
                  },
                ),
              ),
            ),
            const SizedBox(width: 6),
            _compactIconButton(
              icon: EvaIcons.cloudUploadOutline,
              tooltip: AppHelper.translate("upload"),
              isLoading: controller.isUploadingBg.value,
              onTap: _uploadBackground,
            ),
            if (controller.activeLayout.backgroundUrl.isNotEmpty) ...[
              const SizedBox(width: 4),
              _compactIconButton(
                icon: EvaIcons.close,
                tooltip: _tr("clear_background", "Hapus Background"),
                color: Colors.redAccent,
                onTap: () {
                  controller.activeLayout.backgroundUrl = '';
                  controller.refreshTemplate();
                },
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),

        // 2. Element Picker + Add Text/Image Actions
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _sectionHeader(AppHelper.translate("edit_element_position")),
            Row(
              children: [
                _miniAddChip(
                  icon: Remix.text,
                  label: _tr("add_text_short", "+ Teks"),
                  onTap: () {
                    controller.activeLayout.customLabels.add(
                      IdCardElement(label: AppHelper.translate("new_text"), x: 10, y: 10, w: 100, zIndex: 10),
                    );
                    controller.selectedElement.value = 'custom_label_${controller.activeLayout.customLabels.length}';
                    controller.refreshTemplate();
                  },
                ),
                const SizedBox(width: 4),
                _miniAddChip(
                  icon: Remix.image_add_line,
                  label: _tr("add_image_short", "+ Gambar"),
                  onTap: _addCustomImage,
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 5),
        DropdownButtonFormField<String>(
          value: elementOptions.contains(sel) ? sel : 'select_element_placeholder',
          icon: const Icon(EvaIcons.chevronDownOutline, size: 15),
          decoration:
              AppDecoration.customInputDecoration(
                context,
                bgColor: theme.scaffoldBackgroundColor,
                borderRadius: 8,
              ).copyWith(
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                isDense: true,
              ),
          style: AppDecoration.inputTextStyle(context)?.copyWith(fontWeight: FontWeight.w600, fontSize: 11.5),
          items: elementOptions
              .map(
                (e) => DropdownMenuItem(
                  value: e,
                  child: Text(_formatElementLabel(e)),
                ),
              )
              .toList(),
          onChanged: (val) {
            if (val != null) {
              controller.selectedElement.value = val;
              controller.refreshTemplate();
            }
          },
        ),
        const SizedBox(height: 10),

        // 3. Element Properties Inspector
        if (currentElement == null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
            ),
            child: Column(
              children: [
                Icon(Remix.cursor_line, size: 20, color: theme.primaryColor.withOpacity(0.6)),
                const SizedBox(height: 6),
                Text(
                  AppHelper.translate("click_element_to_modify"),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          )
        else
          _compactCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header: Visibility Toggle + Delete Custom Element
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          height: 22,
                          child: Switch(
                            value: currentElement.isVisible,
                            activeColor: theme.primaryColor,
                            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            onChanged: (val) {
                              currentElement.isVisible = val;
                              controller.refreshTemplate();
                            },
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          AppHelper.translate("show_on_card"),
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                    if (sel.startsWith('custom_label_') || sel.startsWith('custom_image_'))
                      InkWell(
                        borderRadius: BorderRadius.circular(6),
                        onTap: () {
                          if (sel.startsWith('custom_label_')) {
                            int idx = int.tryParse(sel.replaceAll('custom_label_', '')) ?? 1;
                            if (idx - 1 >= 0 && idx - 1 < controller.activeLayout.customLabels.length) {
                              controller.activeLayout.customLabels.removeAt(idx - 1);
                            }
                          } else {
                            int idx = int.tryParse(sel.replaceAll('custom_image_', '')) ?? 1;
                            if (idx - 1 >= 0 && idx - 1 < controller.activeLayout.customImages.length) {
                              controller.activeLayout.customImages.removeAt(idx - 1);
                            }
                          }
                          controller.selectedElement.value = 'select_element_placeholder';
                          controller.refreshTemplate();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                          child: Row(
                            children: [
                              const Icon(EvaIcons.trash2Outline, color: Colors.redAccent, size: 13),
                              const SizedBox(width: 3),
                              Text(
                                _tr("delete", "Hapus"),
                                style: const TextStyle(color: Colors.redAccent, fontSize: 10.5, fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),

                if (currentElement.isVisible) ...[
                  const SizedBox(height: 8),
                  // 6-Way Quick Align Toolbar on Canvas
                  _buildQuickAlignToolbar(currentElement, realWidth, realHeight),

                  // Custom Label Text Input
                  if (sel.startsWith('custom_label_')) ...[
                    TextFormField(
                      key: Key(sel),
                      initialValue: currentElement.label,
                      style: AppDecoration.inputTextStyle(context)?.copyWith(fontWeight: FontWeight.w500, fontSize: 11.5),
                      maxLines: 2,
                      minLines: 1,
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        labelText: AppHelper.translate("text_content"),
                        bgColor: theme.cardColor,
                        borderRadius: 7,
                      ).copyWith(isDense: true, contentPadding: const EdgeInsets.all(8)),
                      onChanged: (v) {
                        currentElement.label = v;
                        controller.refreshTemplate();
                      },
                    ),
                    const SizedBox(height: 8),
                  ],

                  // Compact Typography & Color Bar for Text Elements
                  if (isText) ...[
                    _buildCompactTextStyleBar(currentElement),
                    const SizedBox(height: 6),
                  ],

                  // Sliders for Position & Dimensions
                  ValueInputSlider(
                    label: AppHelper.translate("position_x"),
                    value: currentElement.x,
                    max: realWidth,
                    onChanged: (v) {
                      currentElement.x = v;
                      controller.refreshTemplate();
                    },
                  ),
                  ValueInputSlider(
                    label: AppHelper.translate("position_y"),
                    value: currentElement.y,
                    max: realHeight,
                    onChanged: (v) {
                      currentElement.y = v;
                      controller.refreshTemplate();
                    },
                  ),
                  ValueInputSlider(
                    label: AppHelper.translate("width_w"),
                    value: currentElement.w,
                    max: 300,
                    onChanged: (v) {
                      currentElement.w = v;
                      controller.refreshTemplate();
                    },
                  ),
                  if (isImage || isQR)
                    ValueInputSlider(
                      label: AppHelper.translate("height_h"),
                      value: currentElement.h,
                      max: 300,
                      onChanged: (v) {
                        currentElement.h = v;
                        controller.refreshTemplate();
                      },
                    ),
                  if (isText)
                    ValueInputSlider(
                      label: AppHelper.translate("font_size"),
                      value: currentElement.fontSize,
                      max: 50,
                      onChanged: (v) {
                        currentElement.fontSize = v;
                        controller.refreshTemplate();
                      },
                    ),
                  ValueInputSlider(
                    label: AppHelper.translate("rotation"),
                    value: currentElement.rotation,
                    max: 360,
                    onChanged: (v) {
                      currentElement.rotation = v;
                      controller.refreshTemplate();
                    },
                  ),
                  ValueInputSlider(
                    label: AppHelper.translate("layer_z"),
                    value: currentElement.zIndex.toDouble(),
                    max: 20,
                    onChanged: (v) {
                      currentElement.zIndex = v.toInt();
                      controller.refreshTemplate();
                    },
                  ),

                  if (isImage) ...[
                    ValueInputSlider(
                      label: AppHelper.translate("radius"),
                      value: currentElement.borderRadius,
                      max: 100,
                      onChanged: (v) {
                        currentElement.borderRadius = v;
                        controller.refreshTemplate();
                      },
                    ),
                    ValueInputSlider(
                      label: AppHelper.translate("line_thickness"),
                      value: currentElement.borderWidth,
                      max: 20,
                      onChanged: (v) {
                        currentElement.borderWidth = v;
                        controller.refreshTemplate();
                      },
                    ),
                    const SizedBox(height: 4),
                    _colorInput(AppHelper.translate("line_color"), currentElement.borderColorHex, (val) {
                      currentElement.borderColorHex = val;
                    }),
                  ],

                  if (isQR) ...[
                    const SizedBox(height: 4),
                    _colorInput(AppHelper.translate("qr_color"), currentElement.colorHex, (val) {
                      currentElement.colorHex = val;
                    }),
                  ],
                ],
              ],
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }

  String _formatElementLabel(String e) {
    if (e == 'select_element_placeholder') return AppHelper.translate("choose_element");
    if (e.startsWith('custom_label_')) return '${AppHelper.translate("custom_label")} ${e.split('_').last}';
    if (e.startsWith('custom_image_')) return '${AppHelper.translate("custom_image")} ${e.split('_').last}';
    return AppHelper.translate(e);
  }

  Widget _buildQuickAlignToolbar(IdCardElement el, double realWidth, double realHeight) {
    double elemH = el.h > 0 ? el.h : (el.fontSize > 0 ? el.fontSize * 1.3 : 16.0);

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _tr("quick_position", "Posisi & Align Cepat"),
            style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _buildQuickAlignIconBtn(
                icon: Remix.align_left,
                tooltip: _tr("align_left_edge", "Rata Kiri Kartu"),
                onTap: () {
                  el.x = 4.0;
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 4),
              _buildQuickAlignIconBtn(
                icon: Remix.align_center,
                tooltip: AppHelper.translate("align_center_horizontal"),
                onTap: () {
                  el.x = math.max(0.0, (realWidth - el.w) / 2);
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 4),
              _buildQuickAlignIconBtn(
                icon: Remix.align_right,
                tooltip: _tr("align_right_edge", "Rata Kanan Kartu"),
                onTap: () {
                  el.x = math.max(0.0, realWidth - el.w - 4.0);
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 4),
              _buildQuickAlignIconBtn(
                icon: Remix.align_top,
                tooltip: _tr("align_top_edge", "Rata Atas Kartu"),
                onTap: () {
                  el.y = 4.0;
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 4),
              _buildQuickAlignIconBtn(
                icon: Remix.align_vertically,
                tooltip: AppHelper.translate("align_center_vertical"),
                onTap: () {
                  el.y = math.max(0.0, (realHeight - elemH) / 2);
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 4),
              _buildQuickAlignIconBtn(
                icon: Remix.align_bottom,
                tooltip: _tr("align_bottom_edge", "Rata Bawah Kartu"),
                onTap: () {
                  el.y = math.max(0.0, realHeight - elemH - 4.0);
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 4),
              _buildQuickAlignIconBtn(
                icon: Remix.focus_2_line,
                tooltip: AppHelper.translate("center_exactly_on_card"),
                onTap: () {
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

  Widget _buildQuickAlignIconBtn({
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

  Widget _buildCompactTextStyleBar(IdCardElement element) {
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
          // Text Alignment Toggle
          Row(
            children: [
              _miniStyleToggleBtn(
                icon: Remix.align_left,
                isActive: element.textAlign == 'left',
                onTap: () {
                  element.textAlign = 'left';
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 3),
              _miniStyleToggleBtn(
                icon: Remix.align_center,
                isActive: element.textAlign == 'center',
                onTap: () {
                  element.textAlign = 'center';
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 3),
              _miniStyleToggleBtn(
                icon: Remix.align_right,
                isActive: element.textAlign == 'right',
                onTap: () {
                  element.textAlign = 'right';
                  controller.refreshTemplate();
                },
              ),
            ],
          ),
          Container(width: 1, height: 18, color: theme.dividerColor.withOpacity(0.1)),
          // Bold / Italic Toggle
          Row(
            children: [
              _miniStyleToggleBtn(
                icon: Remix.bold,
                isActive: element.isBold,
                onTap: () {
                  element.isBold = !element.isBold;
                  controller.refreshTemplate();
                },
              ),
              const SizedBox(width: 3),
              _miniStyleToggleBtn(
                icon: Remix.italic,
                isActive: element.isItalic,
                onTap: () {
                  element.isItalic = !element.isItalic;
                  controller.refreshTemplate();
                },
              ),
            ],
          ),
          Container(width: 1, height: 18, color: theme.dividerColor.withOpacity(0.1)),
          // Color Swatch + Hex Trigger
          InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () {
              _showColorPicker(AppHelper.translate("text_color"), element.colorHex, (newColor) {
                element.colorHex = newColor;
                controller.refreshTemplate();
              });
            },
            child: Row(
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
                Text(
                  element.colorHex.toUpperCase(),
                  style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniStyleToggleBtn({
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

  Widget _colorInput(String label, String value, Function(String) onChanged) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          SizedBox(
            width: 68,
            child: Text(
              label,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: theme.colorScheme.onSurface.withOpacity(0.75)),
            ),
          ),
          Expanded(
            child: SizedBox(
              height: 26,
              child: TextFormField(
                key: Key(label + value),
                initialValue: value,
                style: AppDecoration.inputTextStyle(context)?.copyWith(fontWeight: FontWeight.w500, fontSize: 10.5),
                decoration:
                    AppDecoration.customInputDecoration(
                      context,
                      bgColor: theme.cardColor,
                      borderRadius: 6,
                    ).copyWith(
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    ),
                onFieldSubmitted: (newVal) {
                  onChanged(newVal);
                  controller.refreshTemplate();
                },
              ),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () {
              _showColorPicker('${AppHelper.translate("choose")} $label', value, (newColor) {
                onChanged(newColor);
                controller.refreshTemplate();
              });
            },
            child: Container(
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                color: _parseColor(value),
                border: Border.all(color: Colors.grey.withOpacity(0.25)),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 10.5,
        fontWeight: FontWeight.w600,
        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
      ),
    );
  }

  Widget _compactCard({required Widget child}) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
      ),
      child: child,
    );
  }

  Widget _compactIconButton({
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
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
          ),
          alignment: Alignment.center,
          child: isLoading ? const SizedBox(width: 14, height: 14, child: LoadingAnimationWidget()) : Icon(icon, size: 15, color: color ?? theme.primaryColor),
        ),
      ),
    );
  }

  Widget _miniAddChip({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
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
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: theme.primaryColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryTabItem(String title, String categoryKey, String currentCat) {
    final theme = Theme.of(context);
    bool isSelected = currentCat == categoryKey;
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
  // PREVIEW PANEL & INTERACTIVE CARD CANVAS
  // ===========================================================================
  Widget _wrapSelectable(IdCardElement el, String elementName, Widget child, {bool isText = false}) {
    if (!el.isVisible) return const SizedBox.shrink();

    final bool isSelected = controller.selectedElement.value == elementName;

    Widget content = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => controller.selectElementOnCanvas(elementName),
      onPanUpdate: isSelected
          ? (details) {
              el.x = math.max(0.0, el.x + details.delta.dx);
              el.y = math.max(0.0, el.y + details.delta.dy);
              controller.refreshTemplate();
            }
          : null,
      child: Transform.rotate(
        angle: el.rotation * math.pi / 180,
        child: Container(
          width: math.max(0.0, el.w),
          height: isText ? null : math.max(0.0, el.h),
          alignment: isText ? _getAlignment(el.textAlign) : null,
          decoration: isSelected
              ? BoxDecoration(
                  border: Border.all(color: Theme.of(context).primaryColor, width: 1.0),
                  borderRadius: BorderRadius.circular(isText ? 0.0 : el.borderRadius),
                  color: Theme.of(context).primaryColor.withOpacity(0.05),
                )
              : BoxDecoration(
                  border: Border.all(color: Colors.transparent, width: 1.0),
                  borderRadius: BorderRadius.circular(isText ? 0.0 : el.borderRadius),
                ),
          child: isText ? child : SizedBox.expand(child: child),
        ),
      ),
    );

    return Positioned(left: el.x, top: el.y, child: content);
  }

  Widget _previewPanel(String instName, String? instLogo, double realWidth, double realHeight, bool isVert) {
    final theme = Theme.of(context);
    final IdCardLayoutModel layout = controller.activeLayout;

    return Container(
      color: theme.scaffoldBackgroundColor,
      child: Column(
        children: [
          // Top Minimalist Floating Controls
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Front / Back Switcher
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                  ),
                  child: Row(
                    children: [
                      _previewTogglePill(
                        label: AppHelper.translate("front"),
                        isActive: controller.activeSide.value == 'front',
                        onTap: () => controller.pageController.animateToPage(
                          0,
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        ),
                      ),
                      _previewTogglePill(
                        label: AppHelper.translate("back"),
                        isActive: controller.activeSide.value == 'back',
                        onTap: () => controller.pageController.animateToPage(
                          1,
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOut,
                        ),
                      ),
                    ],
                  ),
                ),

                // Live Print Alignment Status Pill
                Obx(() {
                  final String paper = controller.template.value?.paperSize ?? 'A4';
                  final String fAlign = _alignLabel(controller.frontPrintAlign.value);
                  final String bAlign = _alignLabel(controller.backPrintAlign.value);
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: theme.cardColor,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Remix.file_paper_2_line, size: 12, color: theme.primaryColor),
                        const SizedBox(width: 5),
                        Text(
                          "$paper • Depan: $fAlign | Belakang: $bAlign",
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: theme.colorScheme.onSurface.withOpacity(0.7),
                          ),
                        ),
                      ],
                    ),
                  );
                }),

                // Orientation Switcher
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: theme.cardColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                  ),
                  child: Row(
                    children: [
                      _previewTogglePill(
                        label: AppHelper.translate("vert"),
                        isActive: isVert,
                        onTap: () => controller.switchOrientation('vertical'),
                      ),
                      _previewTogglePill(
                        label: AppHelper.translate("horz"),
                        isActive: !isVert,
                        onTap: () => controller.switchOrientation('horizontal'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Interactive Card Canvas
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              child: SizedBox.expand(
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: GestureDetector(
                    onTap: () {
                      controller.selectedElement.value = 'select_element_placeholder';
                      controller.refreshTemplate();
                    },
                    child: Container(
                      width: realWidth,
                      height: realHeight,
                      clipBehavior: Clip.antiAlias,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 24,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: PageView(
                        physics: const NeverScrollableScrollPhysics(),
                        controller: controller.pageController,
                        onPageChanged: (index) => controller.switchSide(index),
                        children: [
                          _buildCardPreview(layout, instName, instLogo),
                          _buildCardPreview(layout, instName, instLogo),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Subtle Bottom Hint Bar
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              _tr("canvas_drag_hint", "Klik elemen pada kartu untuk mengedit atau geser untuk mengatur posisi"),
              style: TextStyle(fontSize: 10, color: theme.colorScheme.onSurface.withOpacity(0.45)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _previewTogglePill({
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

  Widget _buildCardPreview(IdCardLayoutModel layout, String instName, String? instLogo) {
    List<Map<String, dynamic>> renderLayers = [];

    renderLayers.add({
      'z': layout.photo.zIndex,
      'w': _wrapSelectable(
        layout.photo,
        'photo_element',
        Container(
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(layout.photo.borderRadius),
            border: layout.photo.borderWidth > 0 ? Border.all(color: _parseColor(layout.photo.borderColorHex), width: layout.photo.borderWidth) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: const Center(child: Icon(EvaIcons.person, color: Colors.white, size: 24)),
        ),
      ),
    });

    renderLayers.add({
      'z': layout.schoolLogo.zIndex,
      'w': _wrapSelectable(
        layout.schoolLogo,
        'school_logo_element',
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(layout.schoolLogo.borderRadius),
            border: layout.schoolLogo.borderWidth > 0 ? Border.all(color: _parseColor(layout.schoolLogo.borderColorHex), width: layout.schoolLogo.borderWidth) : null,
          ),
          clipBehavior: Clip.antiAlias,
          child: instLogo != null ? Image.network(instLogo, fit: BoxFit.contain) : const Center(child: Icon(EvaIcons.shield, color: Colors.blueGrey, size: 16)),
        ),
      ),
    });

    renderLayers.add({
      'z': layout.qrCode.zIndex,
      'w': _wrapSelectable(
        layout.qrCode,
        'qr_code_element',
        FittedBox(
          fit: BoxFit.fill,
          child: Icon(Icons.qr_code_2, color: _parseColor(layout.qrCode.colorHex)),
        ),
      ),
    });

    String sampleName = AppHelper.translate("john_doe_placeholder");
    String sampleId = "123456789";
    String sampleSub = AppHelper.translate("grade_10_a_placeholder");

    if (controller.targetCategory.value == 'teacher') {
      sampleName = AppHelper.translate("siti_aminah_placeholder");
      sampleId = "19750812 200003 2 001";
      sampleSub = AppHelper.translate("math_teacher");
    } else if (controller.targetCategory.value == 'staff') {
      sampleName = AppHelper.translate("budi_santoso_placeholder");
      sampleId = "19880415 201201 1 002";
      sampleSub = AppHelper.translate("admin_tu_staff_placeholder");
    }

    var textItems = [
      {'el': layout.schoolName, 'name': 'school_name_element', 'text': instName.toUpperCase()},
      {'el': layout.name, 'name': 'name_element', 'text': sampleName},
      {'el': layout.nisn, 'name': 'nisn_nip_element', 'text': sampleId},
      {'el': layout.className, 'name': 'class_position_element', 'text': sampleSub},
    ];

    for (var item in textItems) {
      IdCardElement el = item['el'] as IdCardElement;
      renderLayers.add({
        'z': el.zIndex,
        'w': _wrapSelectable(
          el,
          item['name'].toString(),
          Text(
            item['text'].toString(),
            textAlign: el.textAlign == 'center' ? TextAlign.center : (el.textAlign == 'right' ? TextAlign.right : TextAlign.left),
            style: TextStyle(
              fontWeight: el.isBold ? FontWeight.w600 : FontWeight.normal,
              fontStyle: el.isItalic ? FontStyle.italic : FontStyle.normal,
              fontSize: el.fontSize,
              color: _parseColor(el.colorHex),
            ),
          ),
          isText: true,
        ),
      });
    }

    for (int i = 0; i < layout.customLabels.length; i++) {
      IdCardElement el = layout.customLabels[i];
      renderLayers.add({
        'z': el.zIndex,
        'w': _wrapSelectable(
          el,
          'custom_label_${i + 1}',
          Text(
            el.label,
            textAlign: el.textAlign == 'center' ? TextAlign.center : (el.textAlign == 'right' ? TextAlign.right : TextAlign.left),
            style: TextStyle(
              fontWeight: el.isBold ? FontWeight.w600 : FontWeight.normal,
              fontStyle: el.isItalic ? FontStyle.italic : FontStyle.normal,
              fontSize: el.fontSize,
              color: _parseColor(el.colorHex),
            ),
          ),
          isText: true,
        ),
      });
    }

    for (int i = 0; i < layout.customImages.length; i++) {
      IdCardElement el = layout.customImages[i];
      renderLayers.add({
        'z': el.zIndex,
        'w': _wrapSelectable(
          el,
          'custom_image_${i + 1}',
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(el.borderRadius),
              border: el.borderWidth > 0 ? Border.all(color: _parseColor(el.borderColorHex), width: el.borderWidth) : null,
            ),
            clipBehavior: Clip.antiAlias,
            child: Image.network(
              el.imageUrl,
              fit: BoxFit.fill,
              errorBuilder: (_, __, ___) => Center(
                child: Text(AppHelper.translate("err"), style: const TextStyle(fontSize: 8)),
              ),
            ),
          ),
        ),
      });
    }

    renderLayers.sort((a, b) => (a['z'] as int).compareTo(b['z'] as int));

    List<Widget> stackChildren = [];
    if (layout.backgroundUrl.isNotEmpty) {
      stackChildren.add(
        Positioned.fill(
          child: Image.network(
            layout.backgroundUrl,
            fit: BoxFit.fill,
            errorBuilder: (_, __, ___) => Center(
              child: Text(AppHelper.translate("bg_err"), style: const TextStyle(fontSize: 8)),
            ),
          ),
        ),
      );
    }

    stackChildren.addAll(renderLayers.map((e) => e['w'] as Widget));

    return Stack(children: stackChildren);
  }
}
