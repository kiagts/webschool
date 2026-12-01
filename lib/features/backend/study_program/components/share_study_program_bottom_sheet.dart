// share_study_program_bottom_sheet.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/subject_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/teacher_select_bottom_sheet.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';

class ShareStudyProgramBottomSheet extends StatefulWidget {
  final StudyProgram studyProgram;
  final Function(UserModel teacher, SubjectModel subject, List<String> classIds) onShare;

  const ShareStudyProgramBottomSheet({
    super.key,
    required this.studyProgram,
    required this.onShare,
  });

  static void show(BuildContext context, {required StudyProgram studyProgram, required Function(UserModel teacher, SubjectModel subject, List<String> classIds) onShare}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      builder: (_) => ShareStudyProgramBottomSheet(studyProgram: studyProgram, onShare: onShare),
    );
  }

  @override
  State<ShareStudyProgramBottomSheet> createState() => _ShareStudyProgramBottomSheetState();
}

class _ShareStudyProgramBottomSheetState extends State<ShareStudyProgramBottomSheet> {
  final dbRefs = Get.find<FirestoreReferences>();
  // MENGAMBIL INSTANCE SETTING CONTROLLER
  final settingController = Get.find<InstitutionSettingController>();

  UserModel? _selectedTeacher;
  SubjectModel? _selectedSubject;
  List<SubjectModel> _availableSubjects = [];
  List<ClassroomModel> _availableClasses = [];
  final List<String> _selectedClassIds = [];

  bool _isLoadingSubjects = false;
  bool _isLoadingClasses = false;

  Future<void> _loadSubjectsForTeacher(String teacherId) async {
    setState(() => _isLoadingSubjects = true);
    try {
      // PERBAIKAN: Gunakan runningYear aktif dari settingController
      final runningYear = settingController.schoolSetting.value?.runningYear ?? widget.studyProgram.academicYear;

      final assignments = await dbRefs.teachingAssignmentRef.where('teacher_id', isEqualTo: teacherId).where('running_year', isEqualTo: runningYear).get();

      final subjectIds = assignments.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc).subjectId).where((id) => id != null).cast<String>().toSet().toList();

