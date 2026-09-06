import 'dart:io';
import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:flutter_date_range_picker/flutter_date_range_picker.dart' as drp;
import 'package:signature/signature.dart';
import 'package:image_picker/image_picker.dart';

import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/permission/student_permission_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';

import '../controllers/student_permission_controller.dart';

import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';

class StudentPermissionScreen extends StatefulWidget {
  const StudentPermissionScreen({super.key});

  @override
  State<StudentPermissionScreen> createState() => _StudentPermissionScreenState();
}

class _StudentPermissionScreenState extends State<StudentPermissionScreen> {
  late StudentPermissionController controller;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  final RxBool _isSearchExpanded = false.obs;
  final ValueNotifier<bool> _isFabVisible = ValueNotifier(true);

  // --- FUTURISTIC SOFT PASTEL PALETTE ---
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _colorPresent = const Color(0xFF2DD4BF);
  final Color _colorPerm = const Color(0xFF818CF8);
  final Color _colorSick = const Color(0xFFFBBF24);
  final Color _colorDispens = const Color(0xFF2DD4BF);
  final Color _dangerSoft = const Color(0xFFE56A63);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => _isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF4F7FC);
  Color get _borderColor => Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textPrimary => Theme.of(context).colorScheme.onSurface;
  Color get _textSecondary => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    controller = Get.put(StudentPermissionController(context: context));
    _searchTextController = TextEditingController(text: controller.searchQuery.value);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    _isFabVisible.dispose();
    Get.delete<StudentPermissionController>();
    super.dispose();
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 400), () {
      controller.searchQuery.value = text;
      controller.updateDisplayItems();
    });
  }

  void _showImagePicker(BuildContext context) {
    AppModal.show(
      context: context,
      alignment: Alignment.bottomCenter,
      builder: (ctx) => ImagePickerSheet(
        cameraTap: () async {
          Navigator.pop(ctx);
          var getImage = await StorageService.getImage(source: ImageSource.camera, context: context, disableCrop: true);
          if (getImage != null) controller.attachmentFile.value = getImage;
        },
        galleryTap: () async {
          Navigator.pop(ctx);
          var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context, disableCrop: true);
          if (getImage != null) controller.attachmentFile.value = getImage;
        },
      ),
    );
  }

  void _showDetailBottomSheet(StudentPermissionModel permission) {
    Color catColor = _colorPerm;
    String catText = 'Izin';
    IconData catIcon = Remix.file_paper_2_line;
    if (permission.permissionType == 'sick') {
      catColor = _colorSick;
      catText = 'Sakit';
      catIcon = Remix.capsule_line;
    } else if (permission.permissionType == 'dispensation') {
      catColor = _colorDispens;
      catText = 'Dispensasi';
      catIcon = Remix.medal_line;
    } else if (permission.permissionType == 'suspension') {
      catColor = _dangerSoft;
      catText = 'Skorsing';
      catIcon = Remix.forbid_2_line;
    } else if (permission.permissionType == 'other') {
      catColor = Colors.grey;
      catText = 'Lainnya';
      catIcon = Remix.more_2_line;
    }

    Color statColor = _colorPerm;
    String statText = 'Izin';
    IconData statIcon = Remix.file_paper_2_line;
    if (permission.attendanceStatus == 'present') {
      statColor = _colorPresent;
      statText = 'Hadir';
      statIcon = Remix.check_line;
    } else if (permission.attendanceStatus == 'sick') {
      statColor = _colorSick;
      statText = 'Sakit';
      statIcon = Remix.capsule_line;
    } else if (permission.attendanceStatus == 'absent') {
      statColor = _dangerSoft;
      statText = 'Alpa';
      statIcon = Remix.close_line;
    }

    String dateText = DateFormat('dd MMM yyyy').format(permission.startDate.toDate());
    if (permission.startDate.toDate().day != permission.endDate.toDate().day) {
      dateText = "${DateFormat('dd MMM').format(permission.startDate.toDate())} - ${DateFormat('dd MMM yyyy').format(permission.endDate.toDate())}";
    }

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).padding.bottom + 24),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 48,
                height: 5,
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
              ),
            ),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppHelper.translate("permission_detail"),
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: _textPrimary),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(color: _scaffoldBg, borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    children: [
                      Icon(Remix.calendar_event_line, size: 14, color: _textSecondary),
                      const SizedBox(width: 6),
                      Text(
                        dateText,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            Expanded(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _scaffoldBg,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _borderColor),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 50,
                            height: 50,
                            decoration: BoxDecoration(
                              color: _primarySoft.withOpacity(0.15),
                              shape: BoxShape.circle,
                            ),
                            child: Center(
                              child: Text(
                                permission.studentName[0].toUpperCase(),
                                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20, color: _primarySoft),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  permission.studentName,
                                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: _textPrimary),
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Icon(Remix.building_4_line, size: 12, color: _textSecondary),
                                    const SizedBox(width: 4),
                                    Text(
                                      permission.className,
                                      style: TextStyle(color: _textSecondary, fontSize: 12, fontWeight: FontWeight.w500),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _buildMicroBadge(catText, catColor, catIcon),
                        _buildMicroBadge("Status: $statText", statColor, statIcon),
                      ],
                    ),
                    const SizedBox(height: 24),

                    Text(
                      AppHelper.translate("reason_and_description"),
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _textSecondary),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: _primarySoft.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Text(
                        permission.reason.isNotEmpty ? permission.reason : "-",
                        style: TextStyle(fontSize: 13, color: _textPrimary, height: 1.5, fontWeight: FontWeight.w500),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Icon(Remix.user_star_line, size: 14, color: _textSecondary),
                        const SizedBox(width: 6),
                        Text(
                          "Penerbit: ${permission.issuerName}",
                          style: TextStyle(color: _textSecondary, fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ],
                    ),

                    const SizedBox(height: 32),

                    if (permission.attachment != null && permission.attachment!.isNotEmpty) ...[
                      Text(
                        AppHelper.translate("letter_attachment"),
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _textSecondary),
                      ),
                      const SizedBox(height: 10),
                      PhotoViewerImage(
                        imageUrl: permission.attachment!,
                        borderRadius: 16,
                      ),
                      const SizedBox(height: 24),
                    ],

                    if (permission.signature != null && permission.signature!.isNotEmpty) ...[
                      Text(
                        AppHelper.translate("signature_label"),
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: _textSecondary),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _scaffoldBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _borderColor),
                        ),
                        child: PhotoViewerImage(
                          imageUrl: permission.signature!,
                          borderRadius: 12,
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPermissionBottomSheet({StudentPermissionModel? permission}) async {
    controller.resetForm();
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);

    if (permission != null) {
      controller.editingId.value = permission.id;
      controller.selectedDateRange.value = drp.DateRange(permission.startDate.toDate(), permission.endDate.toDate());
      controller.permissionType.value = permission.permissionType;
      controller.attendanceStatus.value = permission.attendanceStatus;
      controller.notesController.text = permission.reason;

      controller.attachmentUrl.value = permission.attachment;
      controller.signatureUrl.value = permission.signature;

      controller.selectedClass.value = controller.availableClasses.firstWhereOrNull((c) => c.id == permission.classroomId);
      if (controller.selectedClass.value != null) {
        await controller.onClassChanged(controller.selectedClass.value);
        controller.selectedStudent.value = controller.availableStudents.firstWhereOrNull((s) => s.userId == permission.studentId);
      }
    }

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: BoxConstraints(maxWidth: isDesktop ? 600 : double.infinity),
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).viewInsets.bottom + 24),
        decoration: BoxDecoration(
          color: _cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(color: Theme.of(context).dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(4)),
              ),
            ),
            Text(
              permission == null ? "Tambah Perijinan Baru" : AppHelper.translate("edit_student_permission"),
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: _textPrimary),
            ),
            const SizedBox(height: 20),

            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      AppHelper.translate("permission_date_range"),
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _textPrimary),
                    ),
                    const SizedBox(height: 10),
                    InkWell(
                      onTap: () => _pickDateRange(context),
                      borderRadius: BorderRadius.circular(12),
                      child: Obx(
                        () => Container(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          decoration: BoxDecoration(
                            color: _scaffoldBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: _borderColor),
                          ),
                          child: Row(
                            children: [
                              Icon(Remix.calendar_event_line, color: _primarySoft, size: 18),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _formatDateRange(),
                                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: _textPrimary),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Icon(Remix.arrow_down_s_line, color: _textSecondary, size: 16),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    Obx(() {
                      bool isEditing = controller.editingId.value != null;
                      return IgnorePointer(
                        ignoring: isEditing,
                        child: Opacity(
                          opacity: isEditing ? 0.6 : 1.0,
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppHelper.translate("class_label"),
                                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _textPrimary),
                                    ),
                                    const SizedBox(height: 8),
                                    if (controller.isLoadingClasses.value)
                                      const SizedBox(height: 38, child: LoadingAnimationWidget())
                                    else
                                      Container(
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: _scaffoldBg,
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: _borderColor),
                                        ),
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<ClassroomModel>(
                                            isExpanded: true,
                                            dropdownColor: _cardBg,
                                            borderRadius: BorderRadius.circular(12),
                                            padding: const EdgeInsets.symmetric(horizontal: 14),
                                            hint: Text(AppHelper.translate("choose_label"), style: TextStyle(fontSize: 12, color: _textSecondary)),
                                            value: controller.selectedClass.value,
                                            items: controller.availableClasses.map((cls) {
                                              return DropdownMenuItem(
                                                value: cls,
                                                child: Text(
                                                  cls.name ?? '-',
                                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textPrimary),
                                                ),
                                              );
                                            }).toList(),
                                            onChanged: controller.onClassChanged,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      AppHelper.translate("student_id"),
                                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _textPrimary),
                                    ),
                                    const SizedBox(height: 8),
                                    if (controller.isLoadingStudents.value)
                                      const SizedBox(height: 38, child: LoadingAnimationWidget())
                                    else
                                      Container(
                                        height: 42,
                                        decoration: BoxDecoration(
                                          color: _scaffoldBg,
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(color: _borderColor),
                                        ),
                                        child: DropdownButtonHideUnderline(
                                          child: DropdownButton<StudentAdmissionModel>(
                                            isExpanded: true,
                                            dropdownColor: _cardBg,
                                            borderRadius: BorderRadius.circular(12),
                                            padding: const EdgeInsets.symmetric(horizontal: 14),
                                            hint: Text(AppHelper.translate("choose_label"), style: TextStyle(fontSize: 12, color: _textSecondary)),
                                            value: controller.selectedStudent.value,
                                            items: controller.availableStudents.map((std) {
                                              return DropdownMenuItem(
                                                value: std,
                                                child: Text(
                                                  std.name ?? '-',
                                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textPrimary),
                                                ),
                                              );
                                            }).toList(),
                                            onChanged: (val) {
                                              controller.errorMessage.value = '';
                                              controller.selectedStudent.value = val;
                                            },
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
                    }),
                    const SizedBox(height: 16),

                    Text(
                      AppHelper.translate("category_label"),
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _textPrimary),
                    ),
                    const SizedBox(height: 8),
                    Obx(
                      () => Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildCategoryOption('sick', 'Sakit', Remix.capsule_line, _colorSick),
                          _buildCategoryOption('permission', 'Izin', Remix.file_paper_2_line, _colorPerm),
                          _buildCategoryOption('dispensation', 'Dispensasi', Remix.medal_line, _colorDispens),
                          _buildCategoryOption('suspension', 'Skorsing', Remix.forbid_2_line, _dangerSoft),
                          _buildCategoryOption('other', 'Lainnya', Remix.more_2_line, Colors.grey),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    Text(
                      AppHelper.translate("attendance_status"),
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _textPrimary),
                    ),
                    const SizedBox(height: 8),
                    Obx(
                      () => Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _buildStatusOption('present', 'Hadir', Remix.check_line, _colorPresent),
                          _buildStatusOption('permission', 'Izin', Remix.file_paper_2_line, _colorPerm),
                          _buildStatusOption('sick', 'Sakit', Remix.capsule_line, _colorSick),
                          _buildStatusOption('absent', 'Alpa', Remix.close_line, _dangerSoft),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    Text(
                      AppHelper.translate("reason_and_description"),
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _textPrimary),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: controller.notesController,
                      maxLines: 3,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: _textPrimary),
                      onChanged: (_) => controller.errorMessage.value = '',
                      decoration: InputDecoration(
                        hintText: "Tuliskan alasan / detail surat...",
                        hintStyle: TextStyle(fontSize: 11, color: _textSecondary.withOpacity(0.5)),
                        filled: true,
                        fillColor: _scaffoldBg,
                        contentPadding: const EdgeInsets.all(14),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: _borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: _borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: _primarySoft.withOpacity(0.5)),
                        ),
                      ),
                    ),

                    const SizedBox(height: 16),

                    // --- ATTACHMENT UPLOAD/VIEW ---
                    Obx(() {
                      final attUrl = controller.attachmentUrl.value;
                      final attFile = controller.attachmentFile.value;

                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate("attachment_photo_letter_optional"),
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _textPrimary),
                          ),
                          const SizedBox(height: 8),

                          if (attFile != null) ...[
                            Container(
                              decoration: BoxDecoration(
                                color: _scaffoldBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: _borderColor),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: kIsWeb ? Image.network(attFile.path, height: 150, width: double.infinity, fit: BoxFit.cover) : Image.file(File(attFile.path), height: 150, width: double.infinity, fit: BoxFit.cover),
                              ),
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: () {
                                controller.attachmentFile.value = null;
                              },
                              child: Text(
                                AppHelper.translate("cancel_select_attachment"),
                                style: TextStyle(fontSize: 11, color: _dangerSoft, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ] else if (attUrl != null && attUrl.isNotEmpty) ...[
                            PhotoViewerImage(
                              imageUrl: attUrl,
                              borderRadius: 12,
                            ),
                            const SizedBox(height: 8),
                            InkWell(
                              onTap: () {
                                controller.attachmentUrl.value = null;
                                controller.attachmentFile.value = null;
                              },
                              child: Text(
                                AppHelper.translate("delete_replace_attachment"),
                                style: TextStyle(fontSize: 11, color: _dangerSoft, fontWeight: FontWeight.w600),
                              ),
                            ),
                          ] else ...[
                            InkWell(
                              onTap: () => _showImagePicker(context),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: _scaffoldBg,
                                  border: Border.all(color: _borderColor),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Remix.image_add_line, size: 18, color: _textSecondary),
                                    const SizedBox(width: 8),
                                    Text(AppHelper.translate("choose_photo"), style: TextStyle(color: _textSecondary, fontSize: 12)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      );
                    }),

                    const SizedBox(height: 16),

                    // --- SIGNATURE CANVAS/VIEW ---
                    Obx(() {
                      final sigUrl = controller.signatureUrl.value;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                AppHelper.translate("signature_optional"),
                                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _textPrimary),
                              ),
                              if (sigUrl != null && sigUrl.isNotEmpty)
                                InkWell(
                                  onTap: () {
                                    controller.signatureUrl.value = null;
                                    controller.signatureController.clear();
                                  },
                                  child: Text(
                                    AppHelper.translate("recreate_signature"),
                                    style: TextStyle(fontSize: 11, color: _dangerSoft, fontWeight: FontWeight.w600),
                                  ),
                                )
                              else
                                InkWell(
                                  onTap: () => controller.signatureController.clear(),
                                  child: Text(
                                    AppHelper.translate("clear_strokes"),
                                    style: TextStyle(fontSize: 11, color: _dangerSoft, fontWeight: FontWeight.w600),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          if (sigUrl != null && sigUrl.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: _scaffoldBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: _borderColor),
                              ),
                              child: PhotoViewerImage(
                                imageUrl: sigUrl,
                                borderRadius: 8,
                              ),
                            )
                          else
                            Container(
                              decoration: BoxDecoration(
                                color: _scaffoldBg,
                                border: Border.all(color: _borderColor),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Signature(
                                  controller: controller.signatureController,
                                  height: 150,
                                  backgroundColor: _scaffoldBg,
                                ),
                              ),
                            ),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),

            Obx(() {
              if (controller.errorMessage.value.isNotEmpty) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: _dangerSoft.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _dangerSoft.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Remix.error_warning_fill, color: _dangerSoft, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          controller.errorMessage.value,
                          style: TextStyle(color: _dangerSoft, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                );
              }
              return const SizedBox.shrink();
            }),

            Obx(() {
              if (controller.isSubmitting.value) {
                return const Center(child: LoadingAnimationWidget());
              }
              return SizedBox(
                width: double.infinity,
                child: DynamicButton(
                  onTap: () => controller.submitPermission(ctx),
                  backgroundColor: _primarySoft,
                  borderRadius: BorderRadius.circular(12),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  builder: (_) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Remix.save_3_line, color: Colors.white, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        permission == null ? "Simpan Perijinan" : "Update Perijinan",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final initial = controller.selectedDateRange.value ?? drp.DateRange(DateTime.now(), DateTime.now());

    final picked = await drp.showDateRangePickerModalDialog(
      context: context,
      builder: (context, onDateRangeChanged) => drp.DateRangePickerWidget(
        doubleMonth: ResponsiveBuilder.isDesktop(context),
        initialDateRange: initial,
        minDate: DateTime(2020),
        maxDate: DateTime.now().add(const Duration(days: 365)),
        onDateRangeChanged: (newRange) {
          if (newRange != null) onDateRangeChanged(newRange);
        },
      ),
    );

    if (picked != null) {
      controller.changeDateRange(picked);
    }
  }

  String _formatDateRange() {
    final range = controller.selectedDateRange.value;
    if (range == null) return "Pilih Tanggal";

    if (range.start.isAtSameMomentAs(range.end) || (range.start.day == range.end.day && range.start.month == range.end.month)) {
      return DateFormat('dd MMM yyyy', 'id_ID').format(range.start);
    }

    return "${DateFormat('dd MMM', 'id_ID').format(range.start)} - ${DateFormat('dd MMM yyyy', 'id_ID').format(range.end)}";
  }

  Widget _buildCategoryOption(String value, String label, IconData icon, Color color) {
    final isSelected = controller.permissionType.value == value;

    return GestureDetector(
      onTap: () {
        controller.permissionType.value = value;
        controller.errorMessage.value = '';

        if (value == 'sick')
          controller.attendanceStatus.value = 'sick';
        else if (value == 'permission')
          controller.attendanceStatus.value = 'permission';
        else if (value == 'dispensation')
          controller.attendanceStatus.value = 'permission';
        else if (value == 'suspension')
          controller.attendanceStatus.value = 'absent';
        else if (value == 'other')
          controller.attendanceStatus.value = 'permission';
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.12) : _scaffoldBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isSelected ? color.withOpacity(0.5) : _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isSelected ? color : _textSecondary),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(fontSize: 11, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600, color: isSelected ? color : _textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusOption(String value, String label, IconData icon, Color color) {
    final isSelected = controller.attendanceStatus.value == value;

    return GestureDetector(
      onTap: () {
        controller.attendanceStatus.value = value;
        controller.errorMessage.value = '';
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.12) : _scaffoldBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isSelected ? color.withOpacity(0.5) : _borderColor),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: isSelected ? color : _textSecondary),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(fontSize: 11, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600, color: isSelected ? color : _textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // WIDGET UTAMA (LIST SCREEN)
  // ==========================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: isMobile && controller.canManagePermission
          ? ValueListenableBuilder<bool>(
              valueListenable: _isFabVisible,
              builder: (context, isVisible, child) {
                return AnimatedSlide(
                  offset: isVisible ? Offset.zero : const Offset(0, 2.5),
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 20.0),
                    child: FloatingActionButton(
                      mini: true,
                      onPressed: () => _showPermissionBottomSheet(),
                      backgroundColor: theme.colorScheme.primary,
                      foregroundColor: Colors.white,
                      elevation: 4,
                      child: const Icon(EvaIcons.plus, size: 18),
                    ),
                  ),
                );
              },
            )
          : null,
      body: Obx(() {
        final filteredList = controller.displayPermissions;

        return Container(
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: isMobile ? [] : [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, -2))],
          ),
          child: ClipRRect(
            borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
            child: Container(
              color: theme.cardColor,
              child: Column(
                children: [
                  Expanded(
                    child: NotificationListener<UserScrollNotification>(
                      onNotification: (notification) {
                        if (notification.direction == ScrollDirection.reverse) {
                          if (_isFabVisible.value) _isFabVisible.value = false;
                        } else if (notification.direction == ScrollDirection.forward) {
                          if (!_isFabVisible.value) _isFabVisible.value = true;
                        }
                        return false;
                      },
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 16, isMobile ? 16 : 24, 20),
                              child: isMobile ? _buildMobileHeader() : _buildDesktopHeader(),
                            ),
                          ),
                          if (!isMobile)
                            SliverPersistentHeader(
                              pinned: true,
                              delegate: _StickyTableHeaderDelegate(
                                height: 44.0,
                                child: _buildTableHeader(),
                              ),
                            ),
                          if (controller.isLoading.value)
                            const SliverToBoxAdapter(
                              child: Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget()),
                            )
                          else if (filteredList.isEmpty)
                            SliverToBoxAdapter(child: _buildEmptyState())
                          else
                            SliverList(
                              delegate: SliverChildBuilderDelegate(
                                (context, index) {
                                  return isMobile ? _buildMobileRow(filteredList[index], index == filteredList.length - 1) : _buildDesktopTableRow(filteredList[index]);
                                },
                                childCount: filteredList.length,
                              ),
                            ),
                          if (isMobile) SliverToBoxAdapter(child: SizedBox(height: MediaQuery.of(context).padding.bottom + 60)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildDesktopHeader() {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("student_permission_list"),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 4),
              Text(AppHelper.translate("manage_add_student_permissions_flexible"), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
            ],
          ),
        ),
        const SizedBox(width: 24),
        _buildDesktopSearchAndActions(),
      ],
    );
  }

  Widget _buildMobileHeader() {
    final theme = Theme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;

    return SizedBox(
      height: 42,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      AppHelper.translate("student_permission"),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                    ),
                    const SizedBox(height: 2),
                    Text(AppHelper.translate("manage_student_permissions"), style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                  ],
                ),
              ),
              Row(
                children: [
                  _buildHeaderCircleIconButton(
                    icon: EvaIcons.searchOutline,
                    isActive: controller.searchQuery.value.isNotEmpty,
                    onTap: () => _isSearchExpanded.value = true,
                  ),
                ],
              ),
            ],
          ),

          Obx(() {
            final isExpanded = _isSearchExpanded.value;
            return AnimatedPositioned(
              duration: const Duration(milliseconds: 350),
              curve: Curves.fastOutSlowIn,
              top: 0,
              bottom: 0,
              left: isExpanded ? 0 : screenWidth,
              right: isExpanded ? 0 : -screenWidth,
              child: Container(
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.primaryColor.withOpacity(0.3)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(EvaIcons.searchOutline, size: 16, color: theme.primaryColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: IgnorePointer(
                        ignoring: !isExpanded,
                        child: TextField(
                          controller: _searchTextController,
                          onChanged: _onSearchTextChanged,
                          decoration: InputDecoration(
                            hintText: AppHelper.translate("search_name_class"),
                            border: InputBorder.none,
                            isDense: true,
                            hintStyle: TextStyle(fontSize: 12, color: theme.disabledColor),
                          ),
                          style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
                        ),
                      ),
                    ),
                    if (_searchTextController.text.isNotEmpty)
                      InkWell(
                        onTap: () {
                          _searchTextController.clear();
                          controller.searchQuery.value = '';
                          controller.updateDisplayItems();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: Icon(EvaIcons.closeCircle, size: 16, color: theme.disabledColor),
                        ),
                      ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        _isSearchExpanded.value = false;
                        FocusScope.of(context).unfocus();
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: Text(
                          AppHelper.translate("cancel_id"),
                          style: TextStyle(color: theme.primaryColor, fontWeight: FontWeight.w600, fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildHeaderCircleIconButton({required IconData icon, required bool isActive, required VoidCallback onTap}) {
    final theme = Theme.of(context);
    final finalColor = theme.colorScheme.onSurface;

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        IconButton(
          onPressed: onTap,
          icon: Icon(icon, color: finalColor, size: 22),
          splashRadius: 20,
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints(),
        ),
        if (isActive)
          Positioned(
            top: 4,
            right: 4,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: Colors.redAccent,
                shape: BoxShape.circle,
                border: Border.all(color: theme.scaffoldBackgroundColor, width: 1.5),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildDesktopSearchAndActions() {
    final theme = Theme.of(context);

    return Row(
      children: [
        SizedBox(
          height: 38,
          width: 200,
          child: TextField(
            controller: _searchTextController,
            onChanged: _onSearchTextChanged,
            decoration: AppDecoration.customInputDecoration(
              context,
              prefixIcon: Icon(EvaIcons.searchOutline, size: 16, color: theme.disabledColor),
              suffixIcon: (_searchTextController.text.isNotEmpty)
                  ? InkWell(
                      onTap: () {
                        _searchTextController.clear();
                        controller.searchQuery.value = '';
                        controller.updateDisplayItems();
                      },
                      child: Icon(EvaIcons.closeCircle, size: 14, color: theme.disabledColor),
                    )
                  : null,
              hintText: AppHelper.translate("search_name_class"),
            ),
            style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 12),
          ),
        ),

        if (controller.canManagePermission) ...[
          const SizedBox(width: 10),
          DynamicButton(
            onTap: () => _showPermissionBottomSheet(),
            builder: (isHovered) => Row(
              spacing: 6,
              children: [
                Icon(EvaIcons.plus, size: 16),
                Text(AppHelper.translate("add_permission"), style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12)),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildTableHeader() {
    final theme = Theme.of(context);
    return ClipRect(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(
          color: theme.primaryColor,
          border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.06))),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Padding(padding: const EdgeInsets.only(right: 16.0), child: _tableCellHeader(AppHelper.translate("student_data_caps"))),
            ),
            Expanded(
              flex: 1,
              child: Padding(padding: const EdgeInsets.only(right: 16.0), child: _tableCellHeader("KATEGORI")),
            ),
            Expanded(
              flex: 1,
              child: Padding(padding: const EdgeInsets.only(right: 16.0), child: _tableCellHeader("STATUS")),
            ),
            Expanded(
              flex: 3,
              child: Padding(padding: const EdgeInsets.only(right: 16.0), child: _tableCellHeader("KETERANGAN")),
            ),
            Expanded(
              flex: 2,
              child: Padding(padding: const EdgeInsets.only(right: 16.0), child: _tableCellHeader("TANGGAL")),
            ),
            SizedBox(
              width: 80,
              child: Align(alignment: Alignment.centerRight, child: _tableCellHeader("AKSI")),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tableCellHeader(String text) {
    return Text(
      text,
      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Colors.white, letterSpacing: 0.5),
    );
  }

  Widget _buildDesktopTableRow(StudentPermissionModel permission) {
    final theme = Theme.of(context);
    final onSurface = theme.colorScheme.onSurface;

    Color catColor;
    String catText;
    IconData catIcon;
    switch (permission.permissionType) {
      case 'sick':
        catColor = _colorSick;
        catText = 'Sakit';
        catIcon = Remix.capsule_line;
        break;
      case 'dispensation':
        catColor = _colorDispens;
        catText = 'Dispensasi';
        catIcon = Remix.medal_line;
        break;
      case 'suspension':
        catColor = _dangerSoft;
        catText = 'Skorsing';
        catIcon = Remix.forbid_2_line;
        break;
      case 'other':
        catColor = Colors.grey;
        catText = 'Lainnya';
        catIcon = Remix.more_2_line;
        break;
      default:
        catColor = _colorPerm;
        catText = 'Izin';
        catIcon = Remix.file_paper_2_line;
        break;
    }

    Color statColor;
    String statText;
    IconData statIcon;
    switch (permission.attendanceStatus) {
      case 'present':
        statColor = _colorPresent;
        statText = 'Hadir';
        statIcon = Remix.check_line;
        break;
      case 'sick':
        statColor = _colorSick;
        statText = 'Sakit';
        statIcon = Remix.capsule_line;
        break;
      case 'absent':
        statColor = _dangerSoft;
        statText = 'Alpa';
        statIcon = Remix.close_line;
        break;
      default:
        statColor = _colorPerm;
        statText = 'Izin';
        statIcon = Remix.file_paper_2_line;
        break;
    }

    String dateText = DateFormat('dd MMM yyyy').format(permission.startDate.toDate());
    if (permission.startDate.toDate().day != permission.endDate.toDate().day) {
      dateText = "${DateFormat('dd MMM').format(permission.startDate.toDate())} - \n${DateFormat('dd MMM yyyy').format(permission.endDate.toDate())}";
    }

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.dividerColor.withOpacity(0.04))),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          hoverColor: theme.scaffoldBackgroundColor.withOpacity(0.4),
          onTap: () => _showDetailBottomSheet(permission),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16.0),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(color: theme.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                          child: Center(
                            child: Text(
                              permission.studentName[0].toUpperCase(),
                              style: TextStyle(fontWeight: FontWeight.bold, color: theme.primaryColor),
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                permission.studentName,
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: onSurface.withOpacity(0.9)),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                permission.className,
                                style: TextStyle(fontSize: 11, color: theme.disabledColor, fontWeight: FontWeight.w500),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16.0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _buildMicroBadge(catText, catColor, catIcon),
                    ),
                  ),
                ),
                Expanded(
                  flex: 1,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16.0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: _buildMicroBadge(statText, statColor, statIcon),
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16.0),
                    child: Text(
                      permission.reason.isEmpty ? "-" : permission.reason,
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: onSurface.withOpacity(0.8)),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 16.0),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Remix.calendar_event_line, size: 14, color: theme.disabledColor),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(dateText, style: TextStyle(color: theme.disabledColor, fontSize: 12)),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: 80,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (controller.canManagePermission) ...[
                        _buildActionButton(
                          icon: EvaIcons.editOutline,
                          color: Colors.orange,
                          tooltip: "Edit",
                          onTap: () => _showPermissionBottomSheet(permission: permission),
                        ),
                        const SizedBox(width: 6),
                        _buildActionButton(icon: EvaIcons.trashOutline, color: Colors.redAccent, tooltip: AppHelper.translate("delete_id"), onTap: () => _showDeleteDialog(permission)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMobileRow(StudentPermissionModel permission, bool isLastItem) {
    final theme = Theme.of(context);

    Color catColor;
    String catText;
    IconData catIcon;
    switch (permission.permissionType) {
      case 'sick':
        catColor = _colorSick;
        catText = 'Sakit';
        catIcon = Remix.capsule_line;
        break;
      case 'dispensation':
        catColor = _colorDispens;
        catText = 'Dispensasi';
        catIcon = Remix.medal_line;
        break;
      case 'suspension':
        catColor = _dangerSoft;
        catText = 'Skorsing';
        catIcon = Remix.forbid_2_line;
        break;
      case 'other':
        catColor = Colors.grey;
        catText = 'Lainnya';
        catIcon = Remix.more_2_line;
        break;
      default:
        catColor = _colorPerm;
        catText = 'Izin';
        catIcon = Remix.file_paper_2_line;
        break;
    }

    Color statColor;
    String statText;
    IconData statIcon;
    switch (permission.attendanceStatus) {
      case 'present':
        statColor = _colorPresent;
        statText = 'Hadir';
        statIcon = Remix.check_line;
        break;
      case 'sick':
        statColor = _colorSick;
        statText = 'Sakit';
        statIcon = Remix.capsule_line;
        break;
      case 'absent':
        statColor = _dangerSoft;
        statText = 'Alpa';
        statIcon = Remix.close_line;
        break;
      default:
        statColor = _colorPerm;
        statText = 'Izin';
        statIcon = Remix.file_paper_2_line;
        break;
    }

    String dateText = DateFormat('dd MMM yyyy').format(permission.startDate.toDate());
    if (permission.startDate.toDate().day != permission.endDate.toDate().day) {
      dateText = "${DateFormat('dd MMM').format(permission.startDate.toDate())} - ${DateFormat('dd MMM yyyy').format(permission.endDate.toDate())}";
    }

    return InkWell(
      onTap: () => _showDetailBottomSheet(permission),
      child: Container(
        margin: EdgeInsets.only(left: 16, right: 16, bottom: isLastItem ? 0 : 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: theme.primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                  child: Center(
                    child: Text(
                      permission.studentName[0].toUpperCase(),
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: theme.primaryColor),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        permission.studentName,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface.withOpacity(0.9)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(permission.className, style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                if (controller.canManagePermission)
                  PopupMenuButton<String>(
                    icon: Icon(EvaIcons.moreVerticalOutline, size: 20, color: theme.disabledColor),
                    padding: EdgeInsets.zero,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    elevation: 4,
                    onSelected: (value) {
                      if (value == 'edit') {
                        _showPermissionBottomSheet(permission: permission);
                      } else if (value == 'delete') {
                        _showDeleteDialog(permission);
                      }
                    },
                    itemBuilder: (BuildContext context) => [
                      PopupMenuItem<String>(
                        value: 'edit',
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(color: Colors.orange.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                              child: const Icon(EvaIcons.editOutline, size: 14, color: Colors.orange),
                            ),
                            const SizedBox(width: 10),
                            Text(AppHelper.translate("edit"), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(color: Colors.redAccent.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
                              child: const Icon(EvaIcons.trashOutline, size: 14, color: Colors.redAccent),
                            ),
                            const SizedBox(width: 10),
                            Text(AppHelper.translate("delete_id"), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: theme.dividerColor.withOpacity(0.04)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildMicroBadge(catText, catColor, catIcon),
                        const SizedBox(height: 6),
                        _buildMicroBadge("Status: $statText", statColor, statIcon),
                      ],
                    ),
                  ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Remix.calendar_event_line, size: 12, color: theme.disabledColor),
                      const SizedBox(width: 6),
                      Text(
                        dateText,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: theme.disabledColor),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (permission.reason.isNotEmpty) ...[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4.0),
                child: Text(
                  AppHelper.translate("reason_note", args: [permission.reason.toString()]),
                  style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.7)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMicroBadge(String label, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  void _showDeleteDialog(StudentPermissionModel permission) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Remix.error_warning_line, color: Colors.redAccent),
            SizedBox(width: 8),
            Text(AppHelper.translate("delete_permission"), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          ],
        ),
        content: Text(AppHelper.translate("confirm_delete_permission"), style: TextStyle(fontSize: 13, color: _textSecondary)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              AppHelper.translate("cancel_id"),
              style: TextStyle(color: _textSecondary, fontWeight: FontWeight.bold),
            ),
          ),
          DynamicButton(
            onTap: () {
              Navigator.pop(ctx);
              controller.deletePermission(permission.id!);
            },
            backgroundColor: Colors.redAccent,
            borderRadius: BorderRadius.circular(10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            builder: (_) => Text(
              AppHelper.translate("delete_id"),
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.3)),
            const SizedBox(height: 12),
            Text(
              AppHelper.translate("no_student_permission_history_yet"),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({required IconData icon, required Color color, required String tooltip, required VoidCallback onTap}) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          hoverColor: color.withOpacity(0.15),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(icon, size: 16, color: color),
          ),
        ),
      ),
    );
  }
}

class _StickyTableHeaderDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;
  _StickyTableHeaderDelegate({required this.child, this.height = 44.0});

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      height: height,
      color: Theme.of(context).cardColor,
      alignment: Alignment.center,
      child: child,
    );
  }

  @override
  double get maxExtent => height;
  @override
  double get minExtent => height;
  @override
  bool shouldRebuild(covariant _StickyTableHeaderDelegate oldDelegate) => oldDelegate.child != child || oldDelegate.height != height;
}
