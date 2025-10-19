import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:excel/excel.dart' as excel_package;
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_platform/universal_platform.dart';

import '../controllers/quiz_management_controller.dart';
import 'quiz_result_statistic_screen.dart';
import 'quiz_result_validation_screen.dart';

class QuizManagementScreen extends StatefulWidget {
  final String activityId;
  final String classroomId;
  final String programId;

  const QuizManagementScreen({
    super.key,
    required this.activityId,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<QuizManagementScreen> createState() => _QuizManagementScreenState();
}

class _QuizManagementScreenState extends State<QuizManagementScreen> {
  final dbRefs = Get.find<FirestoreReferences>();
  UserModel? get user => Get.find<UserController>().userData.value;
  late QuizManagementController controller;
  late ScrollController headerScrollController;
  late ScrollController contentScrollController;
  bool isExporting = false;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      QuizManagementController(
        activityId: widget.activityId,
        classroomId: widget.classroomId,
        programId: widget.programId,
      ),
      tag: widget.activityId,
    );
    headerScrollController = ScrollController();
    contentScrollController = ScrollController();

    // Synchronize scrolling between header and content
    headerScrollController.addListener(() {
      if (headerScrollController.hasClients && contentScrollController.hasClients) {
        if (contentScrollController.offset != headerScrollController.offset) {
          contentScrollController.jumpTo(headerScrollController.offset);
        }
      }
    });
    contentScrollController.addListener(() {
      if (contentScrollController.hasClients && headerScrollController.hasClients) {
        if (headerScrollController.offset != contentScrollController.offset) {
          headerScrollController.jumpTo(contentScrollController.offset);
        }
      }
    });
  }

  @override
  void dispose() {
    headerScrollController.dispose();
    contentScrollController.dispose();
    Get.delete<QuizManagementController>(tag: widget.activityId);
    super.dispose();
  }

