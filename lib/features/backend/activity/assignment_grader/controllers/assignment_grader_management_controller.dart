import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:screenshot/screenshot.dart';
import 'package:file_saver/file_saver.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/assignment_grader_submission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:pdf/pdf.dart';
import 'package:archive/archive.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class AssignmentGraderManagementController extends GetxController {
  final Activity activity;
  final String classroomId;
  final String programId;
  AssignmentGraderManagementController({
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  final UserController userController = Get.find<UserController>();
  final FirestoreReferences _firestoreRef = Get.find<FirestoreReferences>();
  final RxList<AssignmentGraderSubmissionModel> submissions = <AssignmentGraderSubmissionModel>[].obs;
  final RxBool isLoading = false.obs;
  final RxString errorMessage = ''.obs;
  final RxBool allowSubmission = false.obs;
  final students = RxList<UserModel>();
  final ScreenshotController screenshotController = ScreenshotController();
  final TextEditingController renameController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();

  @override
  void onInit() {
    super.onInit();
    if (activity.type != ActivityType.assignmentGrader) {
      errorMessage.value = AppHelper.translate("invalid_assignment_type");
      return;
    }
    allowSubmission.value = activity.aiAllowAssignmentGraderSubmission ?? true;
    renameController.text = activity.title;
    descriptionController.text = activity.briefDescription ?? '';
    loadSubmissions();
    loadStudents();
  }

  @override
  void dispose() {
    renameController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  Future<void> loadStudents() async {
    try {
      students.assignAll(await UserService.getStudentByClass(classroomId));
      students.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
    } catch (e) {
      errorMessage.value = AppHelper.translate("error_loading_submissions", args: [e.toString()]);
    }
  }

  Future<void> loadSubmissions() async {
    try {
      final submissionSnapshot = await _firestoreRef.assignmentGraderSubmissionsRef.where('assignment_id', isEqualTo: activity.id).where('classroom_id', isEqualTo: classroomId).get();
      submissions.value = submissionSnapshot.docs.map((doc) => AssignmentGraderSubmissionModel.fromFirestore(doc)).toList();
    } catch (e) {
      errorMessage.value = AppHelper.translate("error_loading_submissions", args: [e.toString()]);
    }
  }

  Future<void> updateSubmissionStatus(bool value, BuildContext context) async {
    if (!isTeacherOrAdmin()) {
      errorMessage.value = AppHelper.translate("only_teacher_admin_update_status");
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
      return;
    }

    isLoading.value = true;
    try {
      await _firestoreRef.activityRef.doc(activity.id).update({
        'aiAllowAssignmentGraderSubmission': value,
      });
      allowSubmission.value = value;
      updateActivity(activity.copyWith(aiAllowAssignmentGraderSubmission: value));
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate(value ? 'submissions_enabled' : 'submissions_disabled'));
      }
    } catch (e) {
      errorMessage.value = AppHelper.translate("error_updating_submission_status", args: [e.toString()]);
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteSubmission(AssignmentGraderSubmissionModel submission, BuildContext context) async {
    if (!isTeacherOrAdmin()) {
      errorMessage.value = AppHelper.translate("only_teacher_admin_delete_submissions");
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
      return;
    }
    isLoading.value = true;
    try {
      await _firestoreRef.assignmentGraderSubmissionsRef.doc(submission.id).delete();
      if (submission.fileUrl != null && submission.fileUrl!.isNotEmpty) {
        try {
          await FirebaseStorage.instance.refFromURL(submission.fileUrl!).delete();
        } catch (e) {
          debugPrint('Error deleting file ${submission.fileUrl}: $e');
        }
      }
      submissions.removeWhere((s) => s.id == submission.id);
    } catch (e) {
      errorMessage.value = AppHelper.translate("error_deleting_submission", args: [e.toString()]);
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteAllSubmissions(BuildContext context) async {
    if (!isTeacherOrAdmin()) {
      errorMessage.value = AppHelper.translate("only_teacher_admin_delete_submissions");
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
      return;
    }

    bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(AppHelper.translate("confirm_deletion"), style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 18, fontWeight: FontWeight.bold)),
        content: Text(
          AppHelper.translate("confirm_delete_all_submissions"),
          style: Theme.of(context).textTheme.bodySmall,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppHelper.translate("cancel"), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(AppHelper.translate("delete"), style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    isLoading.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      final submissionSnapshot = await _firestoreRef.assignmentGraderSubmissionsRef.where('assignment_id', isEqualTo: activity.id).get();
      for (var doc in submissionSnapshot.docs) {
        batch.delete(doc.reference);
        final data = doc.data() as Map<String, dynamic>;
        final fileUrl = data['file_url'] as String?;
        if (fileUrl != null && fileUrl.isNotEmpty) {
          try {
            await FirebaseStorage.instance.refFromURL(fileUrl).delete();
          } catch (e) {
            debugPrint('Error deleting file $fileUrl: $e');
          }
        }
      }
      await batch.commit();
      submissions.clear();
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate("all_submissions_deleted"));
      }
    } catch (e) {
      errorMessage.value = AppHelper.translate("error_deleting_submissions", args: [e.toString()]);
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
    } finally {
      isLoading.value = false;
    }
  }

  List<pw.TextSpan> _parseInlineMarkdown(String text) {
    final spans = <pw.TextSpan>[];
    final regex = RegExp(r'(\*\*|__)(.*?)\1|(\*|_)(.*?)\3');
    int lastEnd = 0;

    for (final match in regex.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(pw.TextSpan(text: text.substring(lastEnd, match.start)));
      }

      if (match.group(1) != null) {
        spans.add(
          pw.TextSpan(
            text: match.group(2),
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
        );
      } else if (match.group(3) != null) {
        spans.add(
          pw.TextSpan(
            text: match.group(4),
            style: pw.TextStyle(fontStyle: pw.FontStyle.italic),
          ),
        );
      }

      lastEnd = match.end;
    }

    if (lastEnd < text.length) {
      spans.add(pw.TextSpan(text: text.substring(lastEnd)));
    }

    return spans;
  }

  Future<Uint8List> _generateSubmissionPdf(String feedback, AssignmentGraderSubmissionModel submission) async {
    final pdf = pw.Document();
    final List<pw.Widget> contentWidgets = [];
    final List<List<String>> tableRows = [];
    List<String>? headerRow;
    bool inTable = false;

    contentWidgets.add(
      pw.Text(
        AppHelper.translate("assignment_grader_report"),
        style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold),
      ),
    );
    contentWidgets.add(pw.SizedBox(height: 10));

    final student = students.firstWhereOrNull((e) => e.id == submission.userId);
    contentWidgets.add(
      pw.Text(
        AppHelper.translate("submission_from", args: [student?.name ?? AppHelper.translate("unknown")]),
        style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
      ),
    );
    contentWidgets.add(pw.SizedBox(height: 10));

    if (submission.content != null && submission.content!.isNotEmpty) {
      final paragraphs = submission.content!.split('\n\n');
      for (var paragraph in paragraphs) {
        contentWidgets.add(
          pw.Paragraph(
            text: paragraph.trim(),
            style: const pw.TextStyle(fontSize: 12),
          ),
        );
        contentWidgets.add(pw.SizedBox(height: 8));
      }
    }
    contentWidgets.add(pw.SizedBox(height: 20));

    contentWidgets.add(
      pw.Text(
        AppHelper.translate("feedback"),
        style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
      ),
    );
    contentWidgets.add(pw.SizedBox(height: 10));

    for (var line in feedback.split('\n')) {
      line = line.trim();
      if (line.startsWith('# ')) {
        contentWidgets.add(
          pw.Text(
            line.replaceFirst('# ', ''),
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
          ),
        );
        contentWidgets.add(pw.SizedBox(height: 8));
      } else if (line.startsWith('## ')) {
        contentWidgets.add(
          pw.Text(
            line.replaceFirst('## ', ''),
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
        );
        contentWidgets.add(pw.SizedBox(height: 8));
      } else if (line.startsWith('|') && line.endsWith('|')) {
        if (line.contains('---')) {
          inTable = true;
          continue;
        }
        if (!inTable && headerRow == null) {
          headerRow = line.substring(1, line.length - 1).split('|').map((e) => e.trim()).toList();
        } else if (inTable) {
          final cells = line.substring(1, line.length - 1).split('|').map((e) => e.trim()).toList();
          tableRows.add(cells);
        }
      } else if (line.isNotEmpty && !inTable) {
        if (line.startsWith('☐')) {
          final text = line.substring(2).trim();
          contentWidgets.add(
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Padding(
                  padding: const pw.EdgeInsets.only(left: 10, right: 5),
                  child: pw.Text('☐', style: const pw.TextStyle(fontSize: 12)),
                ),
                pw.Flexible(
                  child: pw.RichText(
                    text: pw.TextSpan(
                      children: _parseInlineMarkdown(text),
                      style: const pw.TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          );
        } else {
          contentWidgets.add(
            pw.RichText(
              text: pw.TextSpan(
                children: _parseInlineMarkdown(line),
                style: const pw.TextStyle(fontSize: 12),
              ),
            ),
          );
        }
        contentWidgets.add(pw.SizedBox(height: 4));
      }
    }

    if (tableRows.isNotEmpty && headerRow != null) {
      int maxColumns = headerRow.length;
      for (var row in tableRows) {
        while (row.length < maxColumns) {
          row.add('');
        }
      }

      final columnWidths = <int, pw.TableColumnWidth>{};
      for (int i = 0; i < maxColumns; i++) {
        columnWidths[i] = const pw.FlexColumnWidth(1);
      }

      contentWidgets.add(
        pw.Table(
          border: pw.TableBorder.all(),
          columnWidths: columnWidths,
          children: [
            pw.TableRow(
              decoration: pw.BoxDecoration(color: PdfColors.grey300),
              children: headerRow
                  .map(
                    (cell) => pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Text(
                        cell.isEmpty ? ' ' : cell,
                        style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                      ),
                    ),
                  )
                  .toList(),
            ),
            ...tableRows.map(
              (row) => pw.TableRow(
                children: row
                    .map(
                      (cell) => pw.Padding(
                        padding: const pw.EdgeInsets.all(4),
                        child: pw.RichText(
                          text: pw.TextSpan(
                            children: _parseInlineMarkdown(cell.isEmpty ? ' ' : cell),
                            style: const pw.TextStyle(fontSize: 10),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      );
      contentWidgets.add(pw.SizedBox(height: 10));
    }

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) => contentWidgets,
      ),
    );

    return await pdf.save();
  }

  Future<void> downloadAllSubmissions(BuildContext context) async {
    if (submissions.isEmpty) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate("no_submissions_to_download"));
      }
      return;
    }

    try {
      final archive = Archive();
      for (var submission in submissions) {
        if (submission.feedback != null && submission.feedback!.isNotEmpty) {
          final pdfBytes = await _generateSubmissionPdf(submission.feedback!, submission);
          final student = students.firstWhereOrNull((e) => e.id == submission.userId);
          final fileName = 'feedback_${student?.name ?? 'unknown'}_${DateTime.now().millisecondsSinceEpoch}.pdf';
          archive.addFile(ArchiveFile(fileName, pdfBytes.length, pdfBytes));
        }
      }

      if (archive.isEmpty) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate("no_submissions_feedback_download"));
        }
        return;
      }

      final zipEncoder = ZipEncoder();
      final zipBytes = zipEncoder.encode(archive);
      if (zipBytes != null) {
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: 'submissions_${activity.title}_${DateTime.now().millisecondsSinceEpoch}',
            bytes: Uint8List.fromList(zipBytes),
            fileExtension: 'zip',
            mimeType: MimeType.other,
          );
        } else {
          final saveAs = await FileSaver.instance.saveAs(
            name: 'submissions_${activity.title}_${DateTime.now().millisecondsSinceEpoch}',
            bytes: Uint8List.fromList(zipBytes),
            fileExtension: 'zip',
            mimeType: MimeType.other,
          );

          if (saveAs == null) return;
        }

        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate("all_submissions_downloaded_zip"));
        }
      } else {
        throw Exception(AppHelper.translate("failed_encode_zip"));
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate("failed_download_submissions", args: [e.toString()]));
      }
    }
  }

  bool isTeacherOrAdmin() {
    final user = userController.userData.value;
    return user != null && (user.role == 'teacher' || user.role == 'admin');
  }

  String getAssignmentUrl() {
    return '${AppHelper.getFullDomainSchema()}${AppUrl.classroom}/$classroomId/study-program/$programId?activity=${activity.id}';
  }

  Future<void> copyLinkToClipboard(BuildContext context) async {
    await Clipboard.setData(ClipboardData(text: getAssignmentUrl()));
    if (context.mounted) {
      AppSnackbar.success(context, AppHelper.translate("link_copied"));
    }
  }

  Future<void> saveQrAsPng(BuildContext context) async {
    if (!allowSubmission.value) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate("submissions_not_allowed"));
      }
      return;
    }

    isLoading.value = true;
    try {
      final image = await screenshotController.capture();
      if (image != null) {
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: 'qr_code_${DateTime.now().millisecondsSinceEpoch}',
            bytes: image,
            fileExtension: 'png',
            mimeType: MimeType.png,
          );
        } else {
          final saveAs = await FileSaver.instance.saveAs(
            name: 'qr_code_${DateTime.now().millisecondsSinceEpoch}',
            bytes: image,
            fileExtension: 'png',
            mimeType: MimeType.png,
          );

          if (saveAs == null) return;
        }

        if (context.mounted) {
          AppSnackbar.success(context, AppHelper.translate("qr_saved"));
        }
      } else {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate("qr_capture_failed"));
        }
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate("error_saving_qr", args: [e.toString()]));
      }
    } finally {
      isLoading.value = false;
    }
  }

  void updateActivity(Activity newActivity) {
    update();
  }
}
