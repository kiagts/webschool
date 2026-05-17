import 'dart:io' show File;
import 'package:easy_separator/easy_separator.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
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
      // Mengubah allowed extensions menjadi Excel
      PlatformFile? pickFile = await StorageService.pickFile(allowedType: ['xlsx', 'xls']);
      if (pickFile == null) {
        AppSnackbar.warning(context, AppHelper.translate('no_file_selected'));
        return;
      }
      controller.pickedFile.value = pickFile;
      Uint8List? data = pickFile.bytes;
      if (data == null && pickFile.path != null) {
        data = await File(pickFile.path!).readAsBytes();
      }
      if (data == null) {
        AppSnackbar.error(context, AppHelper.translate('file_read_error'));
        return;
      }

      // Mengirim bytes langsung ke parser Excel
      controller.parseExcel(data);
    },
    child: Container(
      height: 100,
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).canvasColor,
        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(EvaIcons.uploadOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8), size: 34),
          Text(
            controller.pickedFile.value?.name ?? AppHelper.translate('upload_excel_file').toTitleCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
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

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('user_bulk_import').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            vertical: kSpacing,
            horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: kSpacing),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(kBorderRadius),
            ),
            child: Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: EasySeparatedColumn(
                separatorBuilder: (context, index) => const SizedBox(height: kSpacing),
                children: [
                  Center(
                    child: Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      alignment: WrapAlignment.center,
                      // Ditambahkan staff di sini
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
                  DynamicButton(
                    onTap: () => controller.generateExcelTemplate(context),
                    builder: (isHovered) => Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Remix.download_line, color: Colors.white),
                        const SizedBox(width: 5),
                        Text(
                          AppHelper.translate('download_excel_template').toTitleCase(),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                        ),
                      ],
                    ),
                    backgroundColor: Theme.of(context).primaryColor,
                    hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                    padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  Obx(
                    () => controller.importedData.isNotEmpty
                        ? LayoutBuilder(
                            builder: (context, constraints) => Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppHelper.translate('import_preview').toTitleCase(),
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: kSpacing),
                                Obx(
                                  () => controller.isLoading.value
                                      ? LinearProgressIndicator(
                                          value: controller.uploadProgress.value,
                                          backgroundColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.2),
                                          valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
                                        )
                                      : const SizedBox.shrink(),
                                ),
                                if (controller.isLoading.value) const SizedBox(height: kSpacing),
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: ConstrainedBox(
                                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                                    child: DataTable(
                                      columnSpacing: 12,
                                      horizontalMargin: 12,
                                      columns: [
                                        DataColumn(
                                          label: Text(AppHelper.translate('no').toUpperCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
                                        ),
                                        DataColumn(
                                          label: Text(AppHelper.translate('name').toUpperCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
                                        ),
                                        DataColumn(
                                          label: Text(AppHelper.translate('email').toUpperCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
                                        ),
                                        DataColumn(
                                          label: Text(AppHelper.translate('password').toUpperCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
                                        ),
                                        DataColumn(
                                          label: Text(AppHelper.translate('reg_id').toUpperCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
                                        ),
                                        DataColumn(
                                          label: Text(AppHelper.translate('teacher_code').toUpperCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
                                        ),
                                        DataColumn(
                                          label: Text(AppHelper.translate('phone').toUpperCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
                                        ),
                                        DataColumn(
                                          label: Text(AppHelper.translate('address').toUpperCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
                                        ),
                                        DataColumn(
                                          label: Text(AppHelper.translate('birthdate').toUpperCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
                                        ),
                                        DataColumn(
                                          label: Text(AppHelper.translate('status').toUpperCase(), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
                                        ),
                                      ],
                                      rows: controller.importedData.asMap().entries.skip(1).map((entry) {
                                        int index = entry.key;
                                        List row = entry.value;

                                        return DataRow(
                                          cells: [
                                            DataCell(Text((index).toString())),
                                            DataCell(Text(controller.getCellValue(row.length > 1 ? row[1] : ''))), // Name
                                            DataCell(Text(controller.getCellValue(row.length > 2 ? row[2] : ''))), // Email
                                            DataCell(Text(controller.getCellValue(row.length > 3 ? row[3] : ''))), // Password
                                            DataCell(Text(controller.getCellValue(row.length > 4 ? row[4] : ''))), // Reg ID
                                            DataCell(Text(controller.getCellValue(row.length > 5 ? row[5] : ''))), // Teacher Code
                                            DataCell(Text(controller.getCellValue(row.length > 6 ? row[6] : ''))), // Phone
                                            DataCell(Text(controller.getCellValue(row.length > 7 ? row[7] : ''))), // Address
                                            DataCell(Text(controller.getCellValue(row.length > 8 ? row[8] : ''))), // Birthdate
                                            DataCell(
                                              Obx(
                                                () {
                                                  String status = controller.rowStatuses[index - 1];
                                                  return Text(
                                                    AppHelper.translate(status).toSentenceCase(),
                                                    style: TextStyle(
                                                      color: status == 'success'
                                                          ? Colors.green
                                                          : status == 'failed'
                                                          ? Colors.red
                                                          : status == 'importing'
                                                          ? Colors.blue
                                                          : Colors.grey,
                                                    ),
                                                  );
                                                },
                                              ),
                                            ),
                                          ],
                                        );
                                      }).toList(),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: kSpacing),
                                DynamicButton(
                                  onTap: (controller.userType.value == null || (controller.userType.value == UserType.student && controller.selectedClassroom.value == null)) ? null : () => controller.saveImport(context: context),
                                  builder: (isHovered) => Text(
                                    AppHelper.translate('import').toTitleCase(),
                                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                                  ),
                                  backgroundColor: (controller.userType.value == null || (controller.userType.value == UserType.student && controller.selectedClassroom.value == null)) ? Theme.of(context).primaryColor.withOpacity(0.5) : Theme.of(context).primaryColor,
                                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                                  padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  if (controller.errorMessage.value != null)
                    Text(
                      controller.errorMessage.value!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.red, fontSize: 13),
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
    backgroundColor: Theme.of(context).cardColor,
    showCheckmark: false,
    selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
    labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
      fontWeight: FontWeight.w500,
      fontSize: 13,
      color: selected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
    label: Text(label.toSentenceCase()),
    selected: selected,
    onSelected: onSelect,
  );
}
