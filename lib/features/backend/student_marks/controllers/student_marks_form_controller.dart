import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' hide TextDirection;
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
  final weightTX = TextEditingController(text: '100');
  final singleNoteTX = TextEditingController();
  final quickFillScoreTX = TextEditingController(text: '80');

  // Persistent per-student score TextEditingControllers so filtering/scrolling never loses input
  final Map<String, TextEditingController> scoreControllers = {};

  // Reactive String Variables for UI updates
  final titleRx = ''.obs;
  final descriptionRx = ''.obs;
  final maxScoreRx = '100'.obs;
  final weightRx = '100'.obs;

  final selectedMarkType = Rxn<MarkType>();

  // Structure: { studentId: { 'score': 85.0, 'note': 'Good job' } }
  final studentMarksStatus = RxMap<String, Map<String, dynamic>>();

  // Interactive Form Filter & Search State
  final studentSearchQuery = ''.obs;
  final studentFilterMode = 'all'.obs; // 'all' | 'ungraded' | 'graded' | 'remedial' (<60%)

  final isLoading = RxBool(false);
  final saving = RxBool(false);
  final firstLoading = RxBool(true);
  final dateTime = Rxn<Timestamp>();
  final isAdmin = RxBool(false);

  CollectionReference get marksRef => firestoreRefs.studentMarksRef;

  double get currentMaxScore {
    final val = double.tryParse(maxScoreRx.value) ?? 100.0;
    return val > 0 ? val : 100.0;
  }

  Map<String, num> get liveGradeStats {
    int graded = 0;
    int ungraded = 0;
    int safe = 0; // >= 80%
    int warning = 0; // 60 - 79%
    int remedial = 0; // < 60%
    double sum = 0.0;
    double highest = 0.0;
    double lowest = currentMaxScore;

    for (final s in listStudent) {
      final raw = studentMarksStatus[s.id]?['score'];
      if (raw != null) {
        final double val = (raw as num).toDouble();
        graded++;
        sum += val;
        if (val > highest) highest = val;
        if (val < lowest) lowest = val;

        final double pct = (val / currentMaxScore) * 100.0;
        if (pct >= 80) {
          safe++;
        } else if (pct >= 60) {
          warning++;
        } else {
          remedial++;
        }
      } else {
        ungraded++;
      }
    }

    if (graded == 0) lowest = 0.0;
    final double avg = graded > 0 ? sum / graded : 0.0;

    return {
      'graded': graded,
      'ungraded': ungraded,
      'safe': safe,
      'warning': warning,
      'remedial': remedial,
      'average': avg,
      'highest': highest,
      'lowest': lowest,
    };
  }

  List<UserModel> get filteredStudents {
    final q = studentSearchQuery.value.trim().toLowerCase();
    final f = studentFilterMode.value;
    final max = currentMaxScore;

    return listStudent.where((student) {
      final sid = student.id ?? '';
      final data = studentMarksStatus[sid] ?? {};
      final score = data['score'];
      final note = (data['note'] ?? '').toString().toLowerCase();

      if (q.isNotEmpty) {
        final nameMatch = (student.name ?? '').toLowerCase().contains(q);
        if (!nameMatch && !note.contains(q)) return false;
      }

      if (f == 'ungraded') return score == null;
      if (f == 'graded') return score != null;
      if (f == 'remedial') {
        if (score == null) return false;
        final pct = ((score as num).toDouble() / max) * 100.0;
        return pct < 60.0;
      }
      return true;
    }).toList();
  }

  @override
  void onInit() {
    super.onInit();
    initData();
  }

  @override
  void onClose() {
    for (final c in scoreControllers.values) {
      c.dispose();
    }
    titleTX.dispose();
    descriptionTX.dispose();
    maxScoreTX.dispose();
    weightTX.dispose();
    singleNoteTX.dispose();
    quickFillScoreTX.dispose();
    super.onClose();
  }

  void initData() async {
    try {
      firstLoading.value = true;
      isLoading.value = true;
      runningYear = institutionSettingController.schoolSetting.value?.runningYear;
      final role = user.value?.role ?? '';
      isAdmin.value = role == 'admin' || role == 'principal';

      // Parallelize student list & server time fetch
      final initResults = await Future.wait([
        getStudent(),
        AppService.getInternetTime(),
      ]);

      final DateTime serverNow = (initResults[1] as DateTime?) ?? DateTime.now();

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
        dateTime.value = Timestamp.fromDate(serverNow);
        if (MarkType.values.isNotEmpty && selectedMarkType.value == null) {
          selectedMarkType.value = MarkType.values.first;
        }
        if (titleTX.text.isEmpty) {
          titleTX.text = 'Penilaian ${subject.name ?? ""} - ${DateFormat('d MMM yyyy').format(serverNow)}';
          titleRx.value = titleTX.text;
        }
      }

      // Initialize per-student score controllers
      for (final student in listStudent) {
        final sid = student.id ?? '';
        if (!studentMarksStatus.containsKey(sid)) {
          studentMarksStatus[sid] = {'score': null, 'note': ''};
        }
        final existingScore = studentMarksStatus[sid]?['score'];
        final formatted = existingScore != null ? ((existingScore as num) % 1 == 0 ? existingScore.toInt().toString() : existingScore.toString()) : '';
        scoreControllers[sid] = TextEditingController(text: formatted);
      }
      studentMarksStatus.refresh();
    } catch (e) {
      debugPrint('Error in initData: $e');
    } finally {
      isLoading.value = false;
      firstLoading.value = false;
    }
  }

  Future<void> getStudent() async {
    try {
      final fetched = await UserService.getStudentByClass(classroom.id ?? 'xxx');
      fetched.sort((a, b) => (a.name?.toLowerCase() ?? '').compareTo(b.name?.toLowerCase() ?? ''));
      listStudent.assignAll(fetched);

      if (initialMark == null) {
        for (var student in listStudent) {
          studentMarksStatus[student.id ?? ''] = {'score': null, 'note': ''};
        }
      }
    } catch (e) {
      debugPrint('Error fetching students: $e');
    }
  }

  TextEditingController getScoreController(String studentId) {
    return scoreControllers.putIfAbsent(studentId, () {
      final existingScore = studentMarksStatus[studentId]?['score'];
      return TextEditingController(text: existingScore?.toString() ?? '');
    });
  }

  // Quick fill empty scores or all scores
  void fillEmptyScoresWith(double scoreVal) {
    final max = currentMaxScore;
    final clamped = scoreVal.clamp(0.0, max);
    final strVal = clamped % 1 == 0 ? clamped.toInt().toString() : clamped.toStringAsFixed(1);

    for (final student in listStudent) {
      final sid = student.id ?? '';
      if (studentMarksStatus[sid]?['score'] == null) {
        studentMarksStatus[sid] = {
          'score': clamped,
          'note': studentMarksStatus[sid]?['note'] ?? '',
        };
        scoreControllers[sid]?.text = strVal;
      }
    }
    studentMarksStatus.refresh();
  }

  void clearAllScores() {
    for (final student in listStudent) {
      final sid = student.id ?? '';
      studentMarksStatus[sid] = {
        'score': null,
        'note': studentMarksStatus[sid]?['note'] ?? '',
      };
      scoreControllers[sid]?.clear();
    }
    studentMarksStatus.refresh();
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

  void editTextInput(
    BuildContext context, {
    required TextEditingController controller,
    required String title,
    bool isNumeric = false,
    required RxString rxValue,
  }) {
    AppModal.show(
      context: context,
      builder: (p0) => inputSheet(
        title: title.toTitleCase(),
        controller: controller,
        isNumeric: isNumeric,
        onSubmit: () {
          rxValue.value = controller.text;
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
    if (scoreStr.trim().isEmpty) {
      studentMarksStatus[studentId]?['score'] = null;
    } else {
      final double? parsedScore = double.tryParse(scoreStr.trim());
      if (parsedScore != null) {
        studentMarksStatus[studentId]?['score'] = parsedScore;
      }
    }
    studentMarksStatus.refresh();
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

    final double maxScore = double.tryParse(maxScoreTX.text) ?? 100.0;
    final double weight = double.tryParse(weightTX.text) ?? 100.0;

    if (maxScore <= 0 || weight <= 0) {
      AppSnackbar.error(
        context,
        AppHelper.translate('max_score_and_weight_must_be_greater_than_zero'),
      );
      return;
    }

    for (var entry in studentMarksStatus.entries) {
      final score = entry.value['score'];
      if (score != null && (score as num) > maxScore) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('score_cannot_exceed_max_score')} ($maxScore) ${AppHelper.translate('for_some_students')}",
        );
        return;
      }
    }

    try {
      isLoading.value = true;
      saving.value = true;
      final DocumentReference ref = marksRef.doc(initialMark?.id);

      final StudentMarksModel data = StudentMarksModel(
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

  Widget inputSheet({
    VoidCallback? onSubmit,
    required TextEditingController controller,
    required String title,
    bool isNumeric = false,
  }) => Container(
    constraints: const BoxConstraints(maxWidth: 500),
    decoration: BoxDecoration(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(kBorderRadius),
    ),
    margin: const EdgeInsets.all(kSpacing),
    padding: const EdgeInsets.all(kSpacing),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: kSpacing * 1.5,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        TextField(
          style: AppDecoration.inputTextStyle(context),
          decoration: AppDecoration.customInputDecoration(
            context,
            hintText: AppHelper.translate('type_here').toSentenceCase(),
          ),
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
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}
