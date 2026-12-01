import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class ClassSubjectScreen extends StatefulWidget {
  final ClassroomModel classroom;

  const ClassSubjectScreen({super.key, required this.classroom});

  @override
  State<ClassSubjectScreen> createState() => _ClassSubjectScreenState();
}

class _ClassSubjectScreenState extends State<ClassSubjectScreen> {
  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController setting = Get.find();

  // Data State
  final RxList<TeachingAssignmentModel> displayItems = <TeachingAssignmentModel>[].obs;
  final RxList<UserModel> teachers = <UserModel>[].obs;
  final RxList<SubjectModel> subjects = <SubjectModel>[].obs;
  final RxBool isLoading = true.obs;

  // Colors Palette
  final Color _primarySoft = const Color(0xFF5B8DEF);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  @override
  void initState() {
    super.initState();
    getData();
  }

  Future<void> getData() async {
    try {
      isLoading.value = true;
      Query query = dbRefs.teachingAssignmentRef;
      query = query.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
      query = query.where('classroom_id', isEqualTo: widget.classroom.id);

      QuerySnapshot querySnapshot = await query.get();
      final newItems = querySnapshot.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc)).toList();

      final teacherIds = newItems.map((item) => item.teacherId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();
      final subjectIds = newItems.map((item) => item.subjectId ?? 'xxx').where((id) => id.isNotEmpty && id != 'xxx').toSet().toList();

      if (teacherIds.isNotEmpty) {
        final existingTeacherIds = teachers.map((teacher) => teacher.id).toSet();
        final newTeacherIds = teacherIds.where((id) => !existingTeacherIds.contains(id)).toList();
        if (newTeacherIds.isNotEmpty) {
          final newTeachers = await UserService.getUserByListId(newTeacherIds);
          teachers.addAll(newTeachers);
        }
      }

      if (subjectIds.isNotEmpty) {
        final existingSubjectIds = subjects.map((subject) => subject.id).toSet();
        final newSubjectIds = subjectIds.where((id) => !existingSubjectIds.contains(id)).toList();
        if (newSubjectIds.isNotEmpty) {
          final newSubjects = await AcademyService.getSubjectByListId(newSubjectIds);
          subjects.addAll(newSubjects);
        }
      }

      displayItems.assignAll(newItems);
      isLoading.value = false;
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_data').toSentenceCase());
      }
      isLoading.value = false;
    }
  }

  Future<void> refreshData() async {
    isLoading.value = true;
    teachers.clear();
    subjects.clear();
    displayItems.clear();
    await getData();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: _textMain),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
        ),
        title: Text(
          AppHelper.translate('subjects').toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
        ),
        actions: [
          IconButton(
            onPressed: refreshData,
            icon: Icon(Remix.refresh_line, size: 18, color: _textSub),
            splashRadius: 20,
          ),
        ],
      ),
      body: Obx(() {
        if (isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        if (displayItems.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _borderColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Remix.book_open_line, size: 36, color: _textSub.withOpacity(0.4)),
                ),
                const SizedBox(height: 14),
                Text(
                  AppHelper.translate('no_subjects_found').toSentenceCase(),
                  style: TextStyle(color: _textSub, fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          );
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1000),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                boxShadow: [
                  if (isDesktop && !_isDark) BoxShadow(color: _primarySoft.withOpacity(0.1), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
                ],
                border: Border.all(color: _borderColor, width: 1),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                child: RefreshIndicator(
                  onRefresh: refreshData,
                  color: _primarySoft,
                  backgroundColor: _cardBg,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                    padding: EdgeInsets.fromLTRB(isDesktop ? 32 : 16, 24, isDesktop ? 32 : 16, 100),
                    children: [
                      // === HEADER BAGIAN DALAM ===
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(color: _primarySoft.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                            child: Icon(Remix.book_read_line, color: _primarySoft, size: 20),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.classroom.name ?? AppHelper.translate('classroom'),
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: _textMain),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  AppHelper.translate('list_of_subjects_and_teachers'),
                                  style: TextStyle(fontSize: 12, color: _textSub),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 24),
                      Divider(color: _borderColor, height: 1),
                      const SizedBox(height: 24),

                      // === LIST MATA PELAJARAN ===
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        padding: EdgeInsets.zero,
                        itemCount: displayItems.length,
                        separatorBuilder: (context, index) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          return _buildFuturisticListTile(displayItems[index], isDesktop);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  // Desain Item List (Adaptive Desktop/Mobile)
  Widget _buildFuturisticListTile(TeachingAssignmentModel assignment, bool isDesktop) {
    final subject = subjects.firstWhereOrNull((s) => s.id == assignment.subjectId);
    final teacher = teachers.firstWhereOrNull((t) => t.id == assignment.teacherId);

    final meetingsCount = assignment.weeklyMeetings ?? 0;

    // 1. WIDGET: SUBJECT ICON
    Widget subjectIcon = Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        color: _primarySoft.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: (subject?.image ?? '') == ''
            ? Icon(Remix.book_3_line, color: _primarySoft, size: 18)
            : ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: ImageWidget(imageUrl: subject!.image!, width: 42, height: 42),
              ),
      ),
    );

    // 2. WIDGET: SUBJECT INFO
    Widget subjectInfo = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          subject?.name ?? 'Unknown Subject',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: _textMain,
            letterSpacing: -0.1,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: _borderColor,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                (subject?.code ?? 'N/A').toUpperCase(),
                style: TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: _textSub, letterSpacing: 0.5),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Remix.calendar_event_line, size: 10, color: _textSub),
            const SizedBox(width: 4),
            Text(
              "$meetingsCount / ${AppHelper.translate('week')}",
              style: TextStyle(fontSize: 10, color: _textSub, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ],
    );

    // 3. WIDGET: TEACHER INFO
    Widget teacherInfo = Row(
      mainAxisAlignment: isDesktop ? MainAxisAlignment.end : MainAxisAlignment.start,
      children: [
        if (!isDesktop) ...[
          Container(
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: _borderColor,
              shape: BoxShape.circle,
              image: (teacher?.image ?? '') != '' ? DecorationImage(image: NetworkImage(teacher!.image!), fit: BoxFit.cover) : null,
            ),
            child: (teacher?.image ?? '') == '' ? Icon(Remix.user_smile_line, size: 10, color: _textSub) : null,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              teacher?.name ?? AppHelper.translate('no_teacher'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: _textMain,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ] else ...[
          Flexible(
            child: Text(
              teacher?.name ?? AppHelper.translate('no_teacher'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: _textMain,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: _borderColor,
              shape: BoxShape.circle,
              image: (teacher?.image ?? '') != '' ? DecorationImage(image: NetworkImage(teacher!.image!), fit: BoxFit.cover) : null,
            ),
            child: (teacher?.image ?? '') == '' ? Icon(Remix.user_smile_line, size: 12, color: _textSub) : null,
          ),
        ],
      ],
    );

    return InkWell(
      onTap: () {},
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: _scaffoldBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _borderColor),
        ),
        child: isDesktop
            ? Row(
                children: [
                  subjectIcon,
                  const SizedBox(width: 14),
                  Expanded(flex: 3, child: subjectInfo),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: teacherInfo),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      subjectIcon,
                      const SizedBox(width: 12),
                      Expanded(child: subjectInfo),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: _borderColor),
                  const SizedBox(height: 10),
                  teacherInfo,
                ],
              ),
      ),
    );
  }
}
