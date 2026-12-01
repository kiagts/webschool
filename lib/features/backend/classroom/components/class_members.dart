import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/features/backend/user/views/student_profile_screen.dart';
import 'package:skulhub/features/backend/user/views/teacher_profile_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';

abstract class ListItem {}

class HeaderItem extends ListItem {
  final String title;
  HeaderItem(this.title);
}

class MemberItem extends ListItem {
  final UserModel user;
  final String role;
  final String? badgeLabel;
  final String? badgeRoleKey;
  final List<String> extraBadges;

  MemberItem(
    this.user,
    this.role, {
    this.badgeLabel,
    this.badgeRoleKey,
    this.extraBadges = const [],
  });
}

class ClassMembers extends StatefulWidget {
  final ClassroomModel classroom;
  const ClassMembers({super.key, required this.classroom});

  @override
  State<ClassMembers> createState() => _ClassMembersState();
}

class _ClassMembersState extends State<ClassMembers> {
  ClassMemberController get controller => Get.put(
    ClassMemberController(classroom: widget.classroom),
    tag: widget.classroom.id,
  );

  @override
  void dispose() {
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<ClassMemberController>(tag: widget.classroom.id);
    });
  }

  Color _badgeColorForKey(String? roleKey, ThemeData theme) {
    switch (roleKey) {
      case 'homeroom_teacher':
        return const Color(0xFF4F46E5);
      case 'co_homeroom_teacher':
        return const Color(0xFF0EA5E9);
      case 'pastoral_advisor':
        return const Color(0xFF10B981);
      case 'academic_advisor':
        return const Color(0xFFF59E0B);
      case 'student_board':
        return const Color(0xFF6366F1);
      case 'journal_officer':
        return const Color(0xFF0D9488);
      default:
        return theme.primaryColor;
    }
  }

  IconData _badgeIconForKey(String? roleKey) {
    switch (roleKey) {
      case 'homeroom_teacher':
        return Remix.vip_crown_2_line;
      case 'co_homeroom_teacher':
        return Remix.shield_user_line;
      case 'pastoral_advisor':
        return Remix.heart_pulse_line;
      case 'academic_advisor':
        return Remix.graduation_cap_line;
      case 'student_board':
        return Remix.award_line;
      case 'journal_officer':
        return Remix.book_read_line;
      default:
        return Remix.user_star_line;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing * 2, kSpacing, 0),
          child: buildSearch(),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            kSpacing,
            kSpacing,
            kSpacing,
            kSpacing,
          ),
          child: buildTabsAndFilter(context),
        ),
        Expanded(
          child: Obx(
            () => controller.isLoading.value
                ? const LoadingAnimationWidget()
                : ListView.builder(
                    itemCount: controller.filteredItems.length,
                    itemBuilder: (context, index) {
                      final item = controller.filteredItems[index];
                      if (item is HeaderItem) {
                        return Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Row(
                            children: [
                              Text(
                                item.title,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: theme.colorScheme.onSurface.withOpacity(0.4),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Divider(
                                  color: theme.colorScheme.onSurface.withOpacity(0.1),
                                ),
                              ),
                            ],
                          ),
                        );
                      } else if (item is MemberItem) {
                        final bool hasPrimaryBadge = item.badgeLabel != null && item.badgeLabel!.trim().isNotEmpty;
                        final Color badgeColor = _badgeColorForKey(item.badgeRoleKey, theme);

                        return ListTile(
                          visualDensity: const VisualDensity(vertical: -2),
                          onTap: () {
                            if (item.user.role == 'student') {
                              AppRoutes.pushGlobalScreen(
                                child: StudentProfileScreen(userData: item.user),
                              );
                            } else if (item.user.role == 'teacher') {
                              AppRoutes.pushGlobalScreen(
                                child: TeacherProfileScreen(userData: item.user),
                              );
                            }
                          },
                          leading: ImageWidget(
                            imageUrl: item.user.image,
                            borderRadius: 30,
                            bgColor: AppHelper.getBgImageColor(item.user.id),
                            initial: AppHelper.getInitials(item.user.name),
                            width: 40,
                            height: 40,
                          ),
                          title: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  item.user.name ?? 'Unknown',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              if (hasPrimaryBadge) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6.5,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgeColor.withOpacity(0.10),
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(
                                      color: badgeColor.withOpacity(0.35),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _badgeIconForKey(item.badgeRoleKey),
                                        size: 10,
                                        color: badgeColor,
                                      ),
                                      const SizedBox(width: 3.5),
                                      Text(
                                        item.badgeLabel!,
                                        style: TextStyle(
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w600,
                                          color: badgeColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                          subtitle: item.extraBadges.isEmpty
                              ? Text(
                                  item.role,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontSize: 11.5,
                                    color: theme.colorScheme.onSurface.withOpacity(0.6),
                                  ),
                                )
                              : Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Wrap(
                                    spacing: 5,
                                    runSpacing: 3,
                                    crossAxisAlignment: WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        item.role,
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          fontSize: 11,
                                          color: theme.colorScheme.onSurface.withOpacity(0.55),
                                        ),
                                      ),
                                      ...item.extraBadges.map(
                                        (b) => Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 5.5,
                                            vertical: 1.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: theme.colorScheme.onSurface.withOpacity(0.06),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            b,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w500,
                                              color: theme.colorScheme.onSurface.withOpacity(0.75),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        );
                      } else {
                        return const SizedBox.shrink();
                      }
                    },
                  ),
          ),
        ),
      ],
    );
  }

  Widget buildSearch() {
    return SizedBox(
      height: 38,
      child: TextField(
        controller: controller.searchController,
        onChanged: (value) {
          controller.filterList();
        },
        decoration: AppDecoration.customInputDecoration(
          context,
          hintText: AppHelper.translate('search').toTitleCase(),
          prefixIcon: const Icon(Icons.search, size: 20),
          borderRadius: 30,
        ),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
      ),
    );
  }

  Widget buildTabsAndFilter(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: EdgeInsets.zero,
      child: Row(
        children: [
          _buildSortTab('all', AppHelper.translate('all').toSentenceCase()),
          const SizedBox(width: 8),
          _buildSortTab(
            'teacher',
            AppHelper.translate('teacher').toSentenceCase(),
          ),
          const SizedBox(width: 8),
          _buildSortTab(
            'student',
            AppHelper.translate('student').toSentenceCase(),
          ),
        ],
      ),
    );
  }

  Widget _buildSortTab(String value, String label) {
    return Obx(
      () => InkWell(
        splashColor: Colors.transparent,
        hoverColor: Colors.transparent,
        highlightColor: Colors.transparent,
        onTap: () {
          controller.selectedTab.value = value;
          controller.filterList();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: controller.selectedTab.value == value ? Theme.of(context).primaryColor.withOpacity(0.1) : Colors.transparent,
            border: Border.all(
              color: controller.selectedTab.value == value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
            ),
            borderRadius: BorderRadius.circular(kBorderRadius),
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 13,
              color: controller.selectedTab.value == value ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
            ),
          ),
        ),
      ),
    );
  }
}