  void exportToExcel() async {
    if (isExporting) return;
    setState(() => isExporting = true);

    final excel = excel_package.Excel.createExcel();
    final excel_package.Sheet sheet = excel[excel.getDefaultSheet()!];

    Activity? quiz;
    ClassroomModel? classroom;
    DocumentSnapshot quizDoc = await dbRefs.activityRef.doc(widget.activityId).get();
    DocumentSnapshot classDoc = await dbRefs.classroomRef.doc(widget.classroomId).get();
    if (quizDoc.exists) {
      quiz = Activity.fromFirebase(quizDoc);
    }
    if (classDoc.exists) {
      classroom = ClassroomModel.fromFirestore(classDoc);
    }

    // Adding headers
    List headers = ['No', 'Student', 'Mark (%)', 'Passing Status', 'Start Time', 'Finish Time', 'Time Spent', 'Suspicious Attempts', 'Number of Attempts'];

    for (var i = 0; i < headers.length; i++) {
      var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
      cell.cellStyle = excel_package.CellStyle(backgroundColorHex: excel_package.ExcelColor.fromHexString('#D2D2D2'), fontSize: 10, bold: true);
      cell.value = excel_package.TextCellValue(headers[i].toString());
    }

    int studentCount = 1;
    int rowCount = 0;
    for (UserModel student in controller.listStudent) {
      List<QuizResultModel> quizResults = controller.listResults.where((element) => element.userId == student.id).toList();
      quizResults.sort((a, b) => (b.startAt ?? Timestamp.now()).compareTo(a.startAt ?? Timestamp.now()));

      if (quizResults.isEmpty) {
        List rows = [studentCount, (student.name ?? ''), '', '', '', '', '', '', '0'];
        sheet.appendRow(rows.map((row) => excel_package.TextCellValue(row.toString())).toList());
        var cell1 = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowCount + 1));
        cell1.cellStyle = excel_package.CellStyle(fontSize: 10, bold: true);
        var cell2 = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowCount + 1));
        cell2.cellStyle = excel_package.CellStyle(fontSize: 10, bold: true);
        rowCount++;
      } else {
        for (var i = 0; i < quizResults.length; i++) {
          QuizResultModel result = quizResults[i];
          List rows = [
            i == 0 ? studentCount : '',
            i == 0 ? (student.name ?? '') : '',
            (result.markPercentage ?? 0).toStringAsFixed(0),
            result.status == QuizResultStatus.finish ? quizResultPassingStatusRequest(result.passingStatus) : '',
            AppHelper.dateFormat(timestamp: result.startAt, format: 'dd/MM/yyyy HH:mm'),
            AppHelper.dateFormat(timestamp: result.finishAt, format: 'dd/MM/yyyy HH:mm'),
            '${(result.timeSpent! / 60).toStringAsFixed(0)} Minute',
            '${result.suspiciousAttempted ?? 0}',
            quizResults.length.toString(),
          ];
          sheet.appendRow(rows.map((row) => excel_package.TextCellValue(row.toString())).toList());
          rowCount++;
          var cell = sheet.cell(excel_package.CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowCount));
          cell.cellStyle = excel_package.CellStyle(backgroundColorHex: excel_package.ExcelColor.fromHexString(result.status == QuizResultStatus.finish ? (result.passingStatus == QuizResultPassingStatus.passed ? '#00ff00' : '#ff0000') : '#ffffff'));
        }
      }
      studentCount++;
    }

    for (var i = 0; i < headers.length; i++) {
      sheet.setColumnAutoFit(i);
    }

    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    var fileBytes = excel.encode();

    if (fileBytes == null) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('excel_encoding_failed').toSentenceCase());
      }
      return;
    }

    // Convert List<int> to Uint8List
    Uint8List uint8list = Uint8List.fromList(fileBytes);

    if (kIsWeb) {
      await FileSaver.instance.saveFile(
        name: '${fileName}_${classroom?.name}_${quiz?.title}',
        bytes: uint8list,
        fileExtension: 'xlsx',
        mimeType: MimeType.microsoftExcel,
      );
    } else {
      final saveAs = await FileSaver.instance.saveAs(
        name: '${fileName}_${classroom?.name}_${quiz?.title}',
        bytes: uint8list,
        fileExtension: 'xlsx',
        mimeType: MimeType.microsoftExcel,
      );
    }

    setState(() => isExporting = false);
  }

  Map<String, double> get baseColumnWidths => {
    'no': 50.0,
    'mark': 80.0,
    'passingStatus': 100.0,
    'startTime': 120.0,
    'finishTime': 120.0,
    'timeSpent': 100.0,
    'suspicious': 100.0,
    'attempts': 80.0,
    'actions': 60.0,
  };

  static const double baseStudentWidth = 150.0;

  Map<String, double> getColumnWidths(double availableWidth) {
    final totalBaseWidth = baseColumnWidths.values.reduce((a, b) => a + b) + baseStudentWidth;
    if (availableWidth <= totalBaseWidth) {
      return {
        ...baseColumnWidths,
        'student': baseStudentWidth,
      };
    }
    final scalingFactor = availableWidth / totalBaseWidth;
    final scaledWidths = <String, double>{};
    baseColumnWidths.forEach((key, value) {
      scaledWidths[key] = value * scalingFactor;
    });
    scaledWidths['student'] = baseStudentWidth * scalingFactor;
    return scaledWidths;
  }

  Widget _buildHeader(Map<String, double> columnWidths) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: columnWidths['no'],
          child: Padding(
            padding: const EdgeInsets.all(5.0),
            child: Center(
              child: Text(
                'No',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
              ),
            ),
          ),
        ),
        SizedBox(
          width: columnWidths['student'],
          child: Padding(
            padding: const EdgeInsets.all(5.0),
            child: GestureDetector(
              onTap: () => controller.toggleSort(ResultSortBy.totalMark),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Student',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    controller.sortBy.value == ResultSortBy.totalMark ? (controller.sortAscending.value ? Icons.arrow_upward : Icons.arrow_downward) : Icons.sort,
                    color: Colors.white,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          width: columnWidths['mark'],
          child: Padding(
            padding: const EdgeInsets.all(5.0),
            child: GestureDetector(
              onTap: () => controller.toggleSort(ResultSortBy.totalMark),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Mark (%)',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    controller.sortBy.value == ResultSortBy.totalMark ? (controller.sortAscending.value ? Icons.arrow_upward : Icons.arrow_downward) : Icons.sort,
                    color: Colors.white,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          width: columnWidths['passingStatus'],
          child: Padding(
            padding: const EdgeInsets.all(5.0),
            child: GestureDetector(
              onTap: () => controller.toggleSort(ResultSortBy.passingStatus),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Passing Status',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    controller.sortBy.value == ResultSortBy.passingStatus ? (controller.sortAscending.value ? Icons.arrow_upward : Icons.arrow_downward) : Icons.sort,
                    color: Colors.white,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          width: columnWidths['startTime'],
          child: Padding(
            padding: const EdgeInsets.all(5.0),
            child: GestureDetector(
              onTap: () => controller.toggleSort(ResultSortBy.startDate),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Start Time',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    controller.sortBy.value == ResultSortBy.startDate ? (controller.sortAscending.value ? Icons.arrow_upward : Icons.arrow_downward) : Icons.sort,
                    color: Colors.white,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          width: columnWidths['finishTime'],
          child: Padding(
            padding: const EdgeInsets.all(5.0),
            child: GestureDetector(
              onTap: () => controller.toggleSort(ResultSortBy.finishDate),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Finish Time',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    controller.sortBy.value == ResultSortBy.finishDate ? (controller.sortAscending.value ? Icons.arrow_upward : Icons.arrow_downward) : Icons.sort,
                    color: Colors.white,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          width: columnWidths['timeSpent'],
          child: Padding(
            padding: const EdgeInsets.all(5.0),
            child: GestureDetector(
              onTap: () => controller.toggleSort(ResultSortBy.timeSpent),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Time Spent',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    controller.sortBy.value == ResultSortBy.timeSpent ? (controller.sortAscending.value ? Icons.arrow_upward : Icons.arrow_downward) : Icons.sort,
                    color: Colors.white,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          width: columnWidths['suspicious'],
          child: Padding(
            padding: const EdgeInsets.all(5.0),
            child: GestureDetector(
              onTap: () => controller.toggleSort(ResultSortBy.suspiciousAttempt),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Suspicious',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    controller.sortBy.value == ResultSortBy.suspiciousAttempt ? (controller.sortAscending.value ? Icons.arrow_upward : Icons.arrow_downward) : Icons.sort,
                    color: Colors.white,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          width: columnWidths['attempts'],
          child: Padding(
            padding: const EdgeInsets.all(5.0),
            child: GestureDetector(
              onTap: () => controller.toggleSort(ResultSortBy.numberOfAttempts),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Attempts',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    controller.sortBy.value == ResultSortBy.numberOfAttempts ? (controller.sortAscending.value ? Icons.arrow_upward : Icons.arrow_downward) : Icons.sort,
                    color: Colors.white,
                    size: 16,
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(
          width: columnWidths['actions'],
          child: Padding(
            padding: const EdgeInsets.all(5.0),
            child: Text(
              'Actions',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRow(Map<String, dynamic> rowData, int index, Map<String, double> columnWidths) {
    final student = rowData['student'] as UserModel;
    final result = rowData['result'] as QuizResultModel?;
    final rowSpan = rowData['rowSpan'] as int;
    final studentCount = rowData['studentCount'] as int;
    final isFirstAttempt = rowData['isFirstAttempt'] as bool;

    return Container(
      padding: EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05))),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: columnWidths['no'],
            child: Padding(
              padding: const EdgeInsets.all(5.0),
              child: Center(
                child: isFirstAttempt
                    ? Text(
                        '$studentCount',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis,
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ),
          SizedBox(
            width: columnWidths['student'],
            child: Padding(
              padding: const EdgeInsets.all(5.0),
              child: isFirstAttempt
                  ? Row(
                      children: [
                        ClipOval(
                          child: SizedBox(
                            width: 30,
                            height: 30,
                            child: ImageWidget(
                              imageUrl: student.image,
                              width: 30,
                              height: 30,
                              borderRadius: 30,
                              initialFontSize: 11,
                              initial: AppHelper.getInitials(student.name),
                              bgColor: AppHelper.getBgImageColor(student.id),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            student.name ?? 'Unknown',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ),
          SizedBox(
            width: columnWidths['mark'],
            child: Padding(
              padding: const EdgeInsets.all(5.0),
              child: Text(
                result != null ? (result.markPercentage ?? 0).toStringAsFixed(1) : '',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          SizedBox(
            width: columnWidths['passingStatus'],
            child: Padding(
              padding: const EdgeInsets.all(5.0),
              child: Text(
                result != null && result.status == QuizResultStatus.finish ? (!(result.isValidated ?? false) ? 'Need Validation' : (result.passingStatus == QuizResultPassingStatus.passed ? 'Passed' : 'Failed')) : '',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500, fontStyle: FontStyle.italic),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          SizedBox(
            width: columnWidths['startTime'],
            child: Padding(
              padding: const EdgeInsets.all(5.0),
              child: Text(
                result != null ? AppHelper.dateFormat(timestamp: result.startAt, format: 'dd/MM/yyyy HH:mm') : '',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          SizedBox(
            width: columnWidths['finishTime'],
            child: Padding(
              padding: const EdgeInsets.all(5.0),
              child: Text(
                result != null && result.finishAt != null ? AppHelper.dateFormat(timestamp: result.finishAt, format: 'dd/MM/yyyy HH:mm') : '',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          SizedBox(
            width: columnWidths['timeSpent'],
            child: Padding(
              padding: const EdgeInsets.all(5.0),
              child: Text(
                result != null ? '${(result.timeSpent! / 60).toStringAsFixed(0)} Min' : '',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          SizedBox(
            width: columnWidths['suspicious'],
            child: Padding(
              padding: const EdgeInsets.all(5.0),
              child: Text(
                result != null ? '${result.suspiciousAttempted ?? 0}' : '',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          SizedBox(
            width: columnWidths['attempts'],
            child: Padding(
              padding: const EdgeInsets.all(5.0),
              child: Text(
                result != null ? '$rowSpan' : '0',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w400),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          SizedBox(
            width: columnWidths['actions'],
            child: Padding(
              padding: const EdgeInsets.all(5.0),
              child: result != null
                  ? PopupMenuButton<String>(
                      icon: const Icon(Remix.more_2_line, size: 20),
                      onSelected: (value) async {
                        if (value == 'details') {
                          AppModal.show(
                            context: context,
                            builder: (context) {
                              return resultDetail(result: result);
                            },
                          );
                        } else if (value == 'statistic') {
                          await AppRoutes.pushScreen(
                            context: context,
                            child: QuizResultStatisticScreen(result: result, student: student),
                          );
                        } else if (value == 'validate') {
                          await AppRoutes.pushScreen(
                            context: context,
                            child: QuizResultValidationScreen(result: result, student: student),
                          );
                        } else if (value == 'reset') {
                          AppDialog.show(
                            context: context,
                            title: AppHelper.translate('reset').toTitleCase(),
                            content: AppHelper.translate('are_you_sure_want_to_reset').toSentenceCase(),
                            onConfirm: () {
                              controller.resetResult(result: result);
                            },
                          );
                        }
                      },
                      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                        if (result.status == QuizResultStatus.finish && !(result.isValidated ?? false))
                          PopupMenuItem<String>(
                            value: 'validate',
                            child: Row(
                              children: [
                                const Icon(Remix.check_line),
                                const SizedBox(width: 8),
                                Text(AppHelper.translate('validate').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500)),
                              ],
                            ),
                          ),
                        PopupMenuItem<String>(
                          value: 'details',
                          child: Row(
                            children: [
                              const Icon(Remix.eye_line),
                              const SizedBox(width: 8),
                              Text(AppHelper.translate('details').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'statistic',
                          child: Row(
                            children: [
                              const Icon(Remix.bar_chart_2_line),
                              const SizedBox(width: 8),
                              Text(AppHelper.translate('statistic').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500)),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'reset',
                          child: Row(
                            children: [
                              const Icon(Remix.close_circle_line),
                              const SizedBox(width: 8),
                              Text(AppHelper.translate('reset').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
                            ],
                          ),
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        backgroundColor: Theme.of(context).cardColor,
        appBar: AppBar(
          centerTitle: true,
          title: Text(
            AppHelper.translate('quiz_result').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 1, fontWeight: FontWeight.w700),
          ),
          actions: [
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
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: _buildResultsTable(context)),
            Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('${AppHelper.translate('show_entries').toSentenceCase()} 1 to ${controller.listStudent.length.toString()} of ${controller.listStudent.length.toString()}'),
                  const SizedBox.shrink(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultsTable(BuildContext context) {
    if (controller.firstLoading.value) {
      return LoadingAnimationWidget();
    }

    if (controller.listStudent.isEmpty) {
      return Center(child: Text(AppHelper.translate('no_student_available').toTitleCase()));
    }

    List<Map<String, dynamic>> tableRows = [];
    int studentCount = 1;

    for (UserModel student in controller.listStudent) {
      List<QuizResultModel> quizResults = controller.listResults.where((element) => element.userId == student.id).toList();
      quizResults.sort((a, b) => (b.startAt ?? Timestamp.now()).compareTo(a.startAt ?? Timestamp.now()));

      if (quizResults.isEmpty) {
        tableRows.add({
          'student': student,
          'result': null,
          'rowSpan': 1,
          'studentCount': studentCount,
          'isFirstAttempt': true,
        });
        studentCount++;
      } else {
        for (int i = 0; i < quizResults.length; i++) {
          tableRows.add({
            'student': student,
            'result': quizResults[i],
            'rowSpan': quizResults.length,
            'studentCount': studentCount,
            'isFirstAttempt': i == 0,
          });
        }
        studentCount++;
      }
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;
        final columnWidths = getColumnWidths(availableWidth);

        return CustomScrollView(
          slivers: [
            SliverPersistentHeader(
              pinned: true,
              delegate: _SliverHeaderDelegate(
                minHeight: 48.0,
                maxHeight: 48.0,
                child: Container(
                  color: Theme.of(context).primaryColor,
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                      dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
                    ),
                    child: SingleChildScrollView(
                      controller: headerScrollController,
                      scrollDirection: Axis.horizontal,
                      child: _buildHeader(columnWidths),
                    ),
                  ),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(
                  dragDevices: {PointerDeviceKind.touch, PointerDeviceKind.mouse},
                ),
                child: SingleChildScrollView(
                  controller: contentScrollController,
                  scrollDirection: Axis.horizontal,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: tableRows.asMap().entries.map((entry) {
                      final index = entry.key;
                      final rowData = entry.value;
                      return _buildRow(rowData, index, columnWidths);
                    }).toList(),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget resultDetail({required QuizResultModel? result}) {
    return Container(
      padding: EdgeInsets.all(kSpacing),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(kSpacing),
      ),
      constraints: BoxConstraints(
        maxWidth: 500,
        maxHeight: 350,
      ),
      child: result == null
          ? Text(AppHelper.translate('no_result_available').toTitleCase())
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text((result.markPercentage ?? 0).toStringAsFixed(1), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 34, fontWeight: FontWeight.w700)),
                Text('${(result.totalMark ?? 0).toStringAsFixed(1)}/${(result.maxMark ?? 0).toStringAsFixed(1)}', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
                if (result.status == QuizResultStatus.finish) ...[
                  Container(
                    padding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    decoration: BoxDecoration(
                      color: result.passingStatus == QuizResultPassingStatus.passed ? Colors.green : Colors.redAccent,
                      borderRadius: BorderRadiusGeometry.circular(20),
                    ),
                    child: Text(result.passingStatus == QuizResultPassingStatus.passed ? AppHelper.translate('passed').toSentenceCase() : AppHelper.translate('failed').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white, fontSize: 12)),
                  ),
                ] else ...[
                  Container(
                    padding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                    decoration: BoxDecoration(
                      color: Colors.amber,
                      borderRadius: BorderRadiusGeometry.circular(20),
                    ),
                    child: Text(result.status == QuizResultStatus.progress ? AppHelper.translate('on_progress').toSentenceCase() : AppHelper.translate('pending').toSentenceCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white, fontSize: 12)),
                  ),
                ],
                Divider(height: 30, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                infoRow(
                  title: 'Start At',
                  description: AppHelper.dateFormat(timestamp: result.startAt, format: 'dd MMMM yyyy hh:mm a'),
                ),
                if (result.finishAt != null)
                  infoRow(
                    title: 'Finish At',
                    description: AppHelper.dateFormat(timestamp: result.finishAt, format: 'dd MMMM yyyy hh:mm a'),
                  ),
                infoRow(title: 'Time Spent', description: AppHelper.formatCountDown(result.timeSpent ?? 0)),
                infoRow(title: 'Attempt', description: '${(result.answers ?? []).length} questions'),
                infoRow(title: 'Suspicious', description: '${result.suspiciousAttempted ?? 0}'),
              ],
            ),
    );
  }

  Widget infoRow({required String title, required String description}) => Row(
    mainAxisSize: MainAxisSize.max,
    mainAxisAlignment: MainAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.all(5),
        child: Text(title, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
      ),
      Padding(
        padding: const EdgeInsets.all(5),
        child: Text(': $description', style: Theme.of(context).textTheme.bodyMedium?.copyWith()),
      ),
    ],
  );
}

class _SliverHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double minHeight;
  final double maxHeight;
  final Widget child;

  _SliverHeaderDelegate({
    required this.minHeight,
    required this.maxHeight,
    required this.child,
  });

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return child;
  }

  @override
  double get minExtent => minHeight;

  @override
  double get maxExtent => maxHeight;

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) => true;
}
