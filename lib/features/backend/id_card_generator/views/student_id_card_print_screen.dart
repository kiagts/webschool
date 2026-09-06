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

class ValueInputSlider extends StatefulWidget {
  final String label;
  final double value;
  final double max;
  final Function(double) onChanged;

  const ValueInputSlider({super.key, required this.label, required this.value, required this.max, required this.onChanged});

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
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          SizedBox(
            width: 75,
            child: Text(widget.label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderTheme.of(context).copyWith(trackHeight: 2, thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5), overlayShape: const RoundSliderOverlayShape(overlayRadius: 10)),
              child: Slider(
                value: widget.value.clamp(0.0, widget.max),
                max: widget.max,
                min: 0,
                activeColor: Theme.of(context).primaryColor.withOpacity(0.8),
                onChanged: widget.onChanged,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 45,
            child: TextField(
              controller: _ctrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              style: AppDecoration.inputTextStyle(context)?.copyWith(fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor, fontSize: 11),
              textAlign: TextAlign.center,
              decoration:
                  AppDecoration.customInputDecoration(
                    context,
                    bgColor: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: 6,
                  ).copyWith(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                  ),
              onSubmitted: (val) {
                double? parsed = double.tryParse(val);
                if (parsed != null) widget.onChanged(parsed.clamp(0.0, widget.max));
              },
            ),
          ),
        ],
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
    controller.fetchIdCardTemplate();
    controller.fetchClassroomsForPrint();
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<StudentIdCardPrintController>();
  }

  void _showStudentSelectionDialog() {
    controller.searchStudentQuery.value = '';
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.05)),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          actionsPadding: const EdgeInsets.all(20),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(AppHelper.translate("choose_specific_student"), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              Obx(
                () => Text(
                  "${controller.selectedStudentIdsToPrint.length} / ${controller.availableStudentsForPrint.length}",
                  style: TextStyle(fontSize: 12, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 450,
            height: 550,
            child: Obx(() {
              if (controller.isFetchingStudents.value) {
                return const Center(child: LoadingAnimationWidget());
              }
              if (controller.availableStudentsForPrint.isEmpty) {
                return Center(
                  child: Text(
                    AppHelper.translate("no_students_found_in_class"),
                    style: TextStyle(color: Theme.of(context).disabledColor),
                  ),
                );
              }

              final filteredStudents = controller.filteredStudentsForPrint;
              bool isAllFilteredSelected = filteredStudents.isNotEmpty && filteredStudents.every((s) => controller.selectedStudentIdsToPrint.contains(s.id));

              return Column(
                children: [
                  TextField(
                    onChanged: (val) => controller.searchStudentQuery.value = val,
                    style: AppDecoration.inputTextStyle(context),
                    decoration:
                        AppDecoration.customInputDecoration(
                          context,
                          hintText: AppHelper.translate("search_student_name"),
                          prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).disabledColor, size: 18),
                          bgColor: Theme.of(context).scaffoldBackgroundColor,
                          borderRadius: 12,
                        ).copyWith(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                        ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: isAllFilteredSelected ? Theme.of(context).primaryColor.withOpacity(0.05) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: CheckboxListTile(
                      title: Text(AppHelper.translate("select_all_search_results"), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                      value: isAllFilteredSelected,
                      activeColor: Theme.of(context).primaryColor,
                      side: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.3)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      onChanged: (val) {
                        if (val == true) {
                          for (var s in filteredStudents) {
                            if (!controller.selectedStudentIdsToPrint.contains(s.id)) {
                              controller.selectedStudentIdsToPrint.add(s.id!);
                            }
                          }
                        } else {
                          for (var s in filteredStudents) {
                            controller.selectedStudentIdsToPrint.remove(s.id);
                          }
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
                              style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13),
                            ),
                          )
                        : ListView.builder(
                            physics: const BouncingScrollPhysics(),
                            itemCount: filteredStudents.length,
                            itemBuilder: (context, index) {
                              final student = filteredStudents[index];
                              final isSelected = controller.selectedStudentIdsToPrint.contains(student.id);

                              return Container(
                                margin: const EdgeInsets.only(bottom: 4),
                                decoration: BoxDecoration(
                                  color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.04) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: CheckboxListTile(
                                  title: Text(student.name ?? AppHelper.translate("unknown"), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                                  subtitle: Text(
                                    "${AppHelper.translate("class_label")}: ${student.className ?? '-'}",
                                    style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                                  ),
                                  value: isSelected,
                                  activeColor: Theme.of(context).primaryColor,
                                  side: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.2)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                  onChanged: (val) {
                                    if (val == true) {
                                      controller.selectedStudentIdsToPrint.add(student.id!);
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
              backgroundColor: Theme.of(context).primaryColor,
              hoverColor: Theme.of(context).primaryColor,
              borderRadius: BorderRadius.circular(10),
              minimumSize: const Size(90, 40),
              builder: (isHovered) => Center(
                child: Text(
                  AppHelper.translate("done"),
                  style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 13),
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
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.05)),
          ),
          titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          contentPadding: const EdgeInsets.symmetric(horizontal: 20),
          actionsPadding: const EdgeInsets.all(20),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('${AppHelper.translate("choose_specific")} $roleLabel', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              Obx(
                () => Text(
                  "${controller.selectedStaffIdsToPrint.length} / ${controller.availableStaffForPrint.length}",
                  style: TextStyle(fontSize: 12, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 450,
            height: 550,
            child: Obx(() {
              if (controller.isFetchingStaff.value) {
                return const Center(child: LoadingAnimationWidget());
              }
              if (controller.availableStaffForPrint.isEmpty) {
                return Center(
                  child: Text(
                    '${AppHelper.translate("no_data_found")} $roleLabel.',
                    style: TextStyle(color: Theme.of(context).disabledColor),
                  ),
                );
              }

              final filteredStaff = controller.filteredStaffForPrint;
              bool isAllFilteredSelected = filteredStaff.isNotEmpty && filteredStaff.every((u) => controller.selectedStaffIdsToPrint.contains(u.id));

              return Column(
                children: [
                  TextField(
                    onChanged: (val) => controller.searchStaffQuery.value = val,
                    style: AppDecoration.inputTextStyle(context),
                    decoration:
                        AppDecoration.customInputDecoration(
                          context,
                          hintText: AppHelper.translate("search_name_or_id"),
                          prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).disabledColor, size: 18),
                          bgColor: Theme.of(context).scaffoldBackgroundColor,
                          borderRadius: 12,
                        ).copyWith(
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                        ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: isAllFilteredSelected ? Theme.of(context).primaryColor.withOpacity(0.05) : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: CheckboxListTile(
                      title: Text(AppHelper.translate("select_all_search_results"), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                      value: isAllFilteredSelected,
                      activeColor: Theme.of(context).primaryColor,
                      side: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.3)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      onChanged: (val) {
                        if (val == true) {
                          for (var u in filteredStaff) {
                            if (!controller.selectedStaffIdsToPrint.contains(u.id)) {
                              controller.selectedStaffIdsToPrint.add(u.id!);
                            }
                          }
                        } else {
                          for (var u in filteredStaff) {
                            controller.selectedStaffIdsToPrint.remove(u.id);
                          }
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
                              style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13),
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
                                margin: const EdgeInsets.only(bottom: 4),
                                decoration: BoxDecoration(
                                  color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.04) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: CheckboxListTile(
                                  title: Text(user.name ?? AppHelper.translate("unknown"), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
                                  subtitle: Text(
                                    "${AppHelper.translate("nip_id")}: $idCode • ${user.occupation ?? (user.role?.toUpperCase() ?? '-')}",
                                    style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                                  ),
                                  value: isSelected,
                                  activeColor: Theme.of(context).primaryColor,
                                  side: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.2)),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                  onChanged: (val) {
                                    if (val == true) {
                                      controller.selectedStaffIdsToPrint.add(user.id!);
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
              backgroundColor: Theme.of(context).primaryColor,
              hoverColor: Theme.of(context).primaryColor,
              borderRadius: BorderRadius.circular(10),
              minimumSize: const Size(90, 40),
              builder: (isHovered) => Center(
                child: Text(
                  AppHelper.translate("done"),
                  style: const TextStyle(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 13),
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
        height: MediaQuery.of(context).size.height * 0.8,
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        ),
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Text(AppHelper.translate("choose_from_template_gallery"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            Expanded(
              child: Obx(() {
                if (controller.globalTemplates.isEmpty) {
                  return Center(
                    child: Text(AppHelper.translate("no_templates_available"), style: const TextStyle(color: Colors.grey)),
                  );
                }
                return GridView.builder(
                  physics: const BouncingScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 0.8),
                  itemCount: controller.globalTemplates.length,
                  itemBuilder: (ctx, idx) {
                    final t = controller.globalTemplates[idx];
                    return InkWell(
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
                          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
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
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                t.name,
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

  Future<void> _uploadBackground() async {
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
          controller.refreshTemplate();
        }
      } catch (e) {
        if (mounted) AppSnackbar.error(context, '${AppHelper.translate("failed_to_upload_image")}: $e');
      } finally {
        controller.isUploadingBg.value = false;
      }
    }
  }

  Color _parseColor(String hexStr) {
    try {
      String hex = hexStr.replaceAll('#', '');
      if (hex.length == 6) hex = 'FF$hex';
      if (hex.length == 8) return Color(int.parse(hex, radix: 16));
    } catch (e) {}
    return Colors.black;
  }

  Alignment _getAlignment(String textAlign) {
    if (textAlign == 'center') return Alignment.center;
    if (textAlign == 'right') return Alignment.centerRight;
    return Alignment.centerLeft;
  }

  void _showColorPicker(String title, String currentColor, Function(String) onColorSelected) {
    TextEditingController hexCtrl = TextEditingController(text: currentColor.replaceAll('#', ''));
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: SizedBox(
          width: 280,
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
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: c,
                                shape: BoxShape.circle,
                                border: Border.all(color: Colors.grey.withOpacity(0.2)),
                              ),
                            ),
                          ),
                        )
                        .toList(),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: hexCtrl,
                style: AppDecoration.inputTextStyle(context),
                decoration: AppDecoration.customInputDecoration(
                  context,
                  labelText: AppHelper.translate("enter_custom_hex"),
                  bgColor: Theme.of(context).scaffoldBackgroundColor,
                ),
                onSubmitted: (val) {
                  onColorSelected('#$val');
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(AppHelper.translate("close"), style: const TextStyle(fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final instName = controller.setting.schoolSetting.value?.name ?? AppHelper.translate("school_name_placeholder");
    final instLogo = controller.setting.schoolSetting.value?.logo;
    bool isDesktop = MediaQuery.of(context).size.width > 850;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(AppHelper.translate("id_card_print_editor"), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
        elevation: 0,
        centerTitle: true,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        actions: [
          IconButton(onPressed: _showTemplateGallery, icon: const Icon(Remix.gallery_line, size: 20), tooltip: AppHelper.translate("global_template_gallery")),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 1200, minHeight: constraints.maxHeight),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04)),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.015), blurRadius: 20, offset: const Offset(0, 4))],
                  ),
                  child: Obx(() {
                    if (controller.template.value == null) {
                      return const Center(child: LoadingAnimationWidget());
                    }

                    bool isVert = controller.template.value!.activeOrientation == 'vertical';
                    double realWidth = isVert ? 153 : 244;
                    double realHeight = isVert ? 244 : 153;

                    IdCardElement? currentElement;
                    String sel = controller.selectedElement.value;
                    IdCardLayoutModel layout = controller.activeLayout;

                    if (sel.startsWith('custom_label_')) {
                      int idx = int.tryParse(sel.replaceAll('custom_label_', '')) ?? 1;
                      if (idx - 1 >= 0 && idx - 1 < layout.customLabels.length) currentElement = layout.customLabels[idx - 1];
                    } else if (sel.startsWith('custom_image_')) {
                      int idx = int.tryParse(sel.replaceAll('custom_image_', '')) ?? 1;
                      if (idx - 1 >= 0 && idx - 1 < layout.customImages.length) currentElement = layout.customImages[idx - 1];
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

                    List<String> elementOptions = ['select_element_placeholder', 'photo_element', 'qr_code_element', 'name_element', 'nisn_nip_element', 'class_position_element', 'school_logo_element', 'school_name_element'];
                    for (int i = 0; i < layout.customLabels.length; i++) elementOptions.add('custom_label_${i + 1}');
                    for (int i = 0; i < layout.customImages.length; i++) elementOptions.add('custom_image_${i + 1}');

                    return isDesktop
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(flex: 3, child: _editorPanel(currentElement, elementOptions, realWidth, realHeight)),
                              Expanded(flex: 7, child: _previewPanel(instName, instLogo, realWidth, realHeight, isVert)),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(flex: 4, child: _previewPanel(instName, instLogo, realWidth, realHeight, isVert)),
                              Expanded(flex: 6, child: _editorPanel(currentElement, elementOptions, realWidth, realHeight)),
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

  Widget _alignToggle(IdCardElement element) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 75,
            child: Text(AppHelper.translate("alignment"), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500)),
          ),
          ToggleButtons(
            constraints: const BoxConstraints(minHeight: 24, minWidth: 28),
            borderRadius: BorderRadius.circular(6),
            isSelected: [element.textAlign == 'left', element.textAlign == 'center', element.textAlign == 'right'],
            onPressed: (idx) {
              if (idx == 0) element.textAlign = 'left';
              if (idx == 1) element.textAlign = 'center';
              if (idx == 2) element.textAlign = 'right';
              controller.refreshTemplate();
            },
            children: const [Icon(Remix.align_left, size: 14), Icon(Remix.align_center, size: 14), Icon(Remix.align_right, size: 14)],
          ),
        ],
      ),
    );
  }

  Widget _fontStyleToggle(IdCardElement element) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 75,
            child: Text(AppHelper.translate("text_style"), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500)),
          ),
          ToggleButtons(
            constraints: const BoxConstraints(minHeight: 24, minWidth: 28),
            borderRadius: BorderRadius.circular(6),
            isSelected: [element.isBold, element.isItalic],
            onPressed: (idx) {
              if (idx == 0) element.isBold = !element.isBold;
              if (idx == 1) element.isItalic = !element.isItalic;
              controller.refreshTemplate();
            },
            children: const [Icon(Remix.bold, size: 14), Icon(Remix.italic, size: 14)],
          ),
        ],
      ),
    );
  }

  Widget _colorInput(String label, String value, Function(String) onChanged) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 75,
            child: Text(label, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: TextFormField(
              key: Key(label + value),
              initialValue: value,
              style: AppDecoration.inputTextStyle(context)?.copyWith(fontWeight: FontWeight.w500, fontSize: 11),
              decoration:
                  AppDecoration.customInputDecoration(
                    context,
                    bgColor: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: 6,
                  ).copyWith(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  ),
              onFieldSubmitted: (newVal) {
                onChanged(newVal);
                controller.refreshTemplate();
              },
            ),
          ),
          const SizedBox(width: 8),
          InkWell(
            onTap: () {
              _showColorPicker('${AppHelper.translate("choose")} $label', value, (newColor) {
                onChanged(newColor);
                controller.refreshTemplate();
              });
            },
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: _parseColor(value),
                border: Border.all(color: Colors.grey.withOpacity(0.2)),
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickAlignToolbar(IdCardElement el, double realWidth, double realHeight) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate("quick_position"), style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500)),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _buildAlignActionButton(
                  icon: Remix.align_center,
                  label: AppHelper.translate("center_x"),
                  tooltip: AppHelper.translate("align_center_horizontal"),
                  onTap: () {
                    el.x = math.max(0.0, (realWidth - el.w) / 2);
                    controller.refreshTemplate();
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildAlignActionButton(
                  icon: Remix.align_vertically,
                  label: AppHelper.translate("center_y"),
                  tooltip: AppHelper.translate("align_center_vertical"),
                  onTap: () {
                    double elemH = el.h > 0 ? el.h : (el.fontSize > 0 ? el.fontSize * 1.3 : 16.0);
                    el.y = math.max(0.0, (realHeight - elemH) / 2);
                    controller.refreshTemplate();
                  },
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _buildAlignActionButton(
                  icon: Remix.focus_2_line,
                  label: AppHelper.translate("center_x_y"),
                  tooltip: AppHelper.translate("center_exactly_on_card"),
                  onTap: () {
                    el.x = math.max(0.0, (realWidth - el.w) / 2);
                    double elemH = el.h > 0 ? el.h : (el.fontSize > 0 ? el.fontSize * 1.3 : 16.0);
                    el.y = math.max(0.0, (realHeight - elemH) / 2);
                    controller.refreshTemplate();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAlignActionButton({
    required IconData icon,
    required String label,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.06)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 13, color: Theme.of(context).primaryColor),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).primaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _editorPanel(IdCardElement? currentElement, List<String> elementOptions, double realWidth, double realHeight) {
    bool isImage = ['photo_element', 'school_logo_element'].contains(controller.selectedElement.value) || controller.selectedElement.value.startsWith('custom_image_');
    bool isQR = controller.selectedElement.value == 'qr_code_element';
    bool isText = !isImage && !isQR;

    return Container(
      color: Theme.of(context).cardColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppHelper.translate("data_and_design_settings"),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor, fontSize: 14),
                  ),
                  const SizedBox(height: 16),

                  Text(AppHelper.translate("card_category"), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 6),
                  Obx(() {
                    final currentCat = controller.targetCategory.value;
                    return Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(10),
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
                  const SizedBox(height: 16),

                  Text(AppHelper.translate("print_side_options"), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                  Row(
                    children: [
                      Obx(() => Checkbox(visualDensity: VisualDensity.compact, activeColor: Theme.of(context).primaryColor, value: controller.printFront.value, onChanged: (v) => controller.printFront.value = v!)),
                      Text(AppHelper.translate("front"), style: const TextStyle(fontSize: 11)),
                      const SizedBox(width: 12),
                      Obx(() => Checkbox(visualDensity: VisualDensity.compact, activeColor: Theme.of(context).primaryColor, value: controller.printBack.value, onChanged: (v) => controller.printBack.value = v!)),
                      Text(AppHelper.translate("back"), style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                  const SizedBox(height: 16),

                  Text(AppHelper.translate("paper_size"), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    value: controller.template.value!.paperSize,
                    icon: const Icon(EvaIcons.chevronDownOutline, size: 16),
                    decoration:
                        AppDecoration.customInputDecoration(
                          context,
                          bgColor: Theme.of(context).scaffoldBackgroundColor,
                          borderRadius: 8,
                        ).copyWith(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          isDense: true,
                        ),
                    style: AppDecoration.inputTextStyle(context)?.copyWith(fontWeight: FontWeight.w500, fontSize: 12),
                    items: [
                      DropdownMenuItem(value: 'A4', child: Text(AppHelper.translate("a4_size"))),
                      DropdownMenuItem(value: 'F4', child: Text(AppHelper.translate("f4_folio_size"))),
                      DropdownMenuItem(value: 'Legal', child: Text(AppHelper.translate("legal_size"))),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        controller.template.value!.paperSize = val;
                        controller.refreshTemplate();
                      }
                    },
                  ),
                  const SizedBox(height: 16),

                  Obx(() {
                    if (controller.targetCategory.value == 'student') {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(AppHelper.translate("class_data_source"), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                          const SizedBox(height: 6),
                          if (controller.availableClassroomsForPrint.isEmpty)
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, borderRadius: BorderRadius.circular(8)),
                              child: Text(AppHelper.translate("no_active_class"), style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic)),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, borderRadius: BorderRadius.circular(8)),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: controller.availableClassroomsForPrint.map((c) {
                                  final isSelected = controller.selectedClassIdsToPrint.contains(c.id);
                                  return FilterChip(
                                    showCheckmark: false,
                                    label: Text(
                                      c.name ?? AppHelper.translate("unknown"),
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface),
                                    ),
                                    selected: isSelected,
                                    selectedColor: Theme.of(context).primaryColor,
                                    backgroundColor: Theme.of(context).cardColor,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(6),
                                      side: BorderSide(color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).dividerColor.withOpacity(0.05)),
                                    ),
                                    onSelected: (bool selected) {
                                      controller.toggleClassroomSelection(c.id!, selected);
                                    },
                                  );
                                }).toList(),
                              ),
                            ),
                          if (controller.selectedClassIdsToPrint.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "${AppHelper.translate("selected_students")}: ${controller.selectedStudentIdsToPrint.length}/${controller.availableStudentsForPrint.length}",
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                                ),
                                DynamicButton(
                                  onTap: () => _showStudentSelectionDialog(),
                                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                                  hoverColor: Theme.of(context).scaffoldBackgroundColor,
                                  borderRadius: BorderRadius.circular(8),
                                  minimumSize: const Size(38, 35),
                                  builder: (isHovered) => Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(EvaIcons.peopleOutline, size: 14, color: Theme.of(context).primaryColor),
                                      const SizedBox(width: 4),
                                      Text(
                                        AppHelper.translate("choose_specific"),
                                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            if (controller.isFetchingStudents.value) ...[
                              const SizedBox(height: 6),
                              LinearProgressIndicator(color: Theme.of(context).primaryColor, backgroundColor: Theme.of(context).primaryColor.withOpacity(0.05)),
                            ],
                          ],
                        ],
                      );
                    } else {
                      String label = controller.targetCategory.value == 'teacher' ? AppHelper.translate("teacher") : AppHelper.translate("staff_tu");
                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).scaffoldBackgroundColor,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  "$label ${AppHelper.translate("selected")}:",
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                                ),
                                Text(
                                  "${controller.selectedStaffIdsToPrint.length} / ${controller.availableStaffForPrint.length}",
                                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            DynamicButton(
                              onTap: () => _showStaffSelectionDialog(label),
                              backgroundColor: Theme.of(context).cardColor,
                              hoverColor: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(8),
                              minimumSize: const Size(double.infinity, 38),
                              builder: (isHovered) => Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(EvaIcons.personOutline, size: 16, color: Theme.of(context).primaryColor),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${AppHelper.translate("choose_specific")} $label',
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor),
                                  ),
                                ],
                              ),
                            ),
                            if (controller.isFetchingStaff.value) ...[
                              const SizedBox(height: 8),
                              LinearProgressIndicator(color: Theme.of(context).primaryColor, backgroundColor: Theme.of(context).primaryColor.withOpacity(0.05)),
                            ],
                          ],
                        ),
                      );
                    }
                  }),

                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          key: Key(controller.activeLayout.backgroundUrl),
                          initialValue: controller.activeLayout.backgroundUrl,
                          style: AppDecoration.inputTextStyle(context)?.copyWith(fontSize: 11),
                          decoration:
                              AppDecoration.customInputDecoration(
                                context,
                                hintText: AppHelper.translate("background_url_optional"),
                                bgColor: Theme.of(context).scaffoldBackgroundColor,
                                borderRadius: 8,
                              ).copyWith(
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                              ),
                          onFieldSubmitted: (val) {
                            controller.activeLayout.backgroundUrl = val;
                            controller.refreshTemplate();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      DynamicButton(
                        onTap: controller.isUploadingBg.value ? null : _uploadBackground,
                        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                        hoverColor: Theme.of(context).scaffoldBackgroundColor,
                        borderRadius: BorderRadius.circular(8),
                        minimumSize: const Size(38, 38),
                        builder: (isHovered) => controller.isUploadingBg.value
                            ? const SizedBox(width: 14, height: 14, child: LoadingAnimationWidget())
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(EvaIcons.cloudUploadOutline, size: 14, color: Theme.of(context).primaryColor),
                                  const SizedBox(width: 4),
                                  Text(
                                    AppHelper.translate("upload"),
                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor),
                                  ),
                                ],
                              ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  Text(AppHelper.translate("edit_element_position"), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: elementOptions.contains(controller.selectedElement.value) ? controller.selectedElement.value : 'select_element_placeholder',
                          icon: const Icon(EvaIcons.chevronDownOutline, size: 16),
                          decoration:
                              AppDecoration.customInputDecoration(
                                context,
                                bgColor: Theme.of(context).scaffoldBackgroundColor,
                                borderRadius: 8,
                              ).copyWith(
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                isDense: true,
                              ),
                          style: AppDecoration.inputTextStyle(context)?.copyWith(fontWeight: FontWeight.w500, fontSize: 12),
                          items: elementOptions
                              .map(
                                (e) => DropdownMenuItem(
                                  value: e,
                                  child: Text(
                                    e == 'select_element_placeholder'
                                        ? AppHelper.translate("choose_element")
                                        : (e.startsWith('custom_label_') ? '${AppHelper.translate("custom_label")} ${e.split('_').last}' : (e.startsWith('custom_image_') ? '${AppHelper.translate("custom_image")} ${e.split('_').last}' : AppHelper.translate(e))),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (val) {
                            controller.selectedElement.value = val!;
                            controller.refreshTemplate();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      PopupMenuButton<String>(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor, borderRadius: BorderRadius.circular(8)),
                          child: Icon(EvaIcons.plus, size: 18, color: Theme.of(context).primaryColor),
                        ),
                        onSelected: (value) {
                          if (value == 'text') {
                            controller.activeLayout.customLabels.add(IdCardElement(label: AppHelper.translate("new_text"), x: 10, y: 10, w: 100, zIndex: 10));
                            controller.selectedElement.value = 'custom_label_${controller.activeLayout.customLabels.length}';
                            controller.refreshTemplate();
                          } else if (value == 'image') {
                            _addCustomImage();
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: 'text',
                            child: Text(AppHelper.translate("add_text"), style: const TextStyle(fontSize: 12)),
                          ),
                          PopupMenuItem(
                            value: 'image',
                            child: Text(AppHelper.translate("add_image_stamp"), style: const TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  if (currentElement == null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.04), borderRadius: BorderRadius.circular(8)),
                      child: Text(
                        AppHelper.translate("click_element_to_modify"),
                        style: TextStyle(fontSize: 11, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w500),
                      ),
                    ),
                  ] else ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(AppHelper.translate("show_on_card"), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500)),
                        Switch(
                          value: currentElement.isVisible,
                          activeColor: Theme.of(context).primaryColor,
                          onChanged: (val) {
                            currentElement.isVisible = val;
                            controller.refreshTemplate();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    if (currentElement.isVisible) ...[
                      _buildQuickAlignToolbar(currentElement, realWidth, realHeight),

                      if (controller.selectedElement.value.startsWith('custom_label_')) ...[
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                initialValue: currentElement.label,
                                style: AppDecoration.inputTextStyle(context)?.copyWith(fontWeight: FontWeight.w500, fontSize: 12),
                                maxLines: null,
                                minLines: 1,
                                keyboardType: TextInputType.multiline,
                                textInputAction: TextInputAction.newline,
                                decoration: AppDecoration.customInputDecoration(
                                  context,
                                  labelText: AppHelper.translate("text_content"),
                                  bgColor: Theme.of(context).scaffoldBackgroundColor,
                                  borderRadius: 8,
                                ).copyWith(isDense: true, contentPadding: const EdgeInsets.all(10)),
                                onChanged: (v) {
                                  currentElement!.label = v;
                                  controller.refreshTemplate();
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Padding(
                              padding: const EdgeInsets.only(top: 2.0),
                              child: IconButton(
                                icon: const Icon(EvaIcons.trash2Outline, color: Colors.redAccent, size: 18),
                                onPressed: () {
                                  int idx = int.tryParse(controller.selectedElement.value.replaceAll('custom_label_', '')) ?? 1;
                                  controller.activeLayout.customLabels.removeAt(idx - 1);
                                  controller.selectedElement.value = 'select_element_placeholder';
                                  controller.refreshTemplate();
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],

                      if (controller.selectedElement.value.startsWith('custom_image_')) ...[
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            icon: const Icon(EvaIcons.trash2Outline, color: Colors.redAccent, size: 14),
                            label: Text(AppHelper.translate("delete_image"), style: const TextStyle(color: Colors.redAccent, fontSize: 11)),
                            onPressed: () {
                              int idx = int.tryParse(controller.selectedElement.value.replaceAll('custom_image_', '')) ?? 1;
                              controller.activeLayout.customImages.removeAt(idx - 1);
                              controller.selectedElement.value = 'select_element_placeholder';
                              controller.refreshTemplate();
                            },
                          ),
                        ),
                      ],

                      ValueInputSlider(
                        label: AppHelper.translate("layer_z"),
                        value: currentElement.zIndex.toDouble(),
                        max: 20,
                        onChanged: (v) {
                          currentElement!.zIndex = v.toInt();
                          controller.refreshTemplate();
                        },
                      ),
                      ValueInputSlider(
                        label: AppHelper.translate("position_x"),
                        value: currentElement.x,
                        max: realWidth,
                        onChanged: (v) {
                          currentElement!.x = v;
                          controller.refreshTemplate();
                        },
                      ),
                      ValueInputSlider(
                        label: AppHelper.translate("position_y"),
                        value: currentElement.y,
                        max: realHeight,
                        onChanged: (v) {
                          currentElement!.y = v;
                          controller.refreshTemplate();
                        },
                      ),
                      ValueInputSlider(
                        label: AppHelper.translate("rotation"),
                        value: currentElement.rotation,
                        max: 360,
                        onChanged: (v) {
                          currentElement!.rotation = v;
                          controller.refreshTemplate();
                        },
                      ),
                      ValueInputSlider(
                        label: AppHelper.translate("width_w"),
                        value: currentElement.w,
                        max: 300,
                        onChanged: (v) {
                          currentElement!.w = v;
                          controller.refreshTemplate();
                        },
                      ),

                      if (isImage || isQR) ...[
                        ValueInputSlider(
                          label: AppHelper.translate("height_h"),
                          value: currentElement.h,
                          max: 300,
                          onChanged: (v) {
                            currentElement!.h = v;
                            controller.refreshTemplate();
                          },
                        ),
                      ],

                      if (isImage) ...[
                        ValueInputSlider(
                          label: AppHelper.translate("radius"),
                          value: currentElement.borderRadius,
                          max: 100,
                          onChanged: (v) {
                            currentElement!.borderRadius = v;
                            controller.refreshTemplate();
                          },
                        ),
                        ValueInputSlider(
                          label: AppHelper.translate("line_thickness"),
                          value: currentElement.borderWidth,
                          max: 20,
                          onChanged: (v) {
                            currentElement!.borderWidth = v;
                            controller.refreshTemplate();
                          },
                        ),
                        _colorInput(AppHelper.translate("line_color"), currentElement.borderColorHex, (val) {
                          currentElement!.borderColorHex = val;
                        }),
                      ],

                      if (isText) ...[
                        ValueInputSlider(
                          label: AppHelper.translate("font_size"),
                          value: currentElement.fontSize,
                          max: 50,
                          onChanged: (v) {
                            currentElement!.fontSize = v;
                            controller.refreshTemplate();
                          },
                        ),
                        _alignToggle(currentElement),
                        _fontStyleToggle(currentElement),
                        _colorInput(AppHelper.translate("text_color"), currentElement.colorHex, (val) {
                          currentElement!.colorHex = val;
                        }),
                      ],

                      if (isQR) ...[
                        _colorInput(AppHelper.translate("qr_color"), currentElement.colorHex, (val) {
                          currentElement!.colorHex = val;
                        }),
                      ],
                    ],
                  ],
                ],
              ),
            ),
          ),

          // --- BOTTOM ACTION BUTTONS ---
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            color: Theme.of(context).cardColor,
            child: Row(
              children: [
                Expanded(
                  child: DynamicButton(
                    onTap: () => controller.saveSettingsOnly(context),
                    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                    hoverColor: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(10),
                    minimumSize: const Size(38, 42),
                    builder: (isHovered) => Center(
                      child: Text(
                        AppHelper.translate("apply_setting"),
                        style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DynamicButton(
                    onTap: () => controller.saveTemplateAndPrintIdCards(context),
                    backgroundColor: Theme.of(context).primaryColor,
                    hoverColor: Theme.of(context).primaryColor,
                    borderRadius: BorderRadius.circular(10),
                    minimumSize: const Size(38, 42),
                    builder: (isHovered) => Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(EvaIcons.printerOutline, size: 16, color: Colors.white),
                        const SizedBox(width: 6),
                        Text(
                          AppHelper.translate("save_and_print"),
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryTabItem(String title, String categoryKey, String currentCat) {
    bool isSelected = currentCat == categoryKey;
    return Expanded(
      child: InkWell(
        onTap: () => controller.setTargetCategory(categoryKey),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? Theme.of(context).primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ),
      ),
    );
  }

  Widget _wrapSelectable(IdCardElement el, String elementName, Widget child, {bool isText = false}) {
    if (!el.isVisible) return const SizedBox.shrink();

    bool isSelected = controller.selectedElement.value == elementName;

    Widget content = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        controller.selectedElement.value = elementName;
        controller.refreshTemplate();
      },
      onPanUpdate: isSelected
          ? (details) {
              el.x = math.max(0.0, el.x + details.delta.dx);
              el.y = math.max(0.0, el.y + details.delta.dy);
              controller.refreshTemplate();
            }
          : null,
      child: Transform.rotate(
        angle: el.rotation * 3.14159 / 180,
        child: Container(
          width: math.max(0.0, el.w),
          height: isText ? null : math.max(0.0, el.h),
          alignment: isText ? _getAlignment(el.textAlign) : null,
          decoration: isSelected
              ? BoxDecoration(
                  border: Border.all(color: Theme.of(context).primaryColor, width: 1.0),
                  borderRadius: BorderRadius.circular(isText ? 0.0 : el.borderRadius),
                  color: Theme.of(context).primaryColor.withOpacity(0.04),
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
    IdCardLayoutModel layout = controller.activeLayout;

    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => controller.pageController.animateToPage(0, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(color: controller.activeSide.value == 'front' ? Theme.of(context).primaryColor : Colors.transparent, borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            AppHelper.translate("front"),
                            style: TextStyle(color: controller.activeSide.value == 'front' ? Colors.white : Theme.of(context).disabledColor, fontWeight: FontWeight.w500, fontSize: 11),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => controller.pageController.animateToPage(1, duration: const Duration(milliseconds: 300), curve: Curves.easeInOut),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(color: controller.activeSide.value == 'back' ? Theme.of(context).primaryColor : Colors.transparent, borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            AppHelper.translate("back"),
                            style: TextStyle(color: controller.activeSide.value == 'back' ? Colors.white : Theme.of(context).disabledColor, fontWeight: FontWeight.w500, fontSize: 11),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(8)),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => controller.switchOrientation('vertical'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(color: isVert ? Theme.of(context).primaryColor : Colors.transparent, borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            AppHelper.translate("vert"),
                            style: TextStyle(color: isVert ? Colors.white : Theme.of(context).disabledColor, fontWeight: FontWeight.w500, fontSize: 11),
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => controller.switchOrientation('horizontal'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(color: !isVert ? Theme.of(context).primaryColor : Colors.transparent, borderRadius: BorderRadius.circular(8)),
                          child: Text(
                            AppHelper.translate("horz"),
                            style: TextStyle(color: !isVert ? Colors.white : Theme.of(context).disabledColor, fontWeight: FontWeight.w500, fontSize: 11),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24),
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
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade300, width: 0.5),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 25, offset: const Offset(0, 10))],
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
        ],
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
        Container(
          decoration: BoxDecoration(border: Border.all(color: Colors.black45, width: 0.5)),
          child: FittedBox(
            fit: BoxFit.fill,
            child: Icon(Icons.qr_code_2, color: _parseColor(layout.qrCode.colorHex)),
          ),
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
            style: TextStyle(fontWeight: el.isBold ? FontWeight.w600 : FontWeight.normal, fontStyle: el.isItalic ? FontStyle.italic : FontStyle.normal, fontSize: el.fontSize, color: _parseColor(el.colorHex)),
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
            style: TextStyle(fontWeight: el.isBold ? FontWeight.w600 : FontWeight.normal, fontStyle: el.isItalic ? FontStyle.italic : FontStyle.normal, fontSize: el.fontSize, color: _parseColor(el.colorHex)),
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
              errorBuilder: (_, __, ___) => Center(child: Text(AppHelper.translate("err"), style: const TextStyle(fontSize: 8))),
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
            errorBuilder: (_, __, ___) => Center(child: Text(AppHelper.translate("bg_err"), style: const TextStyle(fontSize: 8))),
          ),
        ),
      );
    }

    stackChildren.addAll(renderLayers.map((e) => e['w'] as Widget));

    return Stack(children: stackChildren);
  }
}