class ClassMemberController extends GetxController {
  final ClassroomModel classroom;
  ClassMemberController({required this.classroom});

  final TextEditingController searchController = TextEditingController();
  final RxBool isLoading = false.obs;
  final RxString selectedTab = 'all'.obs;
  final RxList<UserModel> teachers = RxList<UserModel>([]);
  final RxList<UserModel> students = RxList<UserModel>([]);
  final RxList<ListItem> filteredItems = RxList<ListItem>([]);
  final dbRefs = Get.find<FirestoreReferences>();
  InstitutionSettingController setting = Get.find();

  @override
  void onInit() {
    super.onInit();
    getData();
    searchController.addListener(() {
      filterList();
    });
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    final String activeYear = setting.schoolSetting.value?.runningYear ?? classroom.runningYear ?? fiEqualSafety;

    // Fetch teachers registered in this classroom in this running year
    Query teacherQuery = dbRefs.teachingAssignmentRef;
    teacherQuery = teacherQuery.where('running_year', isEqualTo: activeYear);
    teacherQuery = teacherQuery.where('classroom_id', isEqualTo: classroom.id);

    QuerySnapshot teacherSnapshot = await teacherQuery.get();
    final Set<String> teacherIdsSet = teacherSnapshot.docs.map((doc) => TeachingAssignmentModel.fromFirestore(doc).teacherId ?? '').where((id) => id.isNotEmpty).toSet();

    // Pastikan Wali Kelas & Guru Pembina dari struktur kelas juga selalu tampil
    if (classroom.homeroomTeacherId != null && classroom.homeroomTeacherId!.trim().isNotEmpty) {
      teacherIdsSet.add(classroom.homeroomTeacherId!.trim());
    }
    for (final m in classroom.structureMembers) {
      if (m.memberType == 'teacher' && m.userId.trim().isNotEmpty) {
        teacherIdsSet.add(m.userId.trim());
      }
    }

    final List<String> teacherIds = teacherIdsSet.isEmpty ? ['xxx'] : teacherIdsSet.toList();
    List<UserModel> tmpTeachers = await UserService.getUserByListId(teacherIds);

    // Fetch students registered in this classroom in this running year
    Query studentQuery = dbRefs.studentAdmissionRef;
    studentQuery = studentQuery.where('running_year', isEqualTo: activeYear);
    studentQuery = studentQuery.where('admission_status', isEqualTo: 'active');
    studentQuery = studentQuery.where('classroom_id', isEqualTo: classroom.id);

    QuerySnapshot studentSnapshot = await studentQuery.get();
    List<String> studentIds = studentSnapshot.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc).userId ?? 'xxx').toSet().toList();
    List<UserModel> tmpStudents = await UserService.getUserByListId(studentIds);

    // Urutkan Wali Kelas Utama & Guru Pembina di paling atas, lalu urut nama
    tmpTeachers.sort((a, b) {
      final bool aPrimary = classroom.isPrimaryHomeroomTeacher(a.id);
      final bool bPrimary = classroom.isPrimaryHomeroomTeacher(b.id);
      if (aPrimary != bPrimary) return aPrimary ? -1 : 1;

      final bool aAdvisor = classroom.isHomeroomTeacher(a.id);
      final bool bAdvisor = classroom.isHomeroomTeacher(b.id);
      if (aAdvisor != bAdvisor) return aAdvisor ? -1 : 1;

      return (a.name ?? '').compareTo(b.name ?? '');
    });
    tmpStudents.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));

    teachers.assignAll(tmpTeachers);
    students.assignAll(tmpStudents);
    filterList();
    isLoading.value = false;
  }

  MemberItem _buildTeacherMemberItem(UserModel u) {
    final String roleKey = classroom.getTeacherRoleKeyInClass(u.id);
    final String? customTitle = classroom.getTeacherRoleTitleInClass(u.id);

    if (roleKey == 'homeroom_teacher') {
      return MemberItem(
        u,
        AppHelper.translate('homeroom_and_subject_teacher'),
        badgeLabel: customTitle ?? AppHelper.translate('homeroom_teacher_role'),
        badgeRoleKey: 'homeroom_teacher',
      );
    } else if (roleKey == 'co_homeroom_teacher' || roleKey == 'pastoral_advisor' || roleKey == 'academic_advisor') {
      return MemberItem(
        u,
        AppHelper.translate('subject_teacher_role'),
        badgeLabel: customTitle ?? AppHelper.translate(roleKey),
        badgeRoleKey: roleKey,
      );
    }
    return MemberItem(
      u,
      AppHelper.translate('subject_teacher_role'),
    );
  }

  MemberItem _buildStudentMemberItem(UserModel u) {
    final String uid = u.id ?? '';
    final boardRole = classroom.structureMembers.firstWhereOrNull((m) => m.memberType == 'student' && m.userId == uid);
    final studentTeams = classroom.getTeamsForStudent(uid);
    final bool isJournalOff = classroom.isStudentJournalOfficer(uid);

    String? primaryBadge;
    String? primaryKey;
    final List<String> extraBadges = [];

    if (boardRole != null && boardRole.roleTitle.trim().isNotEmpty) {
      primaryBadge = boardRole.roleTitle.trim();
      primaryKey = 'student_board';
    } else if (isJournalOff) {
      primaryBadge = AppHelper.translate('class_journal_officer');
      primaryKey = 'journal_officer';
    }

    if (boardRole != null && isJournalOff) {
      extraBadges.add(AppHelper.translate('class_journal_officer'));
    }
    for (final t in studentTeams) {
      extraBadges.add(t.isUserTeamLeader(uid) ? 'Ketua ${t.name}' : t.name);
    }

    return MemberItem(
      u,
      AppHelper.translate('student').toSentenceCase(),
      badgeLabel: primaryBadge,
      badgeRoleKey: primaryKey,
      extraBadges: extraBadges,
    );
  }

  void filterList() {
    final query = searchController.text.trim().toLowerCase();
    final visibility = selectedTab.value;

    List<UserModel> filteredTeachers = teachers
        .where(
          (member) => query.isEmpty || (member.name ?? '').toLowerCase().contains(query),
        )
        .toList();

    List<UserModel> filteredStudents = students
        .where(
          (member) => query.isEmpty || (member.name ?? '').toLowerCase().contains(query),
        )
        .toList();

    List<ListItem> filtered = [];

    if ((visibility == 'all' || visibility == 'teacher') && filteredTeachers.isNotEmpty) {
      filtered.add(HeaderItem(AppHelper.translate('teacher').toTitleCase()));
      filtered.addAll(filteredTeachers.map(_buildTeacherMemberItem));
    }

    if ((visibility == 'all' || visibility == 'student') && filteredStudents.isNotEmpty) {
      filtered.add(HeaderItem(AppHelper.translate('student').toTitleCase()));
      filtered.addAll(filteredStudents.map(_buildStudentMemberItem));
    }

    filteredItems.assignAll(filtered);
  }

  void refreshData() {
    isLoading.value = true;
    teachers.clear();
    students.clear();
    filteredItems.clear();
    getData();
  }

  @override
  void onClose() {
    searchController.dispose();
    super.onClose();
  }
}
