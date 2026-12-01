import 'dart:io' show File;

import 'package:easy_separator/easy_separator.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/user_bulk_import_controller.dart';

class UserBulkImportScreen extends StatefulWidget {
  const UserBulkImportScreen({super.key});

  @override
  State<UserBulkImportScreen> createState() => _UserBulkImportScreenState();
}

class _UserBulkImportScreenState extends State<UserBulkImportScreen> {
  late UserBulkImportController controller;
  final InstitutionSettingController setting = Get.find<InstitutionSettingController>();

  @override
  void initState() {
    super.initState();
    controller = Get.put(UserBulkImportController());
  }

  @override
  void dispose() {
    Get.delete<UserBulkImportController>();
    super.dispose();
  }

  Widget documentField() => GestureDetector(
    onTap: () async {
      final PlatformFile? pickFile = await StorageService.pickFile(
        allowedType: ['xlsx', 'xls'],
      );
      if (pickFile == null) return;
      controller.pickedFile.value = pickFile;

      try {
        final Uint8List data = await pickFile.readAsBytes();
        if (data.isEmpty) {
          if (context.mounted) {
            AppSnackbar.error(context, AppHelper.translate('file_read_error'));
          }
          return;
        }
        controller.parseExcel(data);
      } catch (_) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('file_read_error'));
        }
      }
    },
    child: Container(
      height: 100,
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withOpacity(0.03),
        border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.2)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(EvaIcons.uploadOutline, color: Theme.of(context).primaryColor, size: 34),
          const SizedBox(height: 8),
          Text(
            controller.pickedFile.value?.name ?? AppHelper.translate('upload_excel_file').toTitleCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildHierarchyDropdowns({bool isPrimary = false}) {
    String labelPrefix = isPrimary ? 'Primary (In-Person)' : 'Secondary (Remote)';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate('$labelPrefix Admission').toTitleCase(),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: kSpacing),
        if (setting.schoolSetting.value?.type == 'university') ...[
          DropdownSearchFieldWidget<FacultyModel>(
            labelText: '${AppHelper.translate('faculty').toTitleCase()}*',
            hintText: AppHelper.translate('select_faculty').toSentenceCase(),
            selectedValue: isPrimary ? controller.selectedFaculty.value : controller.selectedFacultySecondary.value,
            asyncItems: (val) async => await controller.fetchFaculties(isPrimary: isPrimary),
            itemAsString: (FacultyModel item) => item.name ?? '',
            dropdownBuilder: (context, selectedItem) => Text(
              (isPrimary ? controller.selectedFaculty.value?.name : controller.selectedFacultySecondary.value?.name) ?? AppHelper.translate('select_faculty').toSentenceCase(),
              style: AppDecoration.inputTextStyle(context),
            ),
            onChanged: (item) async {
              if (isPrimary) {
                controller.selectedFaculty.value = item;
                controller.resetDownstreamSelections(isPrimary: true, facultyChanged: true);
              } else {
                controller.selectedFacultySecondary.value = item;
                controller.resetDownstreamSelections(isPrimary: false, facultyChanged: true);
              }
            },
            compareFn: (i, s) => i.id == s.id,
          ),
          const SizedBox(height: kSpacing),
          DropdownSearchFieldWidget<DepartmentModel>(
            labelText: '${AppHelper.translate('department').toTitleCase()}*',
            hintText: AppHelper.translate('select_department').toSentenceCase(),
            selectedValue: isPrimary ? controller.selectedDepartment.value : controller.selectedDepartmentSecondary.value,
            asyncItems: (val) async => await controller.fetchDepartments(isPrimary: isPrimary),
            itemAsString: (DepartmentModel item) => item.name ?? '',
            enable: isPrimary ? controller.selectedFaculty.value != null : controller.selectedFacultySecondary.value != null,
            dropdownBuilder: (context, selectedItem) => Text(
              (isPrimary ? controller.selectedDepartment.value?.name : controller.selectedDepartmentSecondary.value?.name) ?? AppHelper.translate('select_department').toSentenceCase(),
              style: AppDecoration.inputTextStyle(context),
            ),
            onChanged: (item) async {
              if (isPrimary) {
                controller.selectedDepartment.value = item;
                controller.resetDownstreamSelections(isPrimary: true, departmentChanged: true);
              } else {
                controller.selectedDepartmentSecondary.value = item;
                controller.resetDownstreamSelections(isPrimary: false, departmentChanged: true);
              }
            },
            compareFn: (i, s) => i.id == s.id,
          ),
          const SizedBox(height: kSpacing),
        ],
        DropdownSearchFieldWidget<TrackMajorModel>(
          labelText: '${AppHelper.translate('track_major').toTitleCase()}*',
          hintText: AppHelper.translate('select_track_major').toSentenceCase(),
          selectedValue: isPrimary ? controller.selectedTrackMajor.value : controller.selectedTrackMajorSecondary.value,
          asyncItems: (val) async => await controller.fetchTrackMajors(isPrimary: isPrimary),
          itemAsString: (TrackMajorModel item) => item.name ?? '',
          enable: setting.schoolSetting.value?.type == 'university' ? (isPrimary ? controller.selectedDepartment.value != null : controller.selectedDepartmentSecondary.value != null) : true,
          dropdownBuilder: (context, selectedItem) => Text(
            (isPrimary ? controller.selectedTrackMajor.value?.name : controller.selectedTrackMajorSecondary.value?.name) ?? AppHelper.translate('select_track_major').toSentenceCase(),
            style: AppDecoration.inputTextStyle(context),
          ),
          onChanged: (item) async {
            if (isPrimary) {
              controller.selectedTrackMajor.value = item;
              controller.resetDownstreamSelections(isPrimary: true, trackMajorChanged: true);
            } else {
              controller.selectedTrackMajorSecondary.value = item;
              controller.resetDownstreamSelections(isPrimary: false, trackMajorChanged: true);
            }
          },
          compareFn: (i, s) => i.id == s.id,
        ),
        const SizedBox(height: kSpacing),
        DropdownSearchFieldWidget<StudyYearModel>(
          labelText: '${AppHelper.translate('study_year').toTitleCase()}*',
          hintText: AppHelper.translate('select_study_year').toSentenceCase(),
          selectedValue: isPrimary ? controller.selectedStudyYear.value : controller.selectedStudyYearSecondary.value,
          asyncItems: (val) async => await controller.fetchStudyYears(isPrimary: isPrimary),
          itemAsString: (StudyYearModel item) => item.name ?? '',
          dropdownBuilder: (context, selectedItem) => Text(
            (isPrimary ? controller.selectedStudyYear.value?.name : controller.selectedStudyYearSecondary.value?.name) ?? AppHelper.translate('select_study_year').toSentenceCase(),
            style: AppDecoration.inputTextStyle(context),
          ),
          onChanged: (item) async {
            if (isPrimary) {
              controller.selectedStudyYear.value = item;
              controller.resetDownstreamSelections(isPrimary: true, studyYearChanged: true);
            } else {
              controller.selectedStudyYearSecondary.value = item;
              controller.resetDownstreamSelections(isPrimary: false, studyYearChanged: true);
            }
          },
          compareFn: (i, s) => i.id == s.id,
        ),
        const SizedBox(height: kSpacing),
        DropdownSearchFieldWidget<SectionModel>(
          labelText: '${AppHelper.translate('section').toTitleCase()}*',
          hintText: AppHelper.translate('select_section').toSentenceCase(),
          selectedValue: isPrimary ? controller.selectedSection.value : controller.selectedSectionSecondary.value,
          asyncItems: (val) async => await controller.fetchSections(isPrimary: isPrimary),
          itemAsString: (SectionModel item) => item.name ?? '',
          enable: (isPrimary ? controller.selectedTrackMajor.value : controller.selectedTrackMajorSecondary.value) != null && (isPrimary ? controller.selectedStudyYear.value : controller.selectedStudyYearSecondary.value) != null,
          dropdownBuilder: (context, selectedItem) => Text(
            (isPrimary ? controller.selectedSection.value?.name : controller.selectedSectionSecondary.value?.name) ?? AppHelper.translate('select_section').toSentenceCase(),
            style: AppDecoration.inputTextStyle(context),
          ),
          onChanged: (item) async {
            if (isPrimary) {
              controller.selectedSection.value = item;
              controller.resetDownstreamSelections(isPrimary: true, sectionChanged: true);
            } else {
              controller.selectedSectionSecondary.value = item;
              controller.resetDownstreamSelections(isPrimary: false, sectionChanged: true);
            }
          },
          compareFn: (i, s) => i.id == s.id,
        ),
        const SizedBox(height: kSpacing),
        DropdownSearchFieldWidget<ClassroomModel>(
          labelText: '${AppHelper.translate('classroom').toTitleCase()}*',
          hintText: AppHelper.translate('select_classroom').toSentenceCase(),
          selectedValue: isPrimary ? controller.selectedClassroom.value : controller.selectedClassroomSecondary.value,
          asyncItems: (val) async => await controller.fetchClassrooms(isPrimary: isPrimary),
          itemAsString: (ClassroomModel item) => item.name ?? '',
          enable: (isPrimary ? controller.selectedSection.value : controller.selectedSectionSecondary.value) != null,
          dropdownBuilder: (context, selectedItem) => Text(
            (isPrimary ? controller.selectedClassroom.value?.name : controller.selectedClassroomSecondary.value?.name) ?? AppHelper.translate('select_classroom').toSentenceCase(),
            style: AppDecoration.inputTextStyle(context),
          ),
          onChanged: (item) {
            if (isPrimary) {
              controller.selectedClassroom.value = item;
            } else {
              controller.selectedClassroomSecondary.value = item;
            }
          },
          compareFn: (i, s) => i.id == s.id,
        ),
      ],
    );
  }

  // Komponen Helper untuk Badge Kecil (Reg ID / Teacher Code)
  Widget _buildMiniBadge(BuildContext context, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Theme.of(context).dividerColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('user_bulk_import').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
          elevation: 0,
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            vertical: kSpacing,
            horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: kSpacing * 1.5),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 20, offset: const Offset(0, 5))],
            ),
            child: Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: EasySeparatedColumn(
                separatorBuilder: (context, index) => const SizedBox(height: kSpacing),
                children: [
                  Center(
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      alignment: WrapAlignment.center,
                      children: [UserType.student, UserType.teacher, UserType.parent, UserType.staff].map((val) {
                        return buildChoice(
                          label: AppHelper.translate(UserModel.userTypeString(val) ?? '').toSentenceCase(),
                          selected: controller.userType.value == val,
                          onSelect: (value) {
                            controller.userType.value = val;
                            if (val != UserType.student) {
                              controller.isDualAdmission.value = false;
                            }
                          },
                        );
                      }).toList(),
                    ),
                  ),

                  if (controller.userType.value == UserType.student) ...[
                    _buildHierarchyDropdowns(isPrimary: true),
                    if (setting.schoolSetting.value?.supportsDualPaths == true)
                      Row(
                        children: [
                          Checkbox(
                            value: controller.isDualAdmission.value,
                            onChanged: (value) => controller.isDualAdmission.value = value ?? false,
                          ),
                          Text(
                            AppHelper.translate('enable_remote_admission').toTitleCase(),
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
                          ),
                        ],
                      ),
                    if (controller.isDualAdmission.value && setting.schoolSetting.value?.supportsDualPaths == true) _buildHierarchyDropdowns(isPrimary: false),
                  ],

                  documentField(),

                  // ---> TOMBOL DOWNLOAD REVISI (SOLID BACKGROUND & BORDER) <---
                  Align(
                    alignment: Alignment.centerLeft,
                    child: InkWell(
                      onTap: () => controller.generateExcelTemplate(context),
                      borderRadius: BorderRadius.circular(30),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).cardColor, // Background solid
                          border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.4)), // Soft outline
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Remix.download_line, color: Theme.of(context).primaryColor, size: 16),
                            const SizedBox(width: 8),
                            Text(
                              AppHelper.translate('download_excel_template').toTitleCase(),
                              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  Obx(
                    () => controller.importedData.isNotEmpty
                        ? LayoutBuilder(
                            builder: (context, constraints) => Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: kSpacing * 2),
                                Text(
                                  AppHelper.translate('import_preview').toTitleCase(),
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 16, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: kSpacing),

                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 300),
                                  height: controller.isLoading.value ? null : 0,
                                  curve: Curves.easeInOut,
                                  child: controller.isLoading.value
                                      ? Obx(
                                          () => Container(
                                            padding: const EdgeInsets.all(16),
                                            margin: const EdgeInsets.only(bottom: kSpacing),
                                            decoration: BoxDecoration(
                                              color: Theme.of(context).primaryColor.withOpacity(0.05),
                                              borderRadius: BorderRadius.circular(12),
                                              border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.2)),
                                            ),
                                            child: Column(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                  children: [
                                                    Text(
                                                      AppHelper.translate("processing_id"),
                                                      style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                                                    ),
                                                    Text(
                                                      '${controller.currentIndex.value} / ${controller.importedData.length - 1}',
                                                      style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                                                    ),
                                                  ],
                                                ),
                                                const SizedBox(height: 8),
                                                ClipRRect(
                                                  borderRadius: BorderRadius.circular(10),
                                                  child: LinearProgressIndicator(
                                                    value: controller.uploadProgress.value,
                                                    minHeight: 8,
                                                    backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                                                    valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Row(
                                                  children: [
                                                    Icon(Remix.loader_4_line, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                                                    const SizedBox(width: 8),
                                                    Expanded(
                                                      child: Text(
                                                        'Sedang menyimpan: ${controller.currentProcessingName.value}',
                                                        style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                      : const SizedBox.shrink(),
                                ),

                                // ---> MODERN LIST VIEW COMPACT (PENGGANTI DATATABLE) <---
                                ListView.separated(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  padding: EdgeInsets.zero,
                                  itemCount: controller.importedData.length - 1, // Skip baris pertama (Header)
                                  separatorBuilder: (context, index) => const SizedBox(height: 10),
                                  itemBuilder: (context, index) {
                                    List row = controller.importedData[index + 1];

                                    // Ekstrak data utama untuk ditampilkan
                                    String name = controller.getCellValue(row.length > 1 ? row[1] : '');
                                    String email = controller.getCellValue(row.length > 2 ? row[2] : '');
                                    String regId = controller.getCellValue(row.length > 4 ? row[4] : '');
                                    String teacherCode = controller.getCellValue(row.length > 5 ? row[5] : '');

                                    return Obx(() {
                                      String status = controller.rowStatuses[index];
                                      Color statusColor;
                                      IconData statusIcon;

                                      if (status == 'success') {
                                        statusColor = Colors.green;
                                        statusIcon = Remix.check_line;
                                      } else if (status == 'failed') {
                                        statusColor = Colors.red;
                                        statusIcon = Remix.close_line;
                                      } else if (status == 'importing') {
                                        statusColor = Colors.blue;
                                        statusIcon = Remix.loader_4_line;
                                      } else {
                                        statusColor = Colors.grey;
                                        statusIcon = Remix.time_line;
                                      }

                                      bool isActive = status == 'importing';

                                      return AnimatedContainer(
                                        duration: const Duration(milliseconds: 200),
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: isActive ? Theme.of(context).primaryColor.withOpacity(0.05) : Theme.of(context).scaffoldBackgroundColor,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(color: isActive ? Theme.of(context).primaryColor.withOpacity(0.3) : Theme.of(context).dividerColor.withOpacity(0.1)),
                                        ),
                                        child: Row(
                                          children: [
                                            // Avatar Bulat
                                            Container(
                                              width: 42,
                                              height: 42,
                                              decoration: BoxDecoration(
                                                color: Theme.of(context).primaryColor.withOpacity(0.1),
                                                shape: BoxShape.circle,
                                              ),
                                              child: Center(
                                                child: Text(
                                                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Theme.of(context).primaryColor),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),

                                            // Info Tengah (Padat & Jelas)
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    name.isNotEmpty ? name : 'Unknown User',
                                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                  ),
                                                  if (email.isNotEmpty)
                                                    Text(
                                                      email,
                                                      style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                    ),
                                                  const SizedBox(height: 6),
                                                  Wrap(
                                                    spacing: 6,
                                                    runSpacing: 4,
                                                    children: [
                                                      if (regId.isNotEmpty) _buildMiniBadge(context, 'ID: $regId'),
                                                      if (teacherCode.isNotEmpty && controller.userType.value == UserType.teacher) _buildMiniBadge(context, 'Code: $teacherCode'),
                                                    ],
                                                  ),
                                                ],
                                              ),
                                            ),

                                            // Status Pill Kanan
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                              decoration: BoxDecoration(
                                                color: statusColor.withOpacity(0.1),
                                                borderRadius: BorderRadius.circular(20),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(statusIcon, size: 12, color: statusColor),
                                                  const SizedBox(width: 4),
                                                  Text(
                                                    AppHelper.translate(status).toSentenceCase(),
                                                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: statusColor),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    });
                                  },
                                ),
                                const SizedBox(height: kSpacing * 2),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: DynamicButton(
                                    onTap: (controller.userType.value == null || (controller.userType.value == UserType.student && controller.selectedClassroom.value == null)) ? null : () => controller.saveImport(context: context),
                                    isLoading: controller.isLoading.value,
                                    builder: (isHovered) => Text(
                                      AppHelper.translate('import').toTitleCase(),
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                                    ),
                                    backgroundColor: (controller.userType.value == null || (controller.userType.value == UserType.student && controller.selectedClassroom.value == null)) ? Theme.of(context).primaryColor.withOpacity(0.5) : Theme.of(context).primaryColor,
                                    hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                                    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  if (controller.errorMessage.value != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(
                        controller.errorMessage.value!,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.red.shade400, fontSize: 13),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget buildChoice({
    required String label,
    Function(bool value)? onSelect,
    required bool selected,
  }) => FilterChip(
    backgroundColor: selected ? Theme.of(context).primaryColor.withOpacity(0.1) : Theme.of(context).cardColor,
    showCheckmark: false,
    selectedColor: Theme.of(context).primaryColor,
    labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w600,
      fontSize: 13,
      color: selected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    side: BorderSide(color: selected ? Colors.transparent : Theme.of(context).dividerColor.withOpacity(0.2)),
    label: Text(label.toSentenceCase()),
    selected: selected,
    onSelected: onSelect,
  );
}