      if (subjectIds.isNotEmpty) {
        final rawSubjects = await AcademyService.getSubjectByListId(subjectIds);
        _availableSubjects = {for (var s in rawSubjects) s.id!: s}.values.toList();
      } else {
        _availableSubjects = [];
      }
      _selectedSubject = null;
      _availableClasses.clear();
      _selectedClassIds.clear();
    } catch (e) {
      debugPrint("Error loading subjects: $e");
    } finally {
      setState(() => _isLoadingSubjects = false);
    }
  }

  Future<void> _loadClassesForSubject(String teacherId, String subjectId) async {
    setState(() => _isLoadingClasses = true);
    try {
      // PERBAIKAN: Gunakan runningYear aktif dari settingController
      final runningYear = settingController.schoolSetting.value?.runningYear ?? widget.studyProgram.academicYear;

      final assignments = await dbRefs.teachingAssignmentRef.where('teacher_id', isEqualTo: teacherId).where('subject_id', isEqualTo: subjectId).where('running_year', isEqualTo: runningYear).get();

      final classIds = assignments.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc).classroomId).where((id) => id != null).cast<String>().toSet().toList();

      if (classIds.isNotEmpty) {
        final rawClasses = await AcademyService.getClassroomByListId(classIds);
        _availableClasses = {for (var c in rawClasses) c.id!: c}.values.toList();
      } else {
        _availableClasses = [];
      }
      _selectedClassIds.clear();
    } catch (e) {
      debugPrint("Error loading classes: $e");
    } finally {
      setState(() => _isLoadingClasses = false);
    }
  }

  Widget _buildCompactSelector({
    required String title,
    required String hint,
    required IconData icon,
    required bool isLoading,
    required bool isEnabled,
    required VoidCallback onTap,
    String? selectedValue,
  }) {
    final theme = Theme.of(context);
    final bool hasValue = selectedValue != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: theme.disabledColor),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: isEnabled && !isLoading ? onTap : null,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 42,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: isEnabled ? theme.scaffoldBackgroundColor : theme.disabledColor.withOpacity(0.05),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: theme.dividerColor.withOpacity(0.1)),
            ),
            child: Row(
              children: [
                Icon(icon, color: hasValue ? theme.primaryColor : theme.disabledColor, size: 16),
                const SizedBox(width: 10),
                Expanded(
                  child: isLoading
                      ? const Align(
                          alignment: Alignment.centerLeft,
                          child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : Text(
                          hasValue ? selectedValue : hint,
                          style: TextStyle(fontSize: 12, fontWeight: hasValue ? FontWeight.w500 : FontWeight.normal, color: hasValue ? theme.colorScheme.onSurface : theme.disabledColor),
                        ),
                ),
                if (!isLoading && isEnabled) Icon(EvaIcons.chevronDown, color: theme.disabledColor, size: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final activeRunningYear = settingController.schoolSetting.value?.runningYear ?? widget.studyProgram.academicYear;

    return Container(
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 20, spreadRadius: 5)],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Handle Bar
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.2), borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(height: 20),

          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: theme.primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(EvaIcons.shareOutline, color: theme.primaryColor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppHelper.translate("share_study_program"), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600, fontSize: 14)),
                    const SizedBox(height: 2),
                    Text(
                      'Tahun Ajaran Aktif: $activeRunningYear',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: theme.primaryColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          Divider(height: 1, color: theme.dividerColor.withOpacity(0.05)),
          const SizedBox(height: 16),

          // 1. Pilih Guru
          _buildCompactSelector(
            title: 'GURU TUJUAN',
            hint: 'Pilih guru...',
            icon: EvaIcons.personOutline,
            isLoading: false,
            isEnabled: true,
            selectedValue: _selectedTeacher?.name,
            onTap: () => TeacherSelectBottomSheet.show(
              context,
              selectedTeacher: _selectedTeacher,
              onTeacherSelected: (teacher) {
                setState(() => _selectedTeacher = teacher);
                _loadSubjectsForTeacher(teacher!.id!);
              },
            ),
          ),
          const SizedBox(height: 12),

          // 2. Pilih Subject
          _buildCompactSelector(
            title: 'MATA PELAJARAN',
            hint: 'Pilih mata pelajaran...',
            icon: EvaIcons.bookOpenOutline,
            isLoading: _isLoadingSubjects,
            isEnabled: _selectedTeacher != null,
            selectedValue: _selectedSubject?.name,
            onTap: () => SubjectSelectBottomSheet.show(
              context,
              subjects: _availableSubjects,
              selectedSubject: _selectedSubject,
              onSubjectSelected: (subject) {
                setState(() => _selectedSubject = subject);
                _loadClassesForSubject(_selectedTeacher!.id!, subject!.id!);
              },
            ),
          ),
          const SizedBox(height: 16),

          // 3. Pilih Kelas
          Text(
            AppHelper.translate("taught_classes"),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: theme.disabledColor),
          ),
          const SizedBox(height: 8),
          _isLoadingClasses
              ? const Padding(padding: EdgeInsets.only(top: 8), child: CupertinoActivityIndicator())
              : _availableClasses.isEmpty
              ? Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                  decoration: BoxDecoration(color: theme.scaffoldBackgroundColor, borderRadius: BorderRadius.circular(10)),
                  child: Row(
                    children: [
                      Icon(EvaIcons.infoOutline, size: 14, color: theme.disabledColor),
                      const SizedBox(width: 8),
                      Text(AppHelper.translate("no_class_available_select_teacher_subject"), style: TextStyle(color: theme.disabledColor, fontSize: 11)),
                    ],
                  ),
                )
              : Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _availableClasses.map((c) {
                    final isSelected = _selectedClassIds.contains(c.id);
                    return InkWell(
                      onTap: () {
                        setState(() {
                          if (isSelected) {
                            _selectedClassIds.remove(c.id);
                          } else {
                            _selectedClassIds.add(c.id!);
                          }
                        });
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected ? theme.primaryColor.withOpacity(0.1) : theme.scaffoldBackgroundColor,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: isSelected ? theme.primaryColor.withOpacity(0.3) : theme.dividerColor.withOpacity(0.1)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isSelected ? EvaIcons.checkmark : EvaIcons.plus,
                              color: isSelected ? theme.primaryColor : theme.disabledColor,
                              size: 14,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              c.name ?? '',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
          const SizedBox(height: 24),

          // Action Button
          SizedBox(
            width: double.infinity,
            height: 42,
            child: DynamicButton(
              onTap: (_selectedTeacher == null || _selectedSubject == null || _selectedClassIds.isEmpty)
                  ? null
                  : () {
                      Navigator.pop(context);
                      widget.onShare(_selectedTeacher!, _selectedSubject!, _selectedClassIds);
                    },
              backgroundColor: theme.primaryColor,
              borderRadius: BorderRadius.circular(10),
              builder: (isHovered) => Text(
                AppHelper.translate("share_now"),
                style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
