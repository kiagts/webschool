import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student_marks/student_marks_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class StudentMarksFormController extends GetxController {
  final ClassroomModel classroom;
  final SubjectModel subject;
  final StudentMarksModel? initialMark;
  final String teacherId;
  final BuildContext context;

  StudentMarksFormController({
    required this.classroom,
    required this.subject,
    this.initialMark,
    required this.context,
    required this.teacherId,
  });

  final firestoreRefs = FirestoreReferences.instance;
  final institutionSettingController = Get.find<InstitutionSettingController>();
  String? runningYear;
  Rxn<UserModel> get user => Get.find<UserController>().userData;

  final listStudent = RxList<UserModel>();

  // Text Editing Controllers
  final titleTX = TextEditingController();
  final descriptionTX = TextEditingController();
  final maxScoreTX = TextEditingController(text: '100');
  final weightTX = TextEditingController(text: '100'); // Assuming 100%
  final singleNoteTX = TextEditingController();

  // Reactive String Variables for UI updates
  final titleRx = ''.obs;
  final descriptionRx = ''.obs;
  final maxScoreRx = '100'.obs;
  final weightRx = '100'.obs;

  final selectedMarkType = Rxn<MarkType>();

  // Structure: { studentId: { 'score': 85.0, 'note': 'Good job' } }
  final studentMarksStatus = RxMap<String, Map<String, dynamic>>();

  final isLoading = RxBool(false);
  final saving = RxBool(false);
  final firstLoading = RxBool(true);
  final dateTime = Rxn<Timestamp>();
  final isAdmin = RxBool(false);

  CollectionReference get marksRef => firestoreRefs.studentMarksRef;

  @override
  void onInit() {
    super.onInit();
    initData();
  }

  void initData() async {
    try {
      firstLoading.value = true;
      isLoading.value = true;
      runningYear = institutionSettingController.schoolSetting.value?.runningYear;
      isAdmin.value = user.value?.role == 'admin';

      await getStudent();

      if (initialMark != null) {
        titleTX.text = initialMark!.title ?? '';
        titleRx.value = titleTX.text;

        descriptionTX.text = initialMark!.description ?? '';
        descriptionRx.value = descriptionTX.text;

        maxScoreTX.text = initialMark!.maxScore.toInt().toString();
        maxScoreRx.value = maxScoreTX.text;

        weightTX.text = initialMark!.weight.toInt().toString();
        weightRx.value = weightTX.text;

        selectedMarkType.value = initialMark!.markType;
        dateTime.value = initialMark!.dateTime;

        if (initialMark!.marksData != null) {
          studentMarksStatus.value = Map<String, Map<String, dynamic>>.from(
            initialMark!.marksData!.map(
              (key, value) => MapEntry(
                key,
                value is Map ? Map<String, dynamic>.from(value) : {'score': null, 'note': ''},
              ),
            ),
          );
        }
      } else {
        dateTime.value = Timestamp.fromDate((await AppService.getInternetTime() ?? DateTime.now()));
      }
    } catch (e) {
      debugPrint('Error in initData: $e');
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  Future<void> getStudent() async {
    try {
      listStudent.value = await UserService.getStudentByClass(classroom.id ?? 'xxx');
      listStudent.sort((a, b) => (a.name?.toLowerCase() ?? '').compareTo(b.name?.toLowerCase() ?? ''));

      if (initialMark == null) {
        for (var student in listStudent) {
          studentMarksStatus[student.id ?? ''] = {'score': null, 'note': ''};
        }
      } else {
        // Ensure all current students are in the map even if they weren't graded previously
        for (var student in listStudent) {
          if (!studentMarksStatus.containsKey(student.id)) {
            studentMarksStatus[student.id ?? ''] = {'score': null, 'note': ''};
          }
        }
      }
    } catch (e) {
      debugPrint('Error fetching students: $e');
    }
  }

  Future<void> deleteMark(BuildContext context) async {
    if (initialMark == null || saving.value) return;
    try {
      saving.value = true;
      await marksRef.doc(initialMark!.id).delete();
      AppSnackbar.success(context, AppHelper.translate('data_deleted_successfully'));
      if (context.mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Error deleting mark: $e');
      AppSnackbar.error(context, AppHelper.translate('error_deleting_data'));
    } finally {
      saving.value = false;
    }
  }

  // Updated to accept and update the RxString directly
  void editTextInput(BuildContext context, {required TextEditingController controller, required String title, bool isNumeric = false, required RxString rxValue}) {
    AppModal.show(
      context: context,
      builder: (p0) => inputSheet(
        title: title.toTitleCase(),
        controller: controller,
        isNumeric: isNumeric,
        onSubmit: () {
          rxValue.value = controller.text; // Updates the UI reactively
          Navigator.pop(p0);
        },
      ),
    );
  }

  Future<void> selectDateTime(BuildContext context) async {
    final now = dateTime.value?.toDate() ?? DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365)),
    );
    if (date == null) return;

    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(now));
    if (time == null) return;

    final newDateTime = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    dateTime.value = Timestamp.fromDate(newDateTime);
  }

  void updateStudentScore(String studentId, String scoreStr) {
    if (scoreStr.isEmpty) {
      studentMarksStatus[studentId]?['score'] = null;
    } else {
      double? parsedScore = double.tryParse(scoreStr);
      if (parsedScore != null) {
        studentMarksStatus[studentId]?['score'] = parsedScore;
      }
    }
  }

  void updateStudentNote(BuildContext parentContext, String? studentId, String note) {
    if (studentId == null) return;
    studentMarksStatus[studentId]?['note'] = note;
    studentMarksStatus.refresh();
  }

  Future<void> saveMarks(BuildContext context) async {
    if (saving.value) return;

    if (titleTX.text.trim().isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('title_is_required'));
      return;
    }

    if (selectedMarkType.value == null) {
      AppSnackbar.error(context, AppHelper.translate('mark_type_required'));
      return;
    }

    double maxScore = double.tryParse(maxScoreTX.text) ?? 100.0;
    double weight = double.tryParse(weightTX.text) ?? 100.0;

    if (maxScore <= 0 || weight <= 0) {
      AppSnackbar.error(context, AppHelper.translate('max_score_and_weight_must_be_greater_than_zero'));
      return;
    }

    // Validate if any entered score exceeds max score
    for (var entry in studentMarksStatus.entries) {
      var score = entry.value['score'];
      if (score != null && score > maxScore) {
        AppSnackbar.error(context, "${AppHelper.translate('score_cannot_exceed_max_score')} ($maxScore) ${AppHelper.translate('for_some_students')}");
        return;
      }
    }

    try {
      isLoading.value = true;
      saving.value = true;
      DocumentReference ref = marksRef.doc(initialMark?.id);

      StudentMarksModel data = StudentMarksModel(
        id: ref.id,
        title: titleTX.text.trim(),
        description: descriptionTX.text.trim(),
        teacherId: teacherId,
        subjectId: subject.id ?? '',
        classroomId: classroom.id,
        markType: selectedMarkType.value,
        weight: weight,
        maxScore: maxScore,
        marksData: studentMarksStatus,
        dateTime: dateTime.value,
        runningYear: institutionSettingController.schoolSetting.value?.runningYear ?? '',
        createdAt: initialMark?.createdAt ?? Timestamp.now(),
      );

      await ref.set(data.toFirestore(), SetOptions(merge: true));
      AppSnackbar.success(context, AppHelper.translate('data_saved_successfully'));

      if (context.mounted) Navigator.pop(context, data);
    } catch (e) {
      debugPrint('Error saving marks: $e');
      AppSnackbar.error(context, AppHelper.translate('failed_to_save_data'));
    } finally {
      isLoading.value = false;
      saving.value = false;
    }
  }

  String timestampToString(Timestamp? timestamp) {
    return AppHelper.dateFormat(timestamp: timestamp ?? Timestamp.now(), format: 'yyyy-MM-dd hh:mm a');
  }

  Widget inputSheet({VoidCallback? onSubmit, required TextEditingController controller, required String title, bool isNumeric = false}) => Container(
    constraints: const BoxConstraints(maxWidth: 500),
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(kBorderRadius),
    ),
    margin: EdgeInsets.all(kSpacing),
    padding: const EdgeInsets.all(kSpacing),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: kSpacing * 2,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        TextField(
          style: AppDecoration.inputTextStyle(context),
          decoration: AppDecoration.customInputDecoration(context, hintText: AppHelper.translate('type_here').toSentenceCase()),
          controller: controller,
          maxLines: isNumeric ? 1 : 3,
          keyboardType: isNumeric ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.multiline,
          inputFormatters: isNumeric ? [FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}'))] : [],
        ),
        Align(
          alignment: Alignment.topRight,
          child: DynamicButton(
            onTap: () async {
              if (onSubmit == null) return;
              onSubmit();
            },
            builder: (isHovered) {
              return Text(
                AppHelper.translate('save').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
              );
            },
          ),
        ),
      ],
    ),
  );
}
