import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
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

  // Clean Futuristic Pastel Palette
  final Color _bgScaffold = const Color(0xFFF4F7FC);
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _accentGlow = const Color(0xFF5B8DEF).withOpacity(0.15);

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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    // Jika di mobile, scaffold bg kita samakan dengan warna card agar terlihat menyatu (edge-to-edge)
    final scaffoldBg = isDesktop ? (isDark ? Theme.of(context).scaffoldBackgroundColor : _bgScaffold) : Theme.of(context).cardColor;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: isDark ? Colors.white70 : Colors.black87),
        centerTitle: true,
        leading: IconButton(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
        ),
        title: Text(
          AppHelper.translate('subjects').toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: isDark ? Colors.white60 : Colors.black54, letterSpacing: 1.5),
        ),
        actions: [
          IconButton(
            onPressed: refreshData,
            icon: const Icon(Remix.refresh_line, size: 18),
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
                    color: Theme.of(context).dividerColor.withOpacity(0.04),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Remix.book_open_line, size: 36, color: Theme.of(context).disabledColor.withOpacity(0.4)),
                ),
                const SizedBox(height: 14),
                Text(
                  AppHelper.translate('no_subjects_found').toSentenceCase(),
                  style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          );
        }

        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
            child: RefreshIndicator(
              onRefresh: refreshData,
              child: ListView(
                physics: const BouncingScrollPhysics(),
                // Di mobile margin/padding pembungkus di-nol-kan agar menyatu dengan layar
                padding: isDesktop ? const EdgeInsets.symmetric(horizontal: 16, vertical: 10) : EdgeInsets.zero,
                children: [
                  Container(
                    margin: isDesktop ? const EdgeInsets.only(bottom: 40) : EdgeInsets.zero,
                    padding: EdgeInsets.all(isDesktop ? 30 : 20),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      // Di mobile, border radius dihilangkan agar flat dengan layar
                      borderRadius: isDesktop ? BorderRadius.circular(20) : BorderRadius.zero,
                      boxShadow: [
                        if (isDesktop && !isDark) BoxShadow(color: _accentGlow, blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
                      ],
                      // Hilangkan border di mobile
                      border: isDesktop ? Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.white.withOpacity(0.5), width: 2) : null,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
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
                                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                                  ),
                                  Text(AppHelper.translate('list_of_subjects_and_teachers'), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                ],
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 22),
                        Divider(color: Theme.of(context).dividerColor.withOpacity(0.05), height: 1),
                        const SizedBox(height: 12),

                        // === LIST MATA PELAJARAN ===
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: EdgeInsets.zero,
                          itemCount: displayItems.length,
                          separatorBuilder: (context, index) => const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            return _buildFuturisticListTile(displayItems[index], isDark, isDesktop);
                          },
                        ),
                      ],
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

  // Desain Item List (Adaptive Desktop/Mobile)
  Widget _buildFuturisticListTile(TeachingAssignmentModel assignment, bool isDark, bool isDesktop) {
    final subject = subjects.firstWhereOrNull((s) => s.id == assignment.subjectId);
    final teacher = teachers.firstWhereOrNull((t) => t.id == assignment.teacherId);
    final theme = Theme.of(context);

    final meetingsCount = assignment.weeklyMeetings ?? 0;

    // 1. WIDGET: SUBJECT ICON
    Widget subjectIcon = Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: _primarySoft.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: (subject?.image ?? '') == ''
            ? Icon(Remix.book_3_line, color: _primarySoft, size: 20)
            : ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ImageWidget(imageUrl: subject!.image!, width: 46, height: 46),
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
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface,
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
                color: theme.dividerColor.withOpacity(0.08),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                (subject?.code ?? 'N/A').toUpperCase(),
                style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: theme.disabledColor, letterSpacing: 0.5),
              ),
            ),
            const SizedBox(width: 8),
            Icon(Remix.calendar_event_line, size: 10, color: theme.disabledColor),
            const SizedBox(width: 4),
            Text(
              "$meetingsCount / ${AppHelper.translate('week')}",
              style: TextStyle(fontSize: 10, color: theme.disabledColor, fontWeight: FontWeight.w500),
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
          // Di Mobile: Avatar di kiri, nama di kanan (Rata Kiri)
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: theme.dividerColor.withOpacity(0.08),
              shape: BoxShape.circle,
              image: (teacher?.image ?? '') != '' ? DecorationImage(image: NetworkImage(teacher!.image!), fit: BoxFit.cover) : null,
            ),
            child: (teacher?.image ?? '') == '' ? Icon(Remix.user_smile_line, size: 12, color: theme.disabledColor) : null,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              teacher?.name ?? AppHelper.translate('no_teacher'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600, // Sedikit ditebalkan agar jelas
                color: theme.colorScheme.onSurface.withOpacity(0.8),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ] else ...[
          // Di Desktop: Nama di kiri, avatar di kanan (Rata Kanan)
          Flexible(
            child: Text(
              teacher?.name ?? AppHelper.translate('no_teacher'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.onSurface.withOpacity(0.7),
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: theme.dividerColor.withOpacity(0.08),
              shape: BoxShape.circle,
              image: (teacher?.image ?? '') != '' ? DecorationImage(image: NetworkImage(teacher!.image!), fit: BoxFit.cover) : null,
            ),
            child: (teacher?.image ?? '') == '' ? Icon(Remix.user_smile_line, size: 14, color: theme.disabledColor) : null,
          ),
        ],
      ],
    );

    return InkWell(
      onTap: () {},
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E1E1E) : const Color(0xFFFAFAFA),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
        ),
        child: isDesktop
            ? Row(
                // --- DESKTOP LAYOUT (Horizontal) ---
                children: [
                  subjectIcon,
                  const SizedBox(width: 16),
                  Expanded(flex: 3, child: subjectInfo),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: teacherInfo),
                ],
              )
            : Column(
                // --- MOBILE LAYOUT (Stacked) ---
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      subjectIcon,
                      const SizedBox(width: 14),
                      Expanded(child: subjectInfo),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: theme.dividerColor.withOpacity(0.05)),
                  const SizedBox(height: 10),
                  teacherInfo,
                ],
              ),
      ),
    );
  }
}
