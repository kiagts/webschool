import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/attendance/subject_attendance_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/subject_attendance_admin_view_controller.dart';

class SubjectAttendanceAdminViewScreen extends StatefulWidget {
  final ClassroomModel classroom;
  const SubjectAttendanceAdminViewScreen({super.key, required this.classroom});

  @override
  State<SubjectAttendanceAdminViewScreen> createState() => _SubjectAttendanceAdminViewScreenState();
}

class _SubjectAttendanceAdminViewScreenState extends State<SubjectAttendanceAdminViewScreen> with TickerProviderStateMixin {
  late SubjectAttendanceAdminViewController controller;
  Rxn<UserModel> get user => Get.find<UserController>().userData;
  final ScrollController _localController = ScrollController();
  bool isExporting = false;
  final ScrollController _headerScrollController = ScrollController();
  final ScrollController _contentScrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    controller = Get.put(SubjectAttendanceAdminViewController(classroom: widget.classroom), tag: widget.classroom.id);

    _headerScrollController.addListener(() {
      if (_contentScrollController.hasClients && _contentScrollController.offset != _headerScrollController.offset) {
        _contentScrollController.jumpTo(_headerScrollController.offset);
      }
    });
    _contentScrollController.addListener(() {
      if (_headerScrollController.hasClients && _headerScrollController.offset != _contentScrollController.offset) {
        _headerScrollController.jumpTo(_contentScrollController.offset);
      }
    });
  }

  @override
  void dispose() {
    _localController.dispose();
    _headerScrollController.dispose();
    _contentScrollController.dispose();
    Get.delete<SubjectAttendanceAdminViewController>(tag: widget.classroom.id);
    super.dispose();
  }

  void viewAttDetails({required SubjectAttendanceModel attendance, required UserModel student}) {
    AppModal.show(
      context: context,
      barrierDismissible: true,
      builder: (p0) {
        return SingleChildScrollView(
          child: Container(
            constraints: BoxConstraints(maxWidth: 500),
            padding: const EdgeInsets.all(kSpacing * 2),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(kBorderRadius),
            ),
            child: Column(
              spacing: kSpacing,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.name!,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                Text(
                  AppHelper.dateFormat(timestamp: attendance.dateTime ?? Timestamp.now(), format: 'dd MMMM yyyy'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.grey[600]),
                ),
                Row(
                  spacing: 8,
                  children: [
                    attStatusBadge(attendance.attendanceData?[student.id]?['status'] ?? ''),
                    Text(
                      '${attendance.attendanceData?[student.id]?['status']}'.toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
                Text(
                  '${AppHelper.translate('slots').toSentenceCase()} : ${controller.formatSlots(attendance, context)}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                ),
                Text(
                  '${AppHelper.translate('note').toSentenceCase()} : ${(attendance.attendanceData?[student.id]?['note']) ?? 'None'}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void exportToExcel() async {
    if (isExporting) return;
    setState(() => isExporting = true);

    final excel = excel_package.Excel.createExcel();
    final excel_package.Sheet sheet = excel[excel.getDefaultSheet()!];

    List headers = [AppHelper.translate('no').toTitleCase(), AppHelper.translate('name').toTitleCase()];
    for (var attendance in controller.listData) {
      headers.add('${timestampToString(attendance.dateTime)} (${controller.formatSlots(attendance, context)})');
    }
    headers.addAll([
      '∑ ${AppHelper.translate('present').toTitleCase()}',
      '∑ ${AppHelper.translate('absent').toTitleCase()}',
      '∑ ${AppHelper.translate('permission').toTitleCase()}',
      '∑ ${AppHelper.translate('sick').toTitleCase()}',
    ]);

    for (var i = 0; i < headers.length; i++) {
      var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
      cell.cellStyle = excel_package.CellStyle(
        backgroundColorHex: excel_package.ExcelColor.lightBlue400,
        fontSize: 11,
        bold: true,
        textWrapping: excel_package.TextWrapping.WrapText,
      );
      cell.value = excel_package.TextCellValue(headers[i].toString());
    }

    int studentCount = 1;
    for (UserModel student in controller.listStudent) {
      List rows = [studentCount, (student.name ?? '')];
      sheet.appendRow(rows.map((row) => excel_package.TextCellValue(row.toString())).toList());

      int columnInt = 2;
      for (var i = 0; i < controller.listData.length; i++) {
        var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: i + 2, rowIndex: studentCount));
        cell.value = excel_package.TextCellValue(attStatusMark(controller.listData[i].attendanceData?[student.id]?['status'] ?? ''));
        cell.cellStyle = excel_package.CellStyle(backgroundColorHex: attStatusHex(controller.listData[i].attendanceData?[student.id]?['status'] ?? ''));
        columnInt++;
      }

      sheet.appendRow([
        excel_package.TextCellValue(studentCount.toString()),
        excel_package.TextCellValue(student.name ?? ''),
        ...controller.listData.map((attendance) => excel_package.TextCellValue(attStatusMark(attendance.attendanceData?[student.id]?['status'] ?? ''))),
        excel_package.TextCellValue(controller.getTotalAttendance(status: 'present', studentId: student.id ?? '')),
        excel_package.TextCellValue(controller.getTotalAttendance(status: 'absent', studentId: student.id ?? '')),
        excel_package.TextCellValue(controller.getTotalAttendance(status: 'permission', studentId: student.id ?? '')),
        excel_package.TextCellValue(controller.getTotalAttendance(status: 'sick', studentId: student.id ?? '')),
      ]);

      studentCount++;
    }

    try {
      final fileBytes = excel.save();
      if (fileBytes == null) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_generate_excel'));
        setState(() => isExporting = false);
        return;
      }

      String fileName = 'attendance_${DateTime.now().millisecondsSinceEpoch}';

      // Convert List<int> to Uint8List
      Uint8List uint8list = Uint8List.fromList(fileBytes);

      String filePath = await FileSaver.instance.saveFile(
        name: fileName,
        bytes: uint8list,
        fileExtension: 'xlsx',
        mimeType: MimeType.microsoftExcel,
      );

      AppSnackbar.success(context, AppHelper.translate('file_exported_successfully'));
    } catch (e) {
      debugPrint('Error exporting to Excel: $e');
      AppSnackbar.error(context, AppHelper.translate('failed_to_export_excel'));
    } finally {
      setState(() => isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('subject_attendance').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          actions: controller.listData.isEmpty
              ? null
              : [
                  if (isExporting) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                    ),
                  ] else ...[
                    IconButton(
                      onPressed: exportToExcel,
                      icon: const Icon(Remix.file_excel_2_fill, color: Colors.green),
                      tooltip: AppHelper.translate('export_to_excel'),
                    ),
                  ],
                ],
        ),
        body: Container(
          height: double.infinity,
          margin: EdgeInsets.only(
            left: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
            right: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
            top: kSpacing,
            bottom: 0,
          ),
          padding: EdgeInsets.all(kSpacing),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
            borderRadius: BorderRadius.circular(kSpacing),
          ),
          child: SingleChildScrollView(
            controller: _localController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: ResponsiveBuilder.isDesktop(context) ? 300 : 200,
                      ),
                      child: _subjectField(),
                    ),
                    DynamicButton(
                      onTap: () {
                        if (controller.selectedSubject.value == null) {
                          AppSnackbar.error(context, AppHelper.translate('please_select_subject_first'));
                          return;
                        }
                        controller.getToAdd(context);
                      },
                      builder: (isHovered) {
                        return Text(
                          AppHelper.translate('add_new').toTitleCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400, color: Colors.white),
                        );
                      },
                    ),
                  ],
                ),
                Divider(height: kSpacing * 3, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),

                if (controller.isLoading.value || controller.gettingStudent.value) ...[
                  SizedBox(height: 250, width: double.infinity, child: LoadingAnimationWidget()),
                ] else ...[
                  if (controller.listData.isNotEmpty) ...[
                    Container(
                      padding: EdgeInsets.all(kSpacing),
                      decoration: BoxDecoration(
                        color: Theme.of(context).primaryColor,
                        borderRadius: BorderRadius.circular(kSpacing),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              IconButton(
                                onPressed: controller.index.value > 0 ? () => controller.index.value-- : null,
                                icon: Icon(
                                  EvaIcons.arrowBackOutline,
                                  color: Colors.white,
                                ),
                              ),
                              Obx(
                                () => Text(
                                  timestampToString(controller.listData[controller.index.value].dateTime),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: Colors.white),
                                ),
                              ),
                              IconButton(
                                onPressed: controller.index.value < controller.listData.length - 1 ? () => controller.index.value++ : null,
                                icon: Icon(
                                  EvaIcons.arrowForwardOutline,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                          Obx(
                            () => Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  controller.formatSlots(controller.listData[controller.index.value], context),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (controller.canEditSelectedAttendance.value)
                                      IconButton(
                                        onPressed: () => controller.getToEdit(context),
                                        icon: const Icon(EvaIcons.editOutline, size: 20, color: Colors.white),
                                      ),
                                    IconButton(
                                      onPressed: () => _confirmDelete(context, controller.listData[controller.index.value].id!),
                                      icon: const Icon(EvaIcons.trash2Outline, size: 20, color: Colors.redAccent),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Obx(
                      () => controller.invalidSlotsDetected[controller.listData[controller.index.value].id] ?? false
                          ? Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.red[50],
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Remix.alert_fill, color: Colors.redAccent, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      AppHelper.translate('invalid_slots_detected'),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.redAccent),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : const SizedBox(),
                    ),
                    const SizedBox(height: kSpacing),
                  ],
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    controller: _contentScrollController,
                    child: Obx(
                      () => Table(
                        defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                        border: TableBorder.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                        columnWidths: {
                          0: const FixedColumnWidth(50),
                          1: const FixedColumnWidth(150),
                          // Dynamic column widths for attendance data
                          for (int i = 0; i < controller.listData.length; i++) i + 2: const FixedColumnWidth(100),
                          controller.listData.length + 2: const FixedColumnWidth(100),
                          controller.listData.length + 3: const FixedColumnWidth(100),
                          controller.listData.length + 4: const FixedColumnWidth(100),
                          controller.listData.length + 5: const FixedColumnWidth(100),
                        },
                        children: [
                          // ===== Header Row =====
                          TableRow(
                            decoration: const BoxDecoration(color: Color(0xFFEFEFEF)),
                            children: [
                              _buildCell(AppHelper.translate('no').toTitleCase(), isHeader: true, alignCenter: true),
                              _buildCell(AppHelper.translate('name').toTitleCase(), isHeader: true),
                              ...controller.listData.asMap().entries.map((entry) {
                                final index = entry.key;
                                final attendance = entry.value;
                                final isInvalid = controller.invalidSlotsDetected[attendance.id] ?? false;
                                return InkWell(
                                  onTap: () {
                                    controller.index.value = index;
                                  },
                                  child: _buildCell(
                                    timestampToString(attendance.dateTime),
                                    isHeader: true,
                                    isSelected: controller.index.value == index,
                                    isInvalid: isInvalid,
                                    alignCenter: true,
                                  ),
                                );
                              }),
                              _buildCell('∑ ${AppHelper.translate('present').toTitleCase()}', isHeader: true, alignCenter: true),
                              _buildCell('∑ ${AppHelper.translate('absent').toTitleCase()}', isHeader: true, alignCenter: true),
                              _buildCell('∑ ${AppHelper.translate('permission').toTitleCase()}', isHeader: true, alignCenter: true),
                              _buildCell('∑ ${AppHelper.translate('sick').toTitleCase()}', isHeader: true, alignCenter: true),
                            ],
                          ),

                          // ===== Data Rows =====
                          ...controller.listStudent.asMap().entries.map((entry) {
                            final index = entry.key;
                            final student = entry.value;

                            return TableRow(
                              decoration: BoxDecoration(color: Theme.of(context).cardColor),
                              children: [
                                _buildCell('${index + 1}', isHeader: true, alignCenter: true),
                                _buildCell(student.name ?? '', maxLines: 1, isHeader: true),
                                ...controller.listData.map(
                                  (attendance) => InkWell(
                                    onTap: () => viewAttDetails(attendance: attendance, student: student),
                                    child: _buildCell(
                                      '',
                                      badge: attStatusBadge(attendance.attendanceData?[student.id]?['status'] ?? ''),
                                      isSelected: controller.listData.isNotEmpty && controller.index.value == controller.listData.indexOf(attendance),
                                    ),
                                  ),
                                ),
                                _buildCell(controller.getTotalAttendance(status: 'present', studentId: student.id ?? ''), alignCenter: true),
                                _buildCell(controller.getTotalAttendance(status: 'absent', studentId: student.id ?? ''), alignCenter: true),
                                _buildCell(controller.getTotalAttendance(status: 'permission', studentId: student.id ?? ''), alignCenter: true),
                                _buildCell(controller.getTotalAttendance(status: 'sick', studentId: student.id ?? ''), alignCenter: true),
                              ],
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCell(
    String text, {
    double width = 100,
    bool isHeader = false,
    Widget? badge,
    int maxLines = 1,
    bool alignCenter = false,
    bool isSelected = false,
    bool isInvalid = false,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: isSelected
          ? BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.2),
            )
          : null,
      child: badge != null
          ? Center(child: badge)
          : Text(
              text,
              style: isHeader
                  ? Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: isInvalid ? Colors.red : null)
                  : Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                    ),
              maxLines: isHeader ? 1 : maxLines,
              overflow: TextOverflow.ellipsis,
              textAlign: alignCenter ? TextAlign.center : TextAlign.left,
            ),
    );
  }

  void _confirmDelete(BuildContext context, String attendanceId) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Remix.alert_fill, color: Colors.red[600], size: 24),
            const SizedBox(width: 8),
            Text(
              AppHelper.translate('delete_confirmation'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        content: Text(
          AppHelper.translate('delete_item_confirmation'),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.grey[600]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              AppHelper.translate('cancel'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.grey),
            ),
          ),
          TextButton(
            onPressed: () {
              controller.deleteAttendance(context, attendanceId);
              Navigator.pop(dialogContext);
            },
            child: Text(
              AppHelper.translate('delete'),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.red[600]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _teacherField() => DropdownSearchFieldWidget<UserModel>(
    labelText: '${AppHelper.translate('teacher').toTitleCase()}*',
    hintText: AppHelper.translate('select_teacher').toSentenceCase(),
    hideLabel: true,
    selectedValue: controller.selectedTeacher.value,
    asyncItems: (filter) async {
      return UserService.getTeacherByClass(widget.classroom.id!);
    },
    dropdownBuilder: (context, selectedItem) {
      return Text(
        controller.selectedTeacher.value?.name ?? AppHelper.translate('select_teacher').toSentenceCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      );
    },
    itemAsString: (UserModel item) => item.name ?? '',
    onChanged: (item) {
      controller.selectedSubject.value = null;
      controller.selectedTeacher.value = item;
    },
    compareFn: (i, s) => i.id == s.id,
  );

  Widget _subjectField() => Obx(
    () => DropdownSearchFieldWidget<SubjectModel>(
      hintText: AppHelper.translate('select_subject').toSentenceCase(),
      hideLabel: true,
      selectedValue: controller.selectedSubject.value,

      asyncItems: (filter) async {
        return AcademyService.getSubjectTAByClass(classId: widget.classroom.id ?? 'xxx', teacherId: controller.selectedTeacher.value?.id);
      },
      dropdownBuilder: (context, selectedItem) {
        return Text(
          controller.selectedSubject.value?.name ?? AppHelper.translate('select_subject').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        );
      },
      itemAsString: (SubjectModel item) => item.name ?? '',
      onChanged: (item) {
        controller.selectedSubject.value = item;
        controller.getAttendance();
      },
      compareFn: (i, s) => i.id == s.id,
    ),
  );

  Widget attStatusBadge(String status) {
    Color color;
    String text;
    switch (status) {
      case 'present':
        color = Colors.green;
        text = 'P';
        break;
      case 'absent':
        color = Colors.redAccent;
        text = 'A';
        break;
      case 'permission':
        color = Colors.blueGrey;
        text = 'Pe';
        break;
      case 'sick':
        color = Colors.grey;
        text = 'S';
        break;
      default:
        color = Colors.grey.shade300;
        text = 'N/A';
    }
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        boxShadow: [
          BoxShadow(color: color.withOpacity(0.3), blurRadius: 4, offset: const Offset(0, 2)),
        ],
      ),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
      ),
    );
  }

  String attStatusMark(String status) {
    switch (status) {
      case 'present':
        return 'P';
      case 'absent':
        return 'A';
      case 'permission':
        return 'Pe';
      case 'sick':
        return 'S';
      default:
        return 'N/A';
    }
  }

  excel_package.ExcelColor attStatusHex(String status) {
    switch (status) {
      case 'present':
        return excel_package.ExcelColor.green200;
      case 'absent':
        return excel_package.ExcelColor.red200;
      case 'permission':
        return excel_package.ExcelColor.blue200;
      case 'sick':
        return excel_package.ExcelColor.grey200;
      default:
        return excel_package.ExcelColor.none;
    }
  }

  String timestampToString(Timestamp? timestamp) {
    return AppHelper.dateFormat(timestamp: timestamp ?? Timestamp.now(), format: 'd MMM yy');
  }
}
