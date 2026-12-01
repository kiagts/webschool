import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/controllers/classroom_controller.dart';
import 'package:skulhub/features/backend/classroom/controllers/classroom_form_controller.dart';
import 'package:skulhub/features/backend/classroom/views/classroom_journal_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Komponen Modular Struktur Organisasi Kelas, Tim/Komite Siswa, & Petugas Jurnal Kelas.
/// Desain Modern Minimalist (Clean Slate & Subtle Accent, Tidak Noisy, User-Friendly, Responsif Mobile/Tablet/Desktop).
class ClassOrganizationComponent extends StatelessWidget {
  final ClassroomModel classroom;
  final bool isMobile;
  final bool isTablet;

  const ClassOrganizationComponent({
    super.key,
    required this.classroom,
    required this.isMobile,
    required this.isTablet,
  });

  static final Map<String, ValueNotifier<bool>> _expandedByClass = {};

  ValueNotifier<bool> _expandedNotifierFor(String classId) {
    final key = classId.isNotEmpty ? classId : 'default';
    return _expandedByClass.putIfAbsent(key, () => ValueNotifier<bool>(true));
  }

  ClassroomController get _classroomController => Get.find<ClassroomController>();

  UserModel? get _currentUser => Get.find<UserController>().userData.value;

  // Palet Modern Minimalist (Tenang, Bersih, Tidak Terlalu Berwarna Primer)
  static const Color _teacherDotColor = Color(0xFFD97706); // Warm Amber lembut
  static const Color _journalDotColor = Color(0xFF059669); // Soft Emerald
  static const Color _dangerSoftColor = Color(0xFFE11D48); // Soft Rose

  Color _surfaceSubtle(ThemeData theme, bool isDark) => isDark ? Colors.white.withOpacity(0.035) : const Color(0xFFF8FAFC);

  Color _surfacePill(ThemeData theme, bool isDark) => isDark ? Colors.white.withOpacity(0.06) : const Color(0xFFF1F5F9);

  Color _borderHairline(ThemeData theme, bool isDark) => isDark ? Colors.white.withOpacity(0.07) : const Color(0xFFE2E8F0).withOpacity(0.9);

  Color _textPrimary(ThemeData theme) => theme.colorScheme.onSurface;

  Color _textSecondary(ThemeData theme) => theme.colorScheme.onSurface.withOpacity(0.56);

  Color _textMuted(ThemeData theme) => theme.colorScheme.onSurface.withOpacity(0.40);

  IconData _teamCategoryIcon(String categoryKey) {
    switch (categoryKey) {
      case 'security':
        return Remix.shield_check_line;
      case 'religion':
        return Remix.sparkling_2_line;
      case 'cleanliness':
        return Remix.leaf_line;
      case 'logistics':
        return Remix.macbook_line;
      case 'academic':
        return Remix.book_open_line;
      case 'wellbeing':
        return Remix.heart_pulse_line;
      default:
        return Remix.team_line;
    }
  }

  IconData _teacherRoleIcon(String roleKey) {
    switch (roleKey) {
      case 'homeroom_teacher':
        return Remix.vip_crown_2_line;
      case 'co_homeroom_teacher':
        return Remix.shield_user_line;
      case 'pastoral_advisor':
        return Remix.heart_pulse_line;
      case 'academic_advisor':
        return Remix.graduation_cap_line;
      default:
        return Remix.user_star_line;
    }
  }

  String _localizedStudentKeyLabel(String roleKey) {
    switch (roleKey) {
      case 'captain':
      case 'class_president':
        return AppHelper.translate('captain_role');
      case 'vice_captain':
      case 'vice_president':
        return AppHelper.translate('vice_captain_role');
      case 'secretary':
        return AppHelper.translate('secretary');
      case 'treasurer':
        return AppHelper.translate('treasurer');
      case 'coordinator':
        return AppHelper.translate('coordinator_role');
      default:
        return AppHelper.translate('student_board');
    }
  }

  String _defaultTitleForRoleKey(String roleKey, String memberType) {
    if (memberType == 'teacher') {
      switch (roleKey) {
        case 'homeroom_teacher':
          return AppHelper.translate('homeroom_teacher_role');
        case 'co_homeroom_teacher':
          return AppHelper.translate('co_homeroom_teacher');
        case 'pastoral_advisor':
          return AppHelper.translate('pastoral_advisor');
        case 'academic_advisor':
          return AppHelper.translate('academic_advisor');
        default:
          return AppHelper.translate('homeroom_teacher_role');
      }
    }
    return _localizedStudentKeyLabel(roleKey);
  }

  Widget _buildDialogFieldLabel(
    BuildContext context,
    String text, {
    bool isRequired = false,
  }) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: RichText(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: _textPrimary(theme).withOpacity(0.78),
          ),
          children: [
            if (isRequired)
              const TextSpan(
                text: ' *',
                style: TextStyle(
                  color: _dangerSoftColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }

  InputDecoration _cleanBoxDecoration(
    BuildContext context, {
    required String hintText,
    Widget? prefixIcon,
    Widget? suffixIcon,
    Color? fillColor,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = _borderHairline(theme, isDark);

    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: _textMuted(theme),
      ),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: fillColor ?? theme.cardColor,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 12,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(
          color: _textPrimary(theme).withOpacity(0.35),
          width: 1.2,
        ),
      ),
    );
  }

  List<ClassroomStructureMember> _resolveTeacherLeaders(ClassroomModel room) {
    final List<ClassroomStructureMember> teacherLeaders = room.orderedTeacherStructureMembers.toList();
    if (teacherLeaders.isEmpty && room.homeroomTeacherName != null && room.homeroomTeacherName!.trim().isNotEmpty) {
      teacherLeaders.add(
        ClassroomStructureMember(
          id: 'homeroom_fallback',
          roleTitle: AppHelper.translate('homeroom_teacher_role'),
          roleKey: 'homeroom_teacher',
          level: 1,
          memberType: 'teacher',
          userId: room.homeroomTeacherId ?? '',
          userName: room.homeroomTeacherName!,
          userImage: room.homeroomTeacherImage,
        ),
      );
    }
    return teacherLeaders;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hairline = _borderHairline(theme, isDark);
    final subtleBg = _surfaceSubtle(theme, isDark);
    final pillBg = _surfacePill(theme, isDark);

    final double screenWidth = MediaQuery.of(context).size.width;
    final bool useCompactIconButtons = isMobile || screenWidth < 640;

    return Obx(() {
      final activeRoom = _classroomController.resolveLatestClassroom(classroom);
      final currentUid = _currentUser?.id;
      final bool isMyHomeroom = activeRoom.isHomeroomTeacher(currentUid);
      final bool isStudentOfficer = activeRoom.isStudentJournalOfficer(currentUid);
      final bool canManageStructure = _classroomController.canManageStructureAndOfficers(activeRoom);
      final bool canAccessJournal = _classroomController.canFillClassJournal(activeRoom);

      // Privasi: Daftar dan badge Petugas Jurnal Kelas hanya tampil bagi Admin, Principal, & Guru Struktur Kelas
      final bool canSeeJournalInfo = activeRoom.canViewJournalOfficersList(
        currentUid,
        _currentUser?.role,
      );

      final String? myRoleTitle = isMyHomeroom ? (activeRoom.getTeacherRoleTitleInClass(currentUid) ?? AppHelper.translate('homeroom_teacher_role')) : (canSeeJournalInfo ? activeRoom.getStructureRoleForUser(currentUid) : null);

      final List<ClassroomStructureMember> teacherLeaders = _resolveTeacherLeaders(activeRoom);
      final List<ClassroomStructureMember> studentLeaders = activeRoom.orderedStudentStructureMembers;
      final List<ClassroomTeam> teamsList = activeRoom.classroomTeams;
      final List<ClassroomJournalOfficer> officersList = activeRoom.effectiveJournalOfficers;
      final List<ClassroomJournalOfficer> dedicatedOfficers = canSeeJournalInfo ? officersList.where((o) => !studentLeaders.any((m) => m.userId == o.userId)).toList() : const <ClassroomJournalOfficer>[];

      final List<Widget> leaderCards = [
        ...teacherLeaders.map(
          (m) => _buildMinimalStructureMemberCard(
            context,
            roleTitle: m.roleTitle,
            userName: m.userName,
            userImage: m.userImage,
            levelNumber: null,
            icon: _teacherRoleIcon(m.roleKey),
            isJournalOfficer: false,
            isTeacher: true,
          ),
        ),
        ...studentLeaders.map(
          (m) => _buildMinimalStructureMemberCard(
            context,
            roleTitle: m.roleTitle,
            userName: m.userName,
            userImage: m.userImage,
            levelNumber: m.level,
            icon: Remix.award_line,
            isJournalOfficer: canSeeJournalInfo && m.isJournalOfficer,
            isTeacher: false,
          ),
        ),
      ];

      final List<Widget> journalOfficerCards = canSeeJournalInfo
          ? dedicatedOfficers
                .map(
                  (o) => _buildMinimalStructureMemberCard(
                    context,
                    roleTitle: o.roleLabel,
                    userName: o.userName,
                    userImage: o.userImage,
                    levelNumber: null,
                    icon: Remix.book_read_line,
                    isJournalOfficer: true,
                    isTeacher: false,
                  ),
                )
                .toList()
          : const <Widget>[];

      final int teamCols = isMobile ? 1 : (isTablet ? 2 : 3);
      final bool isEmptyState = leaderCards.isEmpty && journalOfficerCards.isEmpty && teamsList.isEmpty;
      final ValueNotifier<bool> expandedNotifier = _expandedNotifierFor(activeRoom.id ?? '');

      return ValueListenableBuilder<bool>(
        valueListenable: expandedNotifier,
        builder: (context, isExpanded, _) {
          return Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: hairline, width: 0.9),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Clean Collapsible Modern Minimalist Header
                InkWell(
                  borderRadius: BorderRadius.vertical(
                    top: const Radius.circular(16),
                    bottom: Radius.circular(isExpanded ? 0 : 16),
                  ),
                  onTap: () => expandedNotifier.value = !isExpanded,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      isMobile ? 14 : 18,
                      isMobile ? 13 : 15,
                      isMobile ? 12 : 16,
                      isMobile ? 13 : 15,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppTheme.primary(context).withOpacity(isDark ? 0.18 : 0.09),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            Remix.organization_chart,
                            size: 18,
                            color: AppTheme.primary(context),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      AppHelper.translate('class_organization_structure'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: isMobile ? 13.5 : 14,
                                        fontWeight: FontWeight.w600,
                                        color: _textPrimary(theme),
                                        letterSpacing: -0.15,
                                      ),
                                    ),
                                  ),
                                  if ((isMyHomeroom || isStudentOfficer) && myRoleTitle != null && myRoleTitle.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: pillBg,
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 5,
                                            height: 5,
                                            decoration: BoxDecoration(
                                              color: isMyHomeroom ? _teacherDotColor : _journalDotColor,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            myRoleTitle,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w600,
                                              color: _textPrimary(theme).withOpacity(0.82),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2.5),
                              Text(
                                (teacherLeaders.isEmpty && studentLeaders.isEmpty && teamsList.isEmpty && (!canSeeJournalInfo || officersList.isEmpty))
                                    ? AppHelper.translate('class_structure_and_journal_subtitle')
                                    : '${teacherLeaders.length + studentLeaders.length} ${AppHelper.translate("positions_label")} • ${teamsList.length} ${AppHelper.translate("teams_count_label")}${canSeeJournalInfo ? " • ${officersList.length} ${AppHelper.translate("journal_officers_count")}" : ""}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: _textSecondary(theme),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (canAccessJournal) ...[
                          _buildHeaderActionButton(
                            context,
                            tooltip: AppHelper.translate('open_class_journal'),
                            icon: Remix.book_read_line,
                            label: AppHelper.translate('open_class_journal'),
                            compact: useCompactIconButtons,
                            isPrimary: true,
                            onTap: () => AppRoutes.pushGlobalScreen(
                              child: ClassroomJournalScreen(classroom: activeRoom),
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        Container(
                          width: 30,
                          height: 30,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: subtleBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: hairline, width: 0.8),
                          ),
                          child: AnimatedRotation(
                            turns: isExpanded ? 0.5 : 0.0,
                            duration: const Duration(milliseconds: 180),
                            child: Icon(
                              Remix.arrow_down_s_line,
                              size: 16,
                              color: _textSecondary(theme),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 2. Collapsible Body
                AnimatedCrossFade(
                  duration: const Duration(milliseconds: 200),
                  crossFadeState: isExpanded ? CrossFadeState.showFirst : CrossFadeState.showSecond,
                  secondChild: const SizedBox.shrink(),
                  firstChild: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Divider(height: 1, color: hairline),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          isMobile ? 14 : 18,
                          12,
                          isMobile ? 14 : 18,
                          isMobile ? 14 : 16,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Subtle Secondary Action Row (View & Manage — never crowds title!)
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _buildHeaderActionButton(
                                  context,
                                  tooltip: AppHelper.translate('view_class_organization'),
                                  icon: Remix.eye_line,
                                  label: AppHelper.translate('view_class_organization'),
                                  compact: false,
                                  isPrimary: false,
                                  onTap: () => showOrganizationModal(
                                    context,
                                    activeRoom,
                                    initialEditMode: false,
                                  ),
                                ),
                                if (canManageStructure)
                                  _buildHeaderActionButton(
                                    context,
                                    tooltip: AppHelper.translate('manage_structure_short'),
                                    icon: Remix.equalizer_line,
                                    label: AppHelper.translate('manage_structure_short'),
                                    compact: false,
                                    isPrimary: false,
                                    onTap: () => showOrganizationModal(
                                      context,
                                      activeRoom,
                                      initialEditMode: true,
                                    ),
                                  ),
                              ],
                            ),

                            if (isEmptyState) ...[
                              const SizedBox(height: 12),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: subtleBg,
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(color: hairline),
                                ),
                                child: Row(
                                  children: [
                                    Icon(Remix.user_add_line, size: 15, color: _textSecondary(theme)),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        canManageStructure ? AppHelper.translate('no_structure_positions_yet') : AppHelper.translate('no_structure_positions_yet'),
                                        style: TextStyle(fontSize: 11.5, color: _textSecondary(theme)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            // Horizontal Scrollable Strip: Wali Kelas & Pengurus Inti
                            if (leaderCards.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 64,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: leaderCards.length,
                                  separatorBuilder: (_, __) => const SizedBox(width: 9),
                                  itemBuilder: (_, idx) => leaderCards[idx],
                                ),
                              ),
                            ],

                            // Dedicated Horizontal Scrollable Strip: Petugas Jurnal Kelas
                            if (journalOfficerCards.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: _journalDotColor,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    AppHelper.translate('journal_officers_count'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: _textSecondary(theme),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: _journalDotColor.withOpacity(isDark ? 0.18 : 0.10),
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      '${journalOfficerCards.length}',
                                      style: const TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: _journalDotColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 64,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  physics: const BouncingScrollPhysics(),
                                  itemCount: journalOfficerCards.length,
                                  separatorBuilder: (_, __) => const SizedBox(width: 9),
                                  itemBuilder: (_, idx) => journalOfficerCards[idx],
                                ),
                              ),
                            ],

                            // Teams & Divisions
                            if (teamsList.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Divider(height: 1, color: hairline),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Icon(Remix.layout_grid_line, size: 13, color: _textSecondary(theme)),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      AppHelper.translate('classroom_teams_and_divisions'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w600,
                                        color: _textSecondary(theme),
                                      ),
                                    ),
                                  ),
                                  if (canManageStructure)
                                    InkWell(
                                      borderRadius: BorderRadius.circular(6),
                                      onTap: () => showOrganizationModal(
                                        context,
                                        activeRoom,
                                        initialEditMode: true,
                                        initialTab: 1,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Remix.add_line, size: 13, color: _textSecondary(theme)),
                                            if (!useCompactIconButtons) ...[
                                              const SizedBox(width: 3),
                                              Text(
                                                AppHelper.translate('edit_classroom_team'),
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: _textPrimary(theme).withOpacity(0.75),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              _buildChunkedRowsGrid(
                                items: List.generate(teamsList.length, (teamIdx) {
                                  final team = teamsList[teamIdx];
                                  final leader = team.leader;

                                  return Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: subtleBg,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: hairline, width: 0.85),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Container(
                                              width: 24,
                                              height: 24,
                                              decoration: BoxDecoration(
                                                color: theme.cardColor,
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(color: hairline),
                                              ),
                                              child: Icon(
                                                _teamCategoryIcon(team.categoryKey),
                                                size: 12.5,
                                                color: _textPrimary(theme).withOpacity(0.72),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                team.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                  color: _textPrimary(theme),
                                                ),
                                              ),
                                            ),
                                            if (canSeeJournalInfo && team.isJournalOfficerTeam)
                                              Tooltip(
                                                message: AppHelper.translate('journal_officer_badge'),
                                                child: Container(
                                                  margin: const EdgeInsets.only(right: 4),
                                                  width: 6,
                                                  height: 6,
                                                  decoration: const BoxDecoration(
                                                    color: _journalDotColor,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                              ),
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                                              decoration: BoxDecoration(
                                                color: theme.cardColor,
                                                borderRadius: BorderRadius.circular(5),
                                                border: Border.all(color: hairline),
                                              ),
                                              child: Text(
                                                '${team.members.length}',
                                                style: TextStyle(
                                                  fontSize: 9.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: _textSecondary(theme),
                                                ),
                                              ),
                                            ),
                                            if (canManageStructure) ...[
                                              const SizedBox(width: 4),
                                              InkWell(
                                                borderRadius: BorderRadius.circular(5),
                                                onTap: () => showOrganizationModal(
                                                  context,
                                                  activeRoom,
                                                  initialEditMode: true,
                                                  initialTab: 1,
                                                  initialEditTeamIndex: teamIdx,
                                                ),
                                                child: Padding(
                                                  padding: const EdgeInsets.all(3),
                                                  child: Icon(Remix.more_2_fill, size: 13, color: _textSecondary(theme)),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        if (team.description.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(
                                            team.description,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontSize: 10.5, color: _textSecondary(theme)),
                                          ),
                                        ],
                                        if (team.members.isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          Wrap(
                                            spacing: 5,
                                            runSpacing: 5,
                                            children: team.members.map((m) {
                                              final bool isLead = leader != null && leader.userId == m.userId;
                                              return Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 7.5, vertical: 3),
                                                decoration: BoxDecoration(
                                                  color: theme.cardColor,
                                                  borderRadius: BorderRadius.circular(6),
                                                  border: Border.all(color: hairline),
                                                ),
                                                child: Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    if (isLead) ...[
                                                      const Icon(Remix.vip_crown_2_fill, size: 9.5, color: _teacherDotColor),
                                                      const SizedBox(width: 3.5),
                                                    ],
                                                    Flexible(
                                                      child: Text(
                                                        m.userName,
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight: isLead ? FontWeight.w600 : FontWeight.w400,
                                                          color: _textPrimary(theme),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              );
                                            }).toList(),
                                          ),
                                        ],
                                      ],
                                    ),
                                  );
                                }),
                                columns: teamCols,
                                gap: 8.5,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      );
    });
  }

  Widget _buildHeaderActionButton(
    BuildContext context, {
    required String tooltip,
    required IconData icon,
    required String label,
    required bool compact,
    required bool isPrimary,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hairline = _borderHairline(theme, isDark);
    final subtleBg = _surfaceSubtle(theme, isDark);

    final Color bgColor = isPrimary ? AppTheme.primary(context) : subtleBg;
    final Color fgColor = isPrimary ? Colors.white : _textPrimary(theme).withOpacity(0.85);

    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 8.5 : 10.5,
            vertical: 7.5,
          ),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(8),
            border: isPrimary ? null : Border.all(color: hairline),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14.5,
                color: fgColor,
              ),
              if (!compact) ...[
                const SizedBox(width: 5.5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: fgColor,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChunkedRowsGrid({
    required List<Widget> items,
    required int columns,
    required double gap,
  }) {
    final List<Widget> rows = [];
    for (int i = 0; i < items.length; i += columns) {
      final int end = (i + columns < items.length) ? i + columns : items.length;
      final List<Widget> rowChildren = [];
      for (int j = i; j < i + columns; j++) {
        if (j > i) {
          rowChildren.add(SizedBox(width: gap));
        }
        if (j < end) {
          rowChildren.add(Expanded(child: items[j]));
        } else {
          rowChildren.add(const Expanded(child: SizedBox.shrink()));
        }
      }
      if (rows.isNotEmpty) {
        rows.add(SizedBox(height: gap));
      }
      rows.add(
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: rowChildren,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: rows,
    );
  }

  /// Kartu Anggota Struktur yang Tenang, Modern, dan Tidak Noisy:
  /// - Avatar netral dengan bingkai tipis
  /// - Nama anggota jelas (w600)
  /// - Jabatan menggunakan warna slate lembut + indikator titik halus (bukan teks berwarna mencolok)
  Widget _buildMinimalStructureMemberCard(
    BuildContext context, {
    required String roleTitle,
    required String userName,
    String? userImage,
    required int? levelNumber,
    required IconData icon,
    required bool isJournalOfficer,
    required bool isTeacher,
  }) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final hairline = _borderHairline(theme, isDark);
    final subtleBg = _surfaceSubtle(theme, isDark);
    final pillBg = _surfacePill(theme, isDark);

    final Color avatarTint = isTeacher ? _teacherDotColor : (isJournalOfficer ? _journalDotColor : AppTheme.primary(context));

    return Container(
      constraints: const BoxConstraints(minWidth: 196, maxWidth: 248),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: subtleBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: hairline, width: 0.85),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ImageWidget(
            width: 36,
            height: 36,
            borderRadius: 18,
            imageUrl: userImage,
            initial: AppHelper.getInitials(userName),
            bgColor: avatarTint.withOpacity(isDark ? 0.22 : 0.12),
            initialFontSize: 11.5,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  userName.isNotEmpty ? userName : '-',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: _textPrimary(theme),
                  ),
                ),
                const SizedBox(height: 2.5),
                Row(
                  children: [
                    Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: isTeacher ? _teacherDotColor : _textSecondary(theme).withOpacity(0.55),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        roleTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w400,
                          color: _textSecondary(theme),
                        ),
                      ),
                    ),
                    if (levelNumber != null) ...[
                      const SizedBox(width: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4.5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          'L$levelNumber',
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w600,
                            color: _textSecondary(theme),
                          ),
                        ),
                      ),
                    ],
                    if (isJournalOfficer) ...[
                      const SizedBox(width: 5),
                      Tooltip(
                        message: AppHelper.translate('journal_officer_badge'),
                        child: const Icon(
                          Remix.book_read_line,
                          size: 11,
                          color: _journalDotColor,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // MODAL ORGANISASI KELAS (CLEAN, MODERN, & USER-FRIENDLY)
  // ===========================================================================
  void showOrganizationModal(
    BuildContext context,
    ClassroomModel rawRoom, {
    bool initialEditMode = false,
    int initialTab = 0,
    int? initialEditTeamIndex,
  }) {
    final ClassroomModel room = _classroomController.resolveLatestClassroom(rawRoom);
    final bool canManageStudents = _classroomController.canManageStructureAndOfficers(room);
    final bool canManageTeachers = _classroomController.canManageTeacherStructureRoles(room);

    final bool effectiveStartEdit = initialEditMode && canManageStudents;
    if (canManageStudents) {
      _classroomController.ensureClassroomMembersLoaded(
        room.id ?? '',
        runningYear: room.runningYear,
        force: true,
      );
    }

    final ValueNotifier<bool> isEditModeVN = ValueNotifier<bool>(effectiveStartEdit);
    final ValueNotifier<int> activeTabVN = ValueNotifier<int>(initialTab);

    final List<ClassroomStructureMember> initialStructureList = room.structureMembers.map((e) => e.copyWith()).toList();
    if (!initialStructureList.any((m) => m.memberType == 'teacher') && room.homeroomTeacherName != null && room.homeroomTeacherName!.trim().isNotEmpty) {
      initialStructureList.insert(
        0,
        ClassroomStructureMember(
          id: 'homeroom_legacy_${room.id ?? "cls"}',
          roleTitle: AppHelper.translate('homeroom_teacher_role'),
          roleKey: 'homeroom_teacher',
          level: 1,
          memberType: 'teacher',
          userId: room.homeroomTeacherId ?? '',
          userName: room.homeroomTeacherName!,
          userImage: room.homeroomTeacherImage,
          orderIndex: 0,
        ),
      );
    }

    final ValueNotifier<List<ClassroomStructureMember>> tempStructure = ValueNotifier<List<ClassroomStructureMember>>(initialStructureList);
    final ValueNotifier<List<ClassroomTeam>> tempTeams = ValueNotifier<List<ClassroomTeam>>(
      room.classroomTeams.map((e) => e.copyWith()).toList(),
    );
    final ValueNotifier<List<ClassroomJournalOfficer>> tempOfficers = ValueNotifier<List<ClassroomJournalOfficer>>(
      room.effectiveJournalOfficers.map((e) => e.copyWith()).toList(),
    );

    // --- State Tab 0: Struktur Pengurus ---
    final ValueNotifier<int?> editingStructureIdxVN = ValueNotifier<int?>(null);
    final roleTitleCtrl = TextEditingController(
      text: AppHelper.translate('captain_role'),
    );
    final structureCandidateSearchCtrl = TextEditingController();
    final ValueNotifier<String> structureCandidateSearchQueryVN = ValueNotifier<String>('');
    final ValueNotifier<String> selectedMemberType = ValueNotifier<String>('student');
    final ValueNotifier<String> selectedRoleKey = ValueNotifier<String>('captain');
    final ValueNotifier<int> selectedLevelVN = ValueNotifier<int>(1);
    final ValueNotifier<UserModel?> selectedCandidate = ValueNotifier<UserModel?>(null);
    final ValueNotifier<bool> grantJournalAccess = ValueNotifier<bool>(false);

    // --- State Tab 1: Tim & Komite Kelas ---
    final ValueNotifier<int?> editingTeamIdxVN = ValueNotifier<int?>(null);
    final teamNameCtrl = TextEditingController();
    final teamDescCtrl = TextEditingController();
    final teamStudentSearchCtrl = TextEditingController();
    final ValueNotifier<String> teamStudentSearchQueryVN = ValueNotifier<String>('');
    final ValueNotifier<String> teamCategoryVN = ValueNotifier<String>('security');
    final ValueNotifier<bool> teamJournalAccessVN = ValueNotifier<bool>(false);
    final ValueNotifier<List<ClassroomTeamMember>> draftTeamMembersVN = ValueNotifier<List<ClassroomTeamMember>>([]);

    // --- State Tab 2: Petugas Jurnal ---
    final studentIdQuickCtrl = TextEditingController();
    final ValueNotifier<String> officerSearchQueryVN = ValueNotifier<String>('');
    final officerRoleLabelCtrl = TextEditingController(
      text: AppHelper.translate('class_journal_officer'),
    );

    void loadTeamIntoForm(int index, ClassroomTeam team) {
      editingTeamIdxVN.value = index;
      teamNameCtrl.text = team.name;
      teamDescCtrl.text = team.description;
      teamCategoryVN.value = team.categoryKey.isNotEmpty ? team.categoryKey : 'security';
      teamJournalAccessVN.value = team.isJournalOfficerTeam;
      draftTeamMembersVN.value = team.members.map((e) => e.copyWith()).toList();
    }

    void resetTeamForm() {
      editingTeamIdxVN.value = null;
      teamNameCtrl.clear();
      teamDescCtrl.clear();
      teamCategoryVN.value = 'security';
      teamJournalAccessVN.value = false;
      draftTeamMembersVN.value = [];
    }

    if (initialEditTeamIndex != null && initialEditTeamIndex >= 0 && initialEditTeamIndex < tempTeams.value.length) {
      loadTeamIntoForm(
        initialEditTeamIndex,
        tempTeams.value[initialEditTeamIndex],
      );
    }

    void loadStructureIntoForm(int index, ClassroomStructureMember member) {
      if (member.isTeacherRole && !canManageTeachers) return;
      editingStructureIdxVN.value = index;
      selectedMemberType.value = canManageTeachers ? member.memberType : 'student';
      selectedRoleKey.value = member.roleKey;
      selectedLevelVN.value = member.level;
      roleTitleCtrl.text = member.roleTitle;
      grantJournalAccess.value = member.isJournalOfficer;
      structureCandidateSearchCtrl.clear();
      structureCandidateSearchQueryVN.value = '';
      final pool = member.memberType == 'teacher' ? _classroomController.availableTeachers : _classroomController.classroomStudents;
      selectedCandidate.value =
          pool.firstWhereOrNull((u) => u.id == member.userId) ??
          UserModel(
            id: member.userId,
            name: member.userName,
            image: member.userImage,
            regId: member.userIdNumber,
          );
    }

    void resetStructureForm() {
      editingStructureIdxVN.value = null;
      final curType = canManageTeachers ? selectedMemberType.value : 'student';
      final defKey = curType == 'teacher' ? 'homeroom_teacher' : 'captain';
      selectedRoleKey.value = defKey;
      selectedLevelVN.value = 1;
      roleTitleCtrl.text = _defaultTitleForRoleKey(defKey, curType);
      structureCandidateSearchCtrl.clear();
      structureCandidateSearchQueryVN.value = '';
      selectedCandidate.value = null;
      grantJournalAccess.value = false;
    }

    void sortTempStructure(List<ClassroomStructureMember> list) {
      list.sort((a, b) {
        if (a.isTeacherRole != b.isTeacherRole) {
          return a.isTeacherRole ? -1 : 1;
        }
        final cmpLevel = a.level.compareTo(b.level);
        if (cmpLevel != 0) return cmpLevel;
        final cmpDef =
            ClassroomStructureMember.defaultLevelForKey(
              a.roleKey,
              a.memberType,
            ).compareTo(
              ClassroomStructureMember.defaultLevelForKey(b.roleKey, b.memberType),
            );
        if (cmpDef != 0) return cmpDef;
        return a.orderIndex.compareTo(b.orderIndex);
      });
      for (int i = 0; i < list.length; i++) {
        list[i] = list[i].copyWith(orderIndex: i);
      }
    }

    bool applyStructureDraftFromForm({bool showErrorIfIncomplete = false}) {
      final u = selectedCandidate.value;
      if (u == null) {
        if (showErrorIfIncomplete) {
          AppSnackbar.error(
            context,
            AppHelper.translate('fill_required_field'),
          );
        }
        return false;
      }

      final effectiveType = canManageTeachers ? selectedMemberType.value : 'student';
      final rawTitle = roleTitleCtrl.text.trim();
      final effectiveTitle = rawTitle.isNotEmpty ? rawTitle : _defaultTitleForRoleKey(selectedRoleKey.value, effectiveType);

      final resolvedKey = ClassroomStructureMember.normalizeRoleKey(
        selectedRoleKey.value,
        effectiveTitle,
        effectiveType,
      );

      final editingIdx = editingStructureIdxVN.value;
      final nextList = [...tempStructure.value];

      int? targetIdx = editingIdx;
      if (targetIdx == null && effectiveType == 'teacher' && resolvedKey == 'homeroom_teacher') {
        final existingHomeroomIdx = nextList.indexWhere((m) => m.isPrimaryHomeroomRole);
        if (existingHomeroomIdx >= 0) {
          targetIdx = existingHomeroomIdx;
        }
      }

      final memberObj = ClassroomStructureMember(
        id: targetIdx != null && targetIdx >= 0 && targetIdx < nextList.length ? nextList[targetIdx].id : 'role_${DateTime.now().microsecondsSinceEpoch}',
        roleTitle: effectiveTitle,
        roleKey: resolvedKey,
        level: selectedLevelVN.value,
        memberType: effectiveType,
        userId: u.id ?? '',
        userName: u.name ?? '',
        userImage: u.image,
        userIdNumber: u.regId,
        orderIndex: targetIdx ?? nextList.length,
        isJournalOfficer: effectiveType == 'student' && grantJournalAccess.value,
      );

      if (targetIdx != null && targetIdx >= 0 && targetIdx < nextList.length) {
        nextList[targetIdx] = memberObj;
      } else {
        nextList.add(memberObj);
      }

      sortTempStructure(nextList);
      tempStructure.value = nextList;

      if (effectiveType == 'student' && grantJournalAccess.value && !tempOfficers.value.any((o) => o.userId == u.id)) {
        tempOfficers.value = [
          ...tempOfficers.value,
          ClassroomJournalOfficer(
            userId: u.id ?? '',
            userName: u.name ?? '',
            userImage: u.image,
            userIdNumber: u.regId,
            roleLabel: effectiveTitle,
          ),
        ];
      }

      resetStructureForm();
      return true;
    }

    bool applyTeamDraftFromForm({bool showErrorIfIncomplete = false}) {
      final tName = teamNameCtrl.text.trim();
      if (tName.isEmpty || draftTeamMembersVN.value.isEmpty) {
        if (showErrorIfIncomplete) {
          AppSnackbar.error(
            context,
            AppHelper.translate('fill_required_field'),
          );
        }
        return false;
      }
      final editingTIdx = editingTeamIdxVN.value;
      final nextTeams = [...tempTeams.value];
      final teamObj = ClassroomTeam(
        id: editingTIdx != null && editingTIdx >= 0 && editingTIdx < nextTeams.length ? nextTeams[editingTIdx].id : 'team_${DateTime.now().microsecondsSinceEpoch}',
        name: tName,
        categoryKey: teamCategoryVN.value.isNotEmpty ? teamCategoryVN.value : ClassroomTeam.inferCategoryKey(tName),
        description: teamDescCtrl.text.trim(),
        orderIndex: editingTIdx ?? nextTeams.length,
        isJournalOfficerTeam: teamJournalAccessVN.value,
        members: draftTeamMembersVN.value.map((m) => m.copyWith()).toList(),
      );

      if (editingTIdx != null && editingTIdx >= 0 && editingTIdx < nextTeams.length) {
        nextTeams[editingTIdx] = teamObj;
      } else {
        nextTeams.add(teamObj);
      }
      tempTeams.value = nextTeams;

      if (teamObj.isJournalOfficerTeam) {
        final nextOfficers = [...tempOfficers.value];
        for (final tm in teamObj.members) {
          if (!nextOfficers.any((o) => o.userId == tm.userId)) {
            nextOfficers.add(
              ClassroomJournalOfficer(
                userId: tm.userId,
                userName: tm.userName,
                userImage: tm.userImage,
                userIdNumber: tm.userIdNumber,
                roleLabel: tm.isLeader ? '${AppHelper.translate("team_leader_short")} $tName' : tName,
              ),
            );
          }
        }
        tempOfficers.value = nextOfficers;
      }
      resetTeamForm();
      return true;
    }

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 760),
      builder: (ctx) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final borderColor = _borderHairline(theme, isDark);
        final subtleBg = _surfaceSubtle(theme, isDark);
        final pillBg = _surfacePill(theme, isDark);
        final double modalWidth = MediaQuery.of(ctx).size.width;
        final bool isNarrowModal = modalWidth < 560;
        final Color darkActionBg = isDark ? Colors.white : const Color(0xFF0F172A);
        final Color darkActionFg = isDark ? const Color(0xFF0F172A) : Colors.white;

        return ValueListenableBuilder<bool>(
          valueListenable: isEditModeVN,
          builder: (_, isEditMode, __) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.88,
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
                border: Border.all(color: borderColor),
              ),
              padding: EdgeInsets.fromLTRB(
                isNarrowModal ? 16 : 22,
                12,
                isNarrowModal ? 16 : 22,
                18,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: borderColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Modal Header
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEditMode ? '${AppHelper.translate("manage_class_structure_and_officers")} • ${room.name ?? ""}' : '${AppHelper.translate("class_organization_structure")} • ${room.name ?? ""}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: isNarrowModal ? 14 : 15,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary(theme),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isEditMode
                                  ? (canManageTeachers
                                        ? AppHelper.translate(
                                            'homeroom_can_manage_teams_desc',
                                          )
                                        : AppHelper.translate(
                                            'homeroom_student_only_edit_desc',
                                          ))
                                  : AppHelper.translate(
                                      'view_class_organization_subtitle',
                                    ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: _textSecondary(theme),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (canManageStudents) ...[
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => isEditModeVN.value = !isEditMode,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: isNarrowModal ? 9 : 11,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: subtleBg,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  isEditMode ? Remix.eye_line : Remix.equalizer_line,
                                  size: 14,
                                  color: _textPrimary(theme),
                                ),
                                if (!isNarrowModal) ...[
                                  const SizedBox(width: 5),
                                  Text(
                                    isEditMode
                                        ? AppHelper.translate(
                                            'switch_to_view_mode',
                                          )
                                        : AppHelper.translate(
                                            'switch_to_edit_mode',
                                          ),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: _textPrimary(theme),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => Navigator.pop(ctx),
                        child: Container(
                          padding: const EdgeInsets.all(6.5),
                          decoration: BoxDecoration(
                            color: subtleBg,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: borderColor),
                          ),
                          child: Icon(
                            Remix.close_line,
                            size: 16,
                            color: _textSecondary(theme),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ===========================================================
                  // 1. TAMPILAN MODE LIHAT (VIEW MODE)
                  // ===========================================================
                  if (!isEditMode)
                    Expanded(
                      child: ValueListenableBuilder<List<ClassroomStructureMember>>(
                        valueListenable: tempStructure,
                        builder: (_, curStructure, __) {
                          return ValueListenableBuilder<List<ClassroomTeam>>(
                            valueListenable: tempTeams,
                            builder: (_, curTeams, __) {
                              return ValueListenableBuilder<List<ClassroomJournalOfficer>>(
                                valueListenable: tempOfficers,
                                builder: (_, curOfficers, __) {
                                  return _buildReadOnlyOrganizationView(
                                    ctx,
                                    room: room,
                                    structureList: curStructure,
                                    teamsList: curTeams,
                                    officersList: curOfficers,
                                    borderColor: borderColor,
                                    isDark: isDark,
                                    isNarrowModal: isNarrowModal,
                                  );
                                },
                              );
                            },
                          );
                        },
                      ),
                    )
                  else ...[
                    // =========================================================
                    // 2. TAMPILAN MODE EDIT (CLEAN SEGMENTED TABS)
                    // =========================================================
                    ValueListenableBuilder<int>(
                      valueListenable: activeTabVN,
                      builder: (_, currentTab, __) {
                        final tabs = [
                          (
                            0,
                            AppHelper.translate('class_organization_structure'),
                            Remix.organization_chart,
                          ),
                          (
                            1,
                            AppHelper.translate(
                              'classroom_teams_and_divisions',
                            ),
                            Remix.layout_grid_line,
                          ),
                          (
                            2,
                            AppHelper.translate('class_journal_officers_title'),
                            Remix.book_read_line,
                          ),
                        ];
                        return Container(
                          padding: const EdgeInsets.all(3.5),
                          decoration: BoxDecoration(
                            color: pillBg,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            children: tabs.map((t) {
                              final bool isSel = currentTab == t.$1;
                              return Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(7),
                                  onTap: () => activeTabVN.value = t.$1,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                      horizontal: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSel ? theme.cardColor : Colors.transparent,
                                      borderRadius: BorderRadius.circular(7),
                                      border: isSel ? Border.all(color: borderColor) : null,
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          t.$3,
                                          size: 13.5,
                                          color: isSel ? _textPrimary(theme) : _textSecondary(theme),
                                        ),
                                        const SizedBox(width: 5),
                                        Flexible(
                                          child: Text(
                                            t.$2,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: isNarrowModal ? 10.5 : 11.5,
                                              fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                                              color: isSel ? _textPrimary(theme) : _textSecondary(theme),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 14),

                    Expanded(
                      child: Obx(() {
                        if (_classroomController.isLoadingStructureMembers.value) {
                          return const Center(child: LoadingAnimationWidget());
                        }

                        return ValueListenableBuilder<int>(
                          valueListenable: activeTabVN,
                          builder: (_, currentTab, __) {
                            if (currentTab == 0) {
                              // -----------------------------------------------
                              // TAB 0: STRUKTUR PENGURUS (CLEAN & USER-FRIENDLY)
                              // -----------------------------------------------
                              return SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: EdgeInsets.all(
                                        isNarrowModal ? 13 : 16,
                                      ),
                                      decoration: BoxDecoration(
                                        color: subtleBg,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: ValueListenableBuilder<int?>(
                                        valueListenable: editingStructureIdxVN,
                                        builder: (_, editingIdx, __) {
                                          return ValueListenableBuilder<String>(
                                            valueListenable: selectedMemberType,
                                            builder: (_, rawMType, __) {
                                              final String mType = canManageTeachers ? rawMType : 'student';
                                              final pool = mType == 'teacher' ? _classroomController.availableTeachers : _classroomController.classroomStudents;

                                              final studentKeys = [
                                                (
                                                  'captain',
                                                  AppHelper.translate(
                                                    'captain_role',
                                                  ),
                                                  1,
                                                ),
                                                (
                                                  'vice_captain',
                                                  AppHelper.translate(
                                                    'vice_captain_role',
                                                  ),
                                                  2,
                                                ),
                                                (
                                                  'secretary',
                                                  AppHelper.translate(
                                                    'secretary',
                                                  ),
                                                  3,
                                                ),
                                                (
                                                  'treasurer',
                                                  AppHelper.translate(
                                                    'treasurer',
                                                  ),
                                                  4,
                                                ),
                                                (
                                                  'coordinator',
                                                  AppHelper.translate(
                                                    'coordinator_role',
                                                  ),
                                                  5,
                                                ),
                                                (
                                                  'member',
                                                  AppHelper.translate(
                                                    'student_board',
                                                  ),
                                                  6,
                                                ),
                                              ];

                                              final teacherKeys = [
                                                (
                                                  'homeroom_teacher',
                                                  AppHelper.translate(
                                                    'homeroom_teacher_role',
                                                  ),
                                                  1,
                                                ),
                                                (
                                                  'co_homeroom_teacher',
                                                  AppHelper.translate(
                                                    'co_homeroom_teacher',
                                                  ),
                                                  2,
                                                ),
                                                (
                                                  'pastoral_advisor',
                                                  AppHelper.translate(
                                                    'pastoral_advisor',
                                                  ),
                                                  3,
                                                ),
                                                (
                                                  'academic_advisor',
                                                  AppHelper.translate(
                                                    'academic_advisor',
                                                  ),
                                                  4,
                                                ),
                                              ];

                                              final allPresetTitles = {
                                                ...studentKeys.map((e) => e.$2),
                                                ...teacherKeys.map((e) => e.$2),
                                              };

                                              return Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  // Baris Judul Form & Segmented Toggle (Siswa vs Guru/Wali Kelas)
                                                  Row(
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          editingIdx != null
                                                              ? AppHelper.translate(
                                                                  'edit_structure_position',
                                                                )
                                                              : AppHelper.translate(
                                                                  'add_new_dynamic_position',
                                                                ),
                                                          style: TextStyle(
                                                            fontSize: 12.5,
                                                            fontWeight: FontWeight.w600,
                                                            color: _textPrimary(
                                                              theme,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                      if (editingIdx != null)
                                                        Padding(
                                                          padding: const EdgeInsets.only(
                                                            right: 8,
                                                          ),
                                                          child: InkWell(
                                                            onTap: resetStructureForm,
                                                            child: Text(
                                                              AppHelper.translate(
                                                                'cancel_edit',
                                                              ),
                                                              style: const TextStyle(
                                                                fontSize: 11,
                                                                fontWeight: FontWeight.w600,
                                                                color: _dangerSoftColor,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      if (canManageTeachers)
                                                        Container(
                                                          padding: const EdgeInsets.all(2.5),
                                                          decoration: BoxDecoration(
                                                            color: pillBg,
                                                            borderRadius: BorderRadius.circular(
                                                              8,
                                                            ),
                                                            border: Border.all(
                                                              color: borderColor,
                                                            ),
                                                          ),
                                                          child: Row(
                                                            mainAxisSize: MainAxisSize.min,
                                                            children: [
                                                              _buildCleanSegmentOption(
                                                                theme,
                                                                label: AppHelper.translate(
                                                                  'student',
                                                                ),
                                                                active: mType == 'student',
                                                                borderColor: borderColor,
                                                                onTap: () {
                                                                  selectedMemberType.value = 'student';
                                                                  selectedRoleKey.value = 'captain';
                                                                  selectedLevelVN.value = 1;
                                                                  selectedCandidate.value = null;
                                                                  if (roleTitleCtrl.text.trim().isEmpty ||
                                                                      allPresetTitles.contains(
                                                                        roleTitleCtrl.text.trim(),
                                                                      )) {
                                                                    roleTitleCtrl.text = _defaultTitleForRoleKey(
                                                                      'captain',
                                                                      'student',
                                                                    );
                                                                  }
                                                                },
                                                              ),
                                                              _buildCleanSegmentOption(
                                                                theme,
                                                                label: '${AppHelper.translate("teacher")} / Staff',
                                                                active: mType == 'teacher',
                                                                borderColor: borderColor,
                                                                onTap: () {
                                                                  selectedMemberType.value = 'teacher';
                                                                  selectedRoleKey.value = 'homeroom_teacher';
                                                                  selectedLevelVN.value = 1;
                                                                  selectedCandidate.value = null;
                                                                  if (roleTitleCtrl.text.trim().isEmpty ||
                                                                      allPresetTitles.contains(
                                                                        roleTitleCtrl.text.trim(),
                                                                      )) {
                                                                    roleTitleCtrl.text = _defaultTitleForRoleKey(
                                                                      'homeroom_teacher',
                                                                      'teacher',
                                                                    );
                                                                  }
                                                                },
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 12),

                                                  // Pilihan Jabatan Cepat (Clean Pills Tanpa Kode Teknis)
                                                  ValueListenableBuilder<String>(
                                                    valueListenable: selectedRoleKey,
                                                    builder: (_, curRKey, __) {
                                                      final items = mType == 'teacher' ? teacherKeys : studentKeys;
                                                      return Wrap(
                                                        spacing: 6,
                                                        runSpacing: 6,
                                                        children: items.map((lv) {
                                                          final bool isSel = curRKey == lv.$1;
                                                          return InkWell(
                                                            borderRadius: BorderRadius.circular(
                                                              8,
                                                            ),
                                                            onTap: () {
                                                              selectedRoleKey.value = lv.$1;
                                                              selectedLevelVN.value = lv.$3;
                                                              if (roleTitleCtrl.text.trim().isEmpty ||
                                                                  allPresetTitles.contains(
                                                                    roleTitleCtrl.text.trim(),
                                                                  )) {
                                                                roleTitleCtrl.text = lv.$2;
                                                              }
                                                            },
                                                            child: Container(
                                                              padding: const EdgeInsets.symmetric(
                                                                horizontal: 10,
                                                                vertical: 6,
                                                              ),
                                                              decoration: BoxDecoration(
                                                                color: isSel ? darkActionBg : theme.cardColor,
                                                                borderRadius: BorderRadius.circular(
                                                                  8,
                                                                ),
                                                                border: Border.all(
                                                                  color: isSel ? darkActionBg : borderColor,
                                                                ),
                                                              ),
                                                              child: Text(
                                                                lv.$2,
                                                                style: TextStyle(
                                                                  fontSize: 11,
                                                                  fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                                                                  color: isSel
                                                                      ? darkActionFg
                                                                      : _textPrimary(
                                                                          theme,
                                                                        ),
                                                                ),
                                                              ),
                                                            ),
                                                          );
                                                        }).toList(),
                                                      );
                                                    },
                                                  ),
                                                  const SizedBox(height: 12),

                                                  // Nama Jabatan & Level Hierarki
                                                  Row(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Expanded(
                                                        flex: 7,
                                                        child: Column(
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          children: [
                                                            _buildDialogFieldLabel(
                                                              context,
                                                              AppHelper.translate(
                                                                'position_role_name_label',
                                                              ),
                                                              isRequired: true,
                                                            ),
                                                            TextField(
                                                              controller: roleTitleCtrl,
                                                              style: const TextStyle(
                                                                fontSize: 12.5,
                                                              ),
                                                              decoration: _cleanBoxDecoration(
                                                                context,
                                                                hintText: AppHelper.translate(
                                                                  'position_role_name_hint',
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(width: 10),
                                                      Expanded(
                                                        flex: 4,
                                                        child: Column(
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          children: [
                                                            _buildDialogFieldLabel(
                                                              context,
                                                              AppHelper.translate(
                                                                'hierarchy_level_label',
                                                              ),
                                                            ),
                                                            ValueListenableBuilder<int>(
                                                              valueListenable: selectedLevelVN,
                                                              builder:
                                                                  (
                                                                    _,
                                                                    curLv,
                                                                    __,
                                                                  ) {
                                                                    return DropdownButtonFormField<int>(
                                                                      value: curLv.clamp(
                                                                        1,
                                                                        6,
                                                                      ),
                                                                      isExpanded: true,
                                                                      style: TextStyle(
                                                                        fontSize: 12.5,
                                                                        fontWeight: FontWeight.w600,
                                                                        color: _textPrimary(
                                                                          theme,
                                                                        ),
                                                                      ),
                                                                      decoration: _cleanBoxDecoration(
                                                                        context,
                                                                        hintText: 'Level',
                                                                      ),
                                                                      items: List.generate(
                                                                        6,
                                                                        (idx) => DropdownMenuItem(
                                                                          value: idx + 1,
                                                                          child: Text(
                                                                            'Level ${idx + 1}',
                                                                          ),
                                                                        ),
                                                                      ),
                                                                      onChanged: (v) {
                                                                        if (v != null) {
                                                                          selectedLevelVN.value = v;
                                                                        }
                                                                      },
                                                                    );
                                                                  },
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 12),

                                                  // Pencarian Siswa / Guru
                                                  _buildDialogFieldLabel(
                                                    context,
                                                    mType == 'teacher'
                                                        ? '${AppHelper.translate("select_teacher")} / Staff'
                                                        : AppHelper.translate(
                                                            'select_student',
                                                          ),
                                                    isRequired: true,
                                                  ),
                                                  TextField(
                                                    controller: structureCandidateSearchCtrl,
                                                    onChanged: (val) => structureCandidateSearchQueryVN.value = val,
                                                    style: const TextStyle(
                                                      fontSize: 12.5,
                                                    ),
                                                    decoration: _cleanBoxDecoration(
                                                      context,
                                                      hintText: mType == 'teacher'
                                                          ? AppHelper.translate(
                                                              'search_teacher_name',
                                                            )
                                                          : AppHelper.translate(
                                                              'search_student_name_or_id',
                                                            ),
                                                      prefixIcon: Icon(
                                                        Remix.search_line,
                                                        size: 15,
                                                        color: _textSecondary(
                                                          theme,
                                                        ),
                                                      ),
                                                      suffixIcon: ValueListenableBuilder<String>(
                                                        valueListenable: structureCandidateSearchQueryVN,
                                                        builder: (_, qVal, __) {
                                                          if (qVal.isEmpty) {
                                                            return const SizedBox.shrink();
                                                          }
                                                          return IconButton(
                                                            icon: Icon(
                                                              Remix.close_circle_line,
                                                              size: 15,
                                                              color: _textSecondary(
                                                                theme,
                                                              ),
                                                            ),
                                                            onPressed: () {
                                                              structureCandidateSearchCtrl.clear();
                                                              structureCandidateSearchQueryVN.value = '';
                                                            },
                                                          );
                                                        },
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 8),
                                                  Container(
                                                    height: 175,
                                                    decoration: BoxDecoration(
                                                      color: theme.cardColor,
                                                      borderRadius: BorderRadius.circular(
                                                        10,
                                                      ),
                                                      border: Border.all(
                                                        color: borderColor,
                                                      ),
                                                    ),
                                                    child: ValueListenableBuilder<String>(
                                                      valueListenable: structureCandidateSearchQueryVN,
                                                      builder: (_, qStr, __) {
                                                        final q = qStr.trim().toLowerCase();
                                                        final filteredPool = pool.where((u) {
                                                          if (q.isEmpty) {
                                                            return true;
                                                          }
                                                          final n = (u.name ?? '').toLowerCase();
                                                          final rId = (u.regId ?? '').toLowerCase();
                                                          final uRole = (u.role ?? '').toLowerCase();
                                                          final uid = (u.id ?? '').toLowerCase();
                                                          return n.contains(
                                                                q,
                                                              ) ||
                                                              rId.contains(q) ||
                                                              uRole.contains(
                                                                q,
                                                              ) ||
                                                              uid.contains(q);
                                                        }).toList();

                                                        if (filteredPool.isEmpty) {
                                                          return Center(
                                                            child: Text(
                                                              AppHelper.translate(
                                                                'no_matching_records',
                                                              ),
                                                              style: TextStyle(
                                                                fontSize: 12,
                                                                color: _textSecondary(
                                                                  theme,
                                                                ),
                                                              ),
                                                            ),
                                                          );
                                                        }

                                                        return ValueListenableBuilder<UserModel?>(
                                                          valueListenable: selectedCandidate,
                                                          builder: (_, selUser, __) {
                                                            return ListView.separated(
                                                              padding: const EdgeInsets.all(6),
                                                              itemCount: filteredPool.length,
                                                              separatorBuilder: (_, __) => const SizedBox(
                                                                height: 3,
                                                              ),
                                                              itemBuilder: (_, idx) {
                                                                final u = filteredPool[idx];
                                                                final bool isSel = selUser?.id == u.id;
                                                                final String roleLower = (u.role ?? '').toLowerCase();
                                                                final String roleBadge = roleLower == 'staff'
                                                                    ? 'Staff'
                                                                    : (roleLower == 'principal'
                                                                          ? 'Principal'
                                                                          : AppHelper.translate(
                                                                              'teacher',
                                                                            ));

                                                                return InkWell(
                                                                  borderRadius: BorderRadius.circular(
                                                                    8,
                                                                  ),
                                                                  onTap: () {
                                                                    selectedCandidate.value = u;
                                                                    if (roleTitleCtrl.text.trim().isEmpty) {
                                                                      roleTitleCtrl.text = _defaultTitleForRoleKey(
                                                                        selectedRoleKey.value,
                                                                        mType,
                                                                      );
                                                                    }
                                                                  },
                                                                  child: Container(
                                                                    padding: const EdgeInsets.symmetric(
                                                                      horizontal: 10,
                                                                      vertical: 7,
                                                                    ),
                                                                    decoration: BoxDecoration(
                                                                      color: isSel ? pillBg : Colors.transparent,
                                                                      borderRadius: BorderRadius.circular(
                                                                        8,
                                                                      ),
                                                                      border: Border.all(
                                                                        color: isSel
                                                                            ? _textPrimary(
                                                                                theme,
                                                                              ).withOpacity(
                                                                                0.28,
                                                                              )
                                                                            : Colors.transparent,
                                                                      ),
                                                                    ),
                                                                    child: Row(
                                                                      children: [
                                                                        ImageWidget(
                                                                          width: 28,
                                                                          height: 28,
                                                                          borderRadius: 7,
                                                                          imageUrl: u.image,
                                                                          initial: AppHelper.getInitials(
                                                                            u.name,
                                                                          ),
                                                                          bgColor: subtleBg,
                                                                          initialFontSize: 10,
                                                                        ),
                                                                        const SizedBox(
                                                                          width: 9,
                                                                        ),
                                                                        Expanded(
                                                                          child: Column(
                                                                            crossAxisAlignment: CrossAxisAlignment.start,
                                                                            children: [
                                                                              Text(
                                                                                u.name ?? '-',
                                                                                maxLines: 1,
                                                                                overflow: TextOverflow.ellipsis,
                                                                                style: TextStyle(
                                                                                  fontSize: 12,
                                                                                  fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                                                                                  color: _textPrimary(
                                                                                    theme,
                                                                                  ),
                                                                                ),
                                                                              ),
                                                                              if ((u.regId != null && u.regId!.isNotEmpty) || mType == 'teacher')
                                                                                Text(
                                                                                  [
                                                                                    if (mType == 'teacher') roleBadge,
                                                                                    if (u.regId != null && u.regId!.isNotEmpty) 'ID: ${u.regId}',
                                                                                  ].join(' • '),
                                                                                  maxLines: 1,
                                                                                  overflow: TextOverflow.ellipsis,
                                                                                  style: TextStyle(
                                                                                    fontSize: 10,
                                                                                    color: _textSecondary(
                                                                                      theme,
                                                                                    ),
                                                                                  ),
                                                                                ),
                                                                            ],
                                                                          ),
                                                                        ),
                                                                        if (isSel)
                                                                          Icon(
                                                                            Remix.checkbox_circle_fill,
                                                                            size: 16,
                                                                            color: _textPrimary(
                                                                              theme,
                                                                            ),
                                                                          ),
                                                                      ],
                                                                    ),
                                                                  ),
                                                                );
                                                              },
                                                            );
                                                          },
                                                        );
                                                      },
                                                    ),
                                                  ),
                                                  const SizedBox(height: 11),

                                                  Wrap(
                                                    spacing: 10,
                                                    runSpacing: 10,
                                                    alignment: WrapAlignment.spaceBetween,
                                                    crossAxisAlignment: WrapCrossAlignment.center,
                                                    children: [
                                                      if (mType == 'student')
                                                        ValueListenableBuilder<bool>(
                                                          valueListenable: grantJournalAccess,
                                                          builder: (_, grant, __) {
                                                            return InkWell(
                                                              onTap: () => grantJournalAccess.value = !grant,
                                                              child: Row(
                                                                mainAxisSize: MainAxisSize.min,
                                                                children: [
                                                                  Icon(
                                                                    grant ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                                                    size: 16,
                                                                    color: grant
                                                                        ? _journalDotColor
                                                                        : _textSecondary(
                                                                            theme,
                                                                          ),
                                                                  ),
                                                                  const SizedBox(
                                                                    width: 6,
                                                                  ),
                                                                  Flexible(
                                                                    child: Text(
                                                                      AppHelper.translate(
                                                                        'grant_class_journal_officer_access',
                                                                      ),
                                                                      style: TextStyle(
                                                                        fontSize: 11.5,
                                                                        color: _textPrimary(
                                                                          theme,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ],
                                                              ),
                                                            );
                                                          },
                                                        )
                                                      else
                                                        const SizedBox.shrink(),
                                                      DynamicButton(
                                                        onTap: () => applyStructureDraftFromForm(
                                                          showErrorIfIncomplete: true,
                                                        ),
                                                        backgroundColor: darkActionBg,
                                                        borderRadius: BorderRadius.circular(8),
                                                        padding: const EdgeInsets.symmetric(
                                                          horizontal: 14,
                                                          vertical: 9,
                                                        ),
                                                        builder: (_) => Text(
                                                          editingIdx != null
                                                              ? AppHelper.translate(
                                                                  'save',
                                                                )
                                                              : '+ ${AppHelper.translate("add")}',
                                                          style: TextStyle(
                                                            fontSize: 11.5,
                                                            fontWeight: FontWeight.w600,
                                                            color: darkActionFg,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              );
                                            },
                                          );
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 14),

                                    // Daftar Jabatan Struktur Kelas Saat Ini
                                    ValueListenableBuilder<List<ClassroomStructureMember>>(
                                      valueListenable: tempStructure,
                                      builder: (_, list, __) {
                                        if (list.isEmpty) {
                                          return Text(
                                            AppHelper.translate(
                                              'no_structure_positions_yet',
                                            ),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: _textSecondary(theme),
                                            ),
                                          );
                                        }
                                        return Column(
                                          children: List.generate(list.length, (i) {
                                            final m = list[i];
                                            final bool isT = m.memberType == 'teacher';
                                            final bool canModifyThisRow = !isT || canManageTeachers;
                                            return Container(
                                              margin: const EdgeInsets.only(
                                                bottom: 7,
                                              ),
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 9.5,
                                              ),
                                              decoration: BoxDecoration(
                                                color: subtleBg,
                                                borderRadius: BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: borderColor,
                                                ),
                                              ),
                                              child: Row(
                                                children: [
                                                  Container(
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 7,
                                                      vertical: 3.5,
                                                    ),
                                                    decoration: BoxDecoration(
                                                      color: theme.cardColor,
                                                      borderRadius: BorderRadius.circular(
                                                        6,
                                                      ),
                                                      border: Border.all(
                                                        color: borderColor,
                                                      ),
                                                    ),
                                                    child: isT
                                                        ? Icon(
                                                            _teacherRoleIcon(
                                                              m.roleKey,
                                                            ),
                                                            size: 12.5,
                                                            color: _teacherDotColor,
                                                          )
                                                        : Text(
                                                            'L${m.level}',
                                                            style: TextStyle(
                                                              fontSize: 10,
                                                              fontWeight: FontWeight.w600,
                                                              color: _textSecondary(
                                                                theme,
                                                              ),
                                                            ),
                                                          ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(
                                                          m.userName,
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            fontWeight: FontWeight.w600,
                                                            color: _textPrimary(
                                                              theme,
                                                            ),
                                                          ),
                                                        ),
                                                        const SizedBox(
                                                          height: 1.5,
                                                        ),
                                                        Text(
                                                          m.roleTitle,
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: TextStyle(
                                                            fontSize: 10.5,
                                                            color: _textSecondary(
                                                              theme,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                  if (m.memberType == 'student')
                                                    InkWell(
                                                      onTap: () {
                                                        final copy = [...list];
                                                        final nextVal = !copy[i].isJournalOfficer;
                                                        copy[i] = copy[i].copyWith(
                                                          isJournalOfficer: nextVal,
                                                        );
                                                        tempStructure.value = copy;
                                                        if (nextVal &&
                                                            !tempOfficers.value.any(
                                                              (o) => o.userId == copy[i].userId,
                                                            )) {
                                                          tempOfficers.value = [
                                                            ...tempOfficers.value,
                                                            ClassroomJournalOfficer(
                                                              userId: copy[i].userId,
                                                              userName: copy[i].userName,
                                                              userImage: copy[i].userImage,
                                                              userIdNumber: copy[i].userIdNumber,
                                                              roleLabel: copy[i].roleTitle,
                                                            ),
                                                          ];
                                                        }
                                                      },
                                                      child: Container(
                                                        padding: const EdgeInsets.symmetric(
                                                          horizontal: 7,
                                                          vertical: 3.5,
                                                        ),
                                                        decoration: BoxDecoration(
                                                          color: theme.cardColor,
                                                          borderRadius: BorderRadius.circular(6),
                                                          border: Border.all(
                                                            color: borderColor,
                                                          ),
                                                        ),
                                                        child: Icon(
                                                          Remix.book_read_line,
                                                          size: 13,
                                                          color: m.isJournalOfficer
                                                              ? _journalDotColor
                                                              : _textMuted(
                                                                  theme,
                                                                ),
                                                        ),
                                                      ),
                                                    ),
                                                  if (canModifyThisRow) ...[
                                                    IconButton(
                                                      tooltip: AppHelper.translate(
                                                        'edit',
                                                      ),
                                                      onPressed: () => loadStructureIntoForm(
                                                        i,
                                                        m,
                                                      ),
                                                      icon: Icon(
                                                        Remix.edit_2_line,
                                                        size: 14.5,
                                                        color: _textSecondary(
                                                          theme,
                                                        ),
                                                      ),
                                                      visualDensity: VisualDensity.compact,
                                                    ),
                                                    IconButton(
                                                      tooltip: AppHelper.translate(
                                                        'delete',
                                                      ),
                                                      onPressed: () {
                                                        if (editingStructureIdxVN.value == i) {
                                                          resetStructureForm();
                                                        }
                                                        final copy = [...list]..removeAt(i);
                                                        tempStructure.value = copy;
                                                      },
                                                      icon: const Icon(
                                                        Remix.delete_bin_line,
                                                        size: 14.5,
                                                        color: _dangerSoftColor,
                                                      ),
                                                      visualDensity: VisualDensity.compact,
                                                    ),
                                                  ] else
                                                    Padding(
                                                      padding: const EdgeInsets.only(
                                                        left: 8,
                                                      ),
                                                      child: Tooltip(
                                                        message: AppHelper.translate(
                                                          'teacher_role_admin_only_notice',
                                                        ),
                                                        child: Icon(
                                                          Remix.lock_2_line,
                                                          size: 14,
                                                          color: _textMuted(
                                                            theme,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            );
                                          }),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              );
                            } else if (currentTab == 1) {
                              // -----------------------------------------------
                              // TAB 1: TIM & KOMITE KELAS
                              // -----------------------------------------------
                              return SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: EdgeInsets.all(
                                        isNarrowModal ? 13 : 16,
                                      ),
                                      decoration: BoxDecoration(
                                        color: subtleBg,
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: borderColor),
                                      ),
                                      child: ValueListenableBuilder<int?>(
                                        valueListenable: editingTeamIdxVN,
                                        builder: (_, editingTIdx, __) {
                                          final Widget teamNameField = Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              _buildDialogFieldLabel(
                                                context,
                                                AppHelper.translate(
                                                  'team_name_label',
                                                ),
                                                isRequired: true,
                                              ),
                                              TextField(
                                                controller: teamNameCtrl,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                ),
                                                decoration: _cleanBoxDecoration(
                                                  context,
                                                  hintText: AppHelper.translate(
                                                    'team_preset_security_name',
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );

                                          final Widget teamDescField = Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              _buildDialogFieldLabel(
                                                context,
                                                AppHelper.translate(
                                                  'team_task_description_label',
                                                ),
                                              ),
                                              TextField(
                                                controller: teamDescCtrl,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                ),
                                                decoration: _cleanBoxDecoration(
                                                  context,
                                                  hintText: AppHelper.translate(
                                                    'team_task_description_hint',
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );

                                          return Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      editingTIdx != null
                                                          ? AppHelper.translate(
                                                              'edit_classroom_team',
                                                            )
                                                          : AppHelper.translate(
                                                              'create_classroom_team',
                                                            ),
                                                      style: TextStyle(
                                                        fontSize: 12.5,
                                                        fontWeight: FontWeight.w600,
                                                        color: _textPrimary(
                                                          theme,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                  if (editingTIdx != null)
                                                    InkWell(
                                                      onTap: resetTeamForm,
                                                      child: Text(
                                                        AppHelper.translate(
                                                          'cancel_edit',
                                                        ),
                                                        style: const TextStyle(
                                                          fontSize: 11,
                                                          fontWeight: FontWeight.w600,
                                                          color: _dangerSoftColor,
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 10),

                                              // Template Cepat Tim
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 6,
                                                children: ClassroomFormController.presetClassroomTeams.map((tp) {
                                                  final String tName = AppHelper.translate(
                                                    tp['name_key'] ?? '',
                                                  );
                                                  final String tCat = tp['category'] ?? 'custom';
                                                  final String tDesc = AppHelper.translate(
                                                    tp['desc_key'] ?? '',
                                                  );
                                                  return InkWell(
                                                    borderRadius: BorderRadius.circular(
                                                      7,
                                                    ),
                                                    onTap: () {
                                                      teamNameCtrl.text = tName;
                                                      teamCategoryVN.value = tCat;
                                                      teamDescCtrl.text = tDesc;
                                                    },
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 9,
                                                        vertical: 5,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: theme.cardColor,
                                                        borderRadius: BorderRadius.circular(7),
                                                        border: Border.all(
                                                          color: borderColor,
                                                        ),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          Icon(
                                                            _teamCategoryIcon(
                                                              tCat,
                                                            ),
                                                            size: 12,
                                                            color: _textSecondary(
                                                              theme,
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            width: 5,
                                                          ),
                                                          Text(
                                                            '+ $tName',
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              fontWeight: FontWeight.w500,
                                                              color: _textPrimary(
                                                                theme,
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  );
                                                }).toList(),
                                              ),
                                              const SizedBox(height: 12),

                                              if (isNarrowModal) ...[
                                                teamNameField,
                                                const SizedBox(height: 10),
                                                teamDescField,
                                              ] else
                                                Row(
                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                  children: [
                                                    Expanded(
                                                      flex: 5,
                                                      child: teamNameField,
                                                    ),
                                                    const SizedBox(width: 10),
                                                    Expanded(
                                                      flex: 5,
                                                      child: teamDescField,
                                                    ),
                                                  ],
                                                ),
                                              const SizedBox(height: 12),

                                              _buildDialogFieldLabel(
                                                context,
                                                AppHelper.translate(
                                                  'select_team_leader_and_members_hint',
                                                ),
                                                isRequired: true,
                                              ),
                                              TextField(
                                                controller: teamStudentSearchCtrl,
                                                onChanged: (v) => teamStudentSearchQueryVN.value = v,
                                                style: const TextStyle(
                                                  fontSize: 12.5,
                                                ),
                                                decoration: _cleanBoxDecoration(
                                                  context,
                                                  hintText: AppHelper.translate(
                                                    'search_student_name_or_id',
                                                  ),
                                                  prefixIcon: Icon(
                                                    Remix.search_line,
                                                    size: 15,
                                                    color: _textSecondary(
                                                      theme,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 8),

                                              Container(
                                                height: 170,
                                                decoration: BoxDecoration(
                                                  color: theme.cardColor,
                                                  borderRadius: BorderRadius.circular(10),
                                                  border: Border.all(
                                                    color: borderColor,
                                                  ),
                                                ),
                                                child: ValueListenableBuilder<String>(
                                                  valueListenable: teamStudentSearchQueryVN,
                                                  builder: (_, qStr, __) {
                                                    final q = qStr.trim().toLowerCase();
                                                    final students = _classroomController.classroomStudents.where((s) {
                                                      if (q.isEmpty) {
                                                        return true;
                                                      }
                                                      return (s.name ?? '').toLowerCase().contains(q) || (s.regId ?? '').toLowerCase().contains(q);
                                                    }).toList();

                                                    if (students.isEmpty) {
                                                      return Center(
                                                        child: Text(
                                                          AppHelper.translate(
                                                            'no_matching_records',
                                                          ),
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            color: _textSecondary(
                                                              theme,
                                                            ),
                                                          ),
                                                        ),
                                                      );
                                                    }

                                                    return ValueListenableBuilder<List<ClassroomTeamMember>>(
                                                      valueListenable: draftTeamMembersVN,
                                                      builder:
                                                          (
                                                            _,
                                                            selectedMembers,
                                                            __,
                                                          ) {
                                                            return ListView.builder(
                                                              padding: const EdgeInsets.all(6),
                                                              itemCount: students.length,
                                                              itemBuilder: (_, idx) {
                                                                final s = students[idx];
                                                                final mIdx = selectedMembers.indexWhere(
                                                                  (m) => m.userId == s.id,
                                                                );
                                                                final bool isSelected = mIdx >= 0;
                                                                final bool isLead = isSelected && selectedMembers[mIdx].isLeader;
                                                                return InkWell(
                                                                  borderRadius: BorderRadius.circular(
                                                                    7,
                                                                  ),
                                                                  onTap: () {
                                                                    final copy = [
                                                                      ...selectedMembers,
                                                                    ];
                                                                    if (isSelected) {
                                                                      copy.removeAt(
                                                                        mIdx,
                                                                      );
                                                                      if (copy.isNotEmpty &&
                                                                          !copy.any(
                                                                            (m) => m.isLeader,
                                                                          )) {
                                                                        copy[0] = copy[0].copyWith(
                                                                          isLeader: true,
                                                                        );
                                                                      }
                                                                    } else {
                                                                      copy.add(
                                                                        ClassroomTeamMember(
                                                                          userId: s.id ?? '',
                                                                          userName: s.name ?? '',
                                                                          userImage: s.image,
                                                                          userIdNumber: s.regId,
                                                                          isLeader: copy.isEmpty,
                                                                        ),
                                                                      );
                                                                    }
                                                                    draftTeamMembersVN.value = copy;
                                                                  },
                                                                  child: Padding(
                                                                    padding: const EdgeInsets.symmetric(
                                                                      horizontal: 10,
                                                                      vertical: 6.5,
                                                                    ),
                                                                    child: Row(
                                                                      children: [
                                                                        Icon(
                                                                          isSelected ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                                                          size: 16,
                                                                          color: isSelected
                                                                              ? _textPrimary(
                                                                                  theme,
                                                                                )
                                                                              : _textSecondary(
                                                                                  theme,
                                                                                ),
                                                                        ),
                                                                        const SizedBox(
                                                                          width: 9,
                                                                        ),
                                                                        Expanded(
                                                                          child: Text(
                                                                            s.name ?? '-',
                                                                            maxLines: 1,
                                                                            overflow: TextOverflow.ellipsis,
                                                                            style: TextStyle(
                                                                              fontSize: 12,
                                                                              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                                                                              color: _textPrimary(
                                                                                theme,
                                                                              ),
                                                                            ),
                                                                          ),
                                                                        ),
                                                                        if (isSelected)
                                                                          InkWell(
                                                                            onTap: () {
                                                                              draftTeamMembersVN.value = selectedMembers
                                                                                  .map(
                                                                                    (m) => m.copyWith(
                                                                                      isLeader: m.userId == s.id,
                                                                                    ),
                                                                                  )
                                                                                  .toList();
                                                                            },
                                                                            child: Container(
                                                                              padding: const EdgeInsets.symmetric(
                                                                                horizontal: 7,
                                                                                vertical: 2.5,
                                                                              ),
                                                                              decoration: BoxDecoration(
                                                                                color: pillBg,
                                                                                borderRadius: BorderRadius.circular(5),
                                                                                border: Border.all(
                                                                                  color: borderColor,
                                                                                ),
                                                                              ),
                                                                              child: Row(
                                                                                mainAxisSize: MainAxisSize.min,
                                                                                children: [
                                                                                  if (isLead) ...[
                                                                                    const Icon(
                                                                                      Remix.vip_crown_2_fill,
                                                                                      size: 9.5,
                                                                                      color: _teacherDotColor,
                                                                                    ),
                                                                                    const SizedBox(
                                                                                      width: 3.5,
                                                                                    ),
                                                                                  ],
                                                                                  Text(
                                                                                    isLead ? AppHelper.translate('team_leader_short') : AppHelper.translate('set_as_leader'),
                                                                                    style: TextStyle(
                                                                                      fontSize: 10,
                                                                                      fontWeight: FontWeight.w600,
                                                                                      color: isLead
                                                                                          ? _textPrimary(
                                                                                              theme,
                                                                                            )
                                                                                          : _textSecondary(
                                                                                              theme,
                                                                                            ),
                                                                                    ),
                                                                                  ),
                                                                                ],
                                                                              ),
                                                                            ),
                                                                          ),
                                                                      ],
                                                                    ),
                                                                  ),
                                                                );
                                                              },
                                                            );
                                                          },
                                                    );
                                                  },
                                                ),
                                              ),
                                              const SizedBox(height: 11),

                                              Wrap(
                                                spacing: 10,
                                                runSpacing: 10,
                                                alignment: WrapAlignment.spaceBetween,
                                                crossAxisAlignment: WrapCrossAlignment.center,
                                                children: [
                                                  ValueListenableBuilder<bool>(
                                                    valueListenable: teamJournalAccessVN,
                                                    builder: (_, grant, __) {
                                                      return InkWell(
                                                        onTap: () => teamJournalAccessVN.value = !grant,
                                                        child: Row(
                                                          mainAxisSize: MainAxisSize.min,
                                                          children: [
                                                            Icon(
                                                              grant ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                                              size: 16,
                                                              color: grant
                                                                  ? _journalDotColor
                                                                  : _textSecondary(
                                                                      theme,
                                                                    ),
                                                            ),
                                                            const SizedBox(
                                                              width: 6,
                                                            ),
                                                            Flexible(
                                                              child: Text(
                                                                AppHelper.translate(
                                                                  'grant_class_journal_officer_access',
                                                                ),
                                                                style: TextStyle(
                                                                  fontSize: 11.5,
                                                                  color: _textPrimary(
                                                                    theme,
                                                                  ),
                                                                ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                  DynamicButton(
                                                    onTap: () => applyTeamDraftFromForm(
                                                      showErrorIfIncomplete: true,
                                                    ),
                                                    backgroundColor: darkActionBg,
                                                    borderRadius: BorderRadius.circular(
                                                      8,
                                                    ),
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 9,
                                                    ),
                                                    builder: (_) => Text(
                                                      editingTIdx != null
                                                          ? AppHelper.translate(
                                                              'update_classroom_team',
                                                            )
                                                          : '+ ${AppHelper.translate("create_classroom_team")}',
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight: FontWeight.w600,
                                                        color: darkActionFg,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          );
                                        },
                                      ),
                                    ),
                                    const SizedBox(height: 14),

                                    ValueListenableBuilder<List<ClassroomTeam>>(
                                      valueListenable: tempTeams,
                                      builder: (_, tList, __) {
                                        if (tList.isEmpty) {
                                          return Text(
                                            AppHelper.translate(
                                              'no_classroom_teams_yet',
                                            ),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: _textSecondary(theme),
                                            ),
                                          );
                                        }
                                        return Column(
                                          children: List.generate(tList.length, (tIdx) {
                                            final team = tList[tIdx];
                                            final leader = team.leader;

                                            return Container(
                                              margin: const EdgeInsets.only(
                                                bottom: 8,
                                              ),
                                              padding: const EdgeInsets.all(12),
                                              decoration: BoxDecoration(
                                                color: subtleBg,
                                                borderRadius: BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: borderColor,
                                                ),
                                              ),
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Icon(
                                                        _teamCategoryIcon(
                                                          team.categoryKey,
                                                        ),
                                                        size: 15,
                                                        color: _textSecondary(
                                                          theme,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Expanded(
                                                        child: Column(
                                                          crossAxisAlignment: CrossAxisAlignment.start,
                                                          children: [
                                                            Text(
                                                              '${team.name} (${team.members.length})',
                                                              maxLines: 1,
                                                              overflow: TextOverflow.ellipsis,
                                                              style: TextStyle(
                                                                fontSize: 12.5,
                                                                fontWeight: FontWeight.w600,
                                                                color: _textPrimary(
                                                                  theme,
                                                                ),
                                                              ),
                                                            ),
                                                            if (team.description.isNotEmpty)
                                                              Text(
                                                                team.description,
                                                                maxLines: 1,
                                                                overflow: TextOverflow.ellipsis,
                                                                style: TextStyle(
                                                                  fontSize: 10.5,
                                                                  color: _textSecondary(
                                                                    theme,
                                                                  ),
                                                                ),
                                                              ),
                                                          ],
                                                        ),
                                                      ),
                                                      IconButton(
                                                        tooltip: AppHelper.translate(
                                                          'edit',
                                                        ),
                                                        onPressed: () => loadTeamIntoForm(
                                                          tIdx,
                                                          team,
                                                        ),
                                                        icon: Icon(
                                                          Remix.edit_2_line,
                                                          size: 15,
                                                          color: _textSecondary(
                                                            theme,
                                                          ),
                                                        ),
                                                        visualDensity: VisualDensity.compact,
                                                      ),
                                                      IconButton(
                                                        onPressed: () {
                                                          if (editingTeamIdxVN.value == tIdx) {
                                                            resetTeamForm();
                                                          }
                                                          final copy = [
                                                            ...tList,
                                                          ]..removeAt(tIdx);
                                                          tempTeams.value = copy;
                                                        },
                                                        icon: const Icon(
                                                          Remix.delete_bin_line,
                                                          size: 15,
                                                          color: _dangerSoftColor,
                                                        ),
                                                        visualDensity: VisualDensity.compact,
                                                      ),
                                                    ],
                                                  ),
                                                  if (team.members.isNotEmpty) ...[
                                                    const SizedBox(height: 8),
                                                    Wrap(
                                                      spacing: 5,
                                                      runSpacing: 5,
                                                      children: team.members.map((m) {
                                                        final bool isLead = leader != null && leader.userId == m.userId;
                                                        return Container(
                                                          padding: const EdgeInsets.symmetric(
                                                            horizontal: 7.5,
                                                            vertical: 3,
                                                          ),
                                                          decoration: BoxDecoration(
                                                            color: theme.cardColor,
                                                            borderRadius: BorderRadius.circular(
                                                              6,
                                                            ),
                                                            border: Border.all(
                                                              color: borderColor,
                                                            ),
                                                          ),
                                                          child: Row(
                                                            mainAxisSize: MainAxisSize.min,
                                                            children: [
                                                              if (isLead) ...[
                                                                const Icon(
                                                                  Remix.vip_crown_2_fill,
                                                                  size: 9.5,
                                                                  color: _teacherDotColor,
                                                                ),
                                                                const SizedBox(
                                                                  width: 3.5,
                                                                ),
                                                              ],
                                                              Text(
                                                                m.userName,
                                                                style: TextStyle(
                                                                  fontSize: 10.5,
                                                                  fontWeight: isLead ? FontWeight.w600 : FontWeight.w400,
                                                                  color: _textPrimary(
                                                                    theme,
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        );
                                                      }).toList(),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            );
                                          }),
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              );
                            }

                            // -------------------------------------------------
                            // TAB 2: PETUGAS JURNAL & ABSENSI KELAS
                            // -------------------------------------------------
                            return SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(
                                      isNarrowModal ? 13 : 16,
                                    ),
                                    decoration: BoxDecoration(
                                      color: subtleBg,
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: borderColor),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _buildDialogFieldLabel(
                                          context,
                                          AppHelper.translate(
                                            'officer_custom_label',
                                          ),
                                        ),
                                        TextField(
                                          controller: officerRoleLabelCtrl,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                          ),
                                          decoration: _cleanBoxDecoration(
                                            context,
                                            hintText: AppHelper.translate(
                                              'class_journal_officer',
                                            ),
                                            prefixIcon: Icon(
                                              Remix.shield_user_line,
                                              size: 15,
                                              color: _textSecondary(theme),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),

                                        _buildDialogFieldLabel(
                                          context,
                                          AppHelper.translate(
                                            'add_student_officer',
                                          ),
                                          isRequired: true,
                                        ),
                                        TextField(
                                          controller: studentIdQuickCtrl,
                                          onChanged: (val) => officerSearchQueryVN.value = val,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                          ),
                                          decoration: _cleanBoxDecoration(
                                            context,
                                            hintText: AppHelper.translate(
                                              'enter_student_id_or_name_for_officer',
                                            ),
                                            prefixIcon: Icon(
                                              Remix.search_line,
                                              size: 15,
                                              color: _textSecondary(theme),
                                            ),
                                            suffixIcon: ValueListenableBuilder<String>(
                                              valueListenable: officerSearchQueryVN,
                                              builder: (_, qVal, __) {
                                                if (qVal.isEmpty) {
                                                  return const SizedBox.shrink();
                                                }
                                                return IconButton(
                                                  icon: Icon(
                                                    Remix.close_circle_line,
                                                    size: 15,
                                                    color: _textSecondary(theme),
                                                  ),
                                                  onPressed: () {
                                                    studentIdQuickCtrl.clear();
                                                    officerSearchQueryVN.value = '';
                                                  },
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 10),

                                        Container(
                                          height: 205,
                                          decoration: BoxDecoration(
                                            color: theme.cardColor,
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(
                                              color: borderColor,
                                            ),
                                          ),
                                          child: ValueListenableBuilder<String>(
                                            valueListenable: officerSearchQueryVN,
                                            builder: (_, qStr, __) {
                                              final q = qStr.trim().toLowerCase();
                                              final filteredStudents = _classroomController.classroomStudents.where((s) {
                                                if (q.isEmpty) return true;
                                                return (s.name ?? '').toLowerCase().contains(q) || (s.regId ?? '').toLowerCase().contains(q) || (s.id ?? '').toLowerCase().contains(q);
                                              }).toList();

                                              if (filteredStudents.isEmpty) {
                                                return Center(
                                                  child: Text(
                                                    AppHelper.translate(
                                                      'no_matching_records',
                                                    ),
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: _textSecondary(
                                                        theme,
                                                      ),
                                                    ),
                                                  ),
                                                );
                                              }

                                              return ValueListenableBuilder<List<ClassroomJournalOfficer>>(
                                                valueListenable: tempOfficers,
                                                builder:
                                                    (
                                                      _,
                                                      currentOfficers,
                                                      __,
                                                    ) {
                                                      final assignedIds = currentOfficers.map((o) => o.userId).toSet();

                                                      return ListView.separated(
                                                        padding: const EdgeInsets.all(6),
                                                        itemCount: filteredStudents.length,
                                                        separatorBuilder: (_, __) => const SizedBox(
                                                          height: 3,
                                                        ),
                                                        itemBuilder: (_, idx) {
                                                          final student = filteredStudents[idx];
                                                          final sid = student.id ?? '';
                                                          final bool isAssigned = assignedIds.contains(sid);
                                                          final existingOfficer = currentOfficers.firstWhereOrNull(
                                                            (o) => o.userId == sid,
                                                          );

                                                          return InkWell(
                                                            borderRadius: BorderRadius.circular(8),
                                                            onTap: () {
                                                              if (isAssigned) {
                                                                tempOfficers.value = currentOfficers
                                                                    .where(
                                                                      (o) => o.userId != sid,
                                                                    )
                                                                    .toList();
                                                                tempStructure.value = tempStructure.value
                                                                    .map(
                                                                      (m) => m.userId == sid
                                                                          ? m.copyWith(
                                                                              isJournalOfficer: false,
                                                                            )
                                                                          : m,
                                                                    )
                                                                    .toList();
                                                              } else {
                                                                final structRole = tempStructure.value
                                                                    .firstWhereOrNull(
                                                                      (m) => m.userId == sid && m.roleTitle.trim().isNotEmpty,
                                                                    )
                                                                    ?.roleTitle;
                                                                final customLabel = officerRoleLabelCtrl.text.trim().isNotEmpty
                                                                    ? officerRoleLabelCtrl.text.trim()
                                                                    : AppHelper.translate(
                                                                        'class_journal_officer',
                                                                      );
                                                                tempOfficers.value = [
                                                                  ...currentOfficers,
                                                                  ClassroomJournalOfficer(
                                                                    userId: sid,
                                                                    userName: student.name ?? '-',
                                                                    userImage: student.image,
                                                                    userIdNumber: student.regId,
                                                                    roleLabel: structRole ?? customLabel,
                                                                  ),
                                                                ];
                                                              }
                                                            },
                                                            child: Container(
                                                              padding: const EdgeInsets.symmetric(
                                                                horizontal: 10,
                                                                vertical: 7.5,
                                                              ),
                                                              decoration: BoxDecoration(
                                                                color: isAssigned ? pillBg : Colors.transparent,
                                                                borderRadius: BorderRadius.circular(
                                                                  8,
                                                                ),
                                                                border: Border.all(
                                                                  color: isAssigned ? borderColor : Colors.transparent,
                                                                ),
                                                              ),
                                                              child: Row(
                                                                children: [
                                                                  ImageWidget(
                                                                    width: 28,
                                                                    height: 28,
                                                                    borderRadius: 7,
                                                                    imageUrl: student.image,
                                                                    initial: AppHelper.getInitials(
                                                                      student.name,
                                                                    ),
                                                                    bgColor: subtleBg,
                                                                    initialFontSize: 10,
                                                                  ),
                                                                  const SizedBox(
                                                                    width: 10,
                                                                  ),
                                                                  Expanded(
                                                                    child: Column(
                                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                                      children: [
                                                                        Text(
                                                                          student.name ?? '-',
                                                                          maxLines: 1,
                                                                          overflow: TextOverflow.ellipsis,
                                                                          style: TextStyle(
                                                                            fontSize: 12,
                                                                            fontWeight: isAssigned ? FontWeight.w600 : FontWeight.w400,
                                                                            color: _textPrimary(
                                                                              theme,
                                                                            ),
                                                                          ),
                                                                        ),
                                                                        if ((student.regId != null && student.regId!.isNotEmpty) || existingOfficer != null)
                                                                          Text(
                                                                            [
                                                                              if (student.regId != null && student.regId!.isNotEmpty) 'ID: ${student.regId}',
                                                                              if (existingOfficer != null) existingOfficer.roleLabel,
                                                                            ].join(
                                                                              ' • ',
                                                                            ),
                                                                            maxLines: 1,
                                                                            overflow: TextOverflow.ellipsis,
                                                                            style: TextStyle(
                                                                              fontSize: 10,
                                                                              color: _textSecondary(
                                                                                theme,
                                                                              ),
                                                                            ),
                                                                          ),
                                                                      ],
                                                                    ),
                                                                  ),
                                                                  Icon(
                                                                    isAssigned ? Remix.checkbox_circle_fill : Remix.add_circle_line,
                                                                    size: 16,
                                                                    color: isAssigned
                                                                        ? _journalDotColor
                                                                        : _textSecondary(
                                                                            theme,
                                                                          ),
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                          );
                                                        },
                                                      );
                                                    },
                                              );
                                            },
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  ValueListenableBuilder<List<ClassroomJournalOfficer>>(
                                    valueListenable: tempOfficers,
                                    builder: (_, oList, __) {
                                      if (oList.isEmpty) {
                                        return Text(
                                          AppHelper.translate(
                                            'no_journal_officers_assigned',
                                          ),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: _textSecondary(theme),
                                          ),
                                        );
                                      }
                                      return Wrap(
                                        spacing: 7,
                                        runSpacing: 7,
                                        children: oList.map((o) {
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 7,
                                            ),
                                            decoration: BoxDecoration(
                                              color: subtleBg,
                                              borderRadius: BorderRadius.circular(9),
                                              border: Border.all(
                                                color: borderColor,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                ImageWidget(
                                                  width: 22,
                                                  height: 22,
                                                  borderRadius: 6,
                                                  imageUrl: o.userImage,
                                                  initial: AppHelper.getInitials(
                                                    o.userName,
                                                  ),
                                                  bgColor: theme.cardColor,
                                                  initialFontSize: 9,
                                                ),
                                                const SizedBox(width: 7),
                                                Flexible(
                                                  child: Text(
                                                    '${o.userName} • ${o.roleLabel}',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      fontSize: 11.5,
                                                      fontWeight: FontWeight.w500,
                                                      color: _textPrimary(theme),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 7),
                                                InkWell(
                                                  onTap: () {
                                                    tempOfficers.value = oList
                                                        .where(
                                                          (x) => x.userId != o.userId,
                                                        )
                                                        .toList();
                                                    tempStructure.value = tempStructure.value
                                                        .map(
                                                          (m) => m.userId == o.userId
                                                              ? m.copyWith(
                                                                  isJournalOfficer: false,
                                                                )
                                                              : m,
                                                        )
                                                        .toList();
                                                  },
                                                  child: const Icon(
                                                    Remix.close_line,
                                                    size: 14.5,
                                                    color: _dangerSoftColor,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        }).toList(),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      }),
                    ),
                    const SizedBox(height: 12),

                    // Bottom Save Bar
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                            AppHelper.translate('cancel'),
                            style: TextStyle(
                              fontSize: 12,
                              color: _textSecondary(theme),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Obx(
                          () => DynamicButton(
                            isLoading: _classroomController.isSavingStructure.value,
                            onTap: () async {
                              if (selectedCandidate.value != null) {
                                applyStructureDraftFromForm(
                                  showErrorIfIncomplete: false,
                                );
                              }
                              if (teamNameCtrl.text.trim().isNotEmpty && draftTeamMembersVN.value.isNotEmpty) {
                                applyTeamDraftFromForm(
                                  showErrorIfIncomplete: false,
                                );
                              }

                              final ok = await _classroomController.saveClassroomStructureAndOfficers(
                                classroom: room,
                                updatedStructure: tempStructure.value,
                                updatedTeams: tempTeams.value,
                                updatedOfficers: tempOfficers.value,
                                dialogContext: ctx,
                              );
                              if (ok && ctx.mounted) {
                                Navigator.pop(ctx);
                              }
                            },
                            backgroundColor: darkActionBg,
                            borderRadius: BorderRadius.circular(9),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10.5,
                            ),
                            builder: (_) => Text(
                              AppHelper.translate('save'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: darkActionFg,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildCleanSegmentOption(
    ThemeData theme, {
    required String label,
    required bool active,
    required Color borderColor,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? theme.cardColor : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: active ? Border.all(color: borderColor) : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            color: active ? _textPrimary(theme) : _textSecondary(theme),
          ),
        ),
      ),
    );
  }

  /// Mode Lihat (View Mode) yang Tenang, Rapi, & Mudah Dipindai
  Widget _buildReadOnlyOrganizationView(
    BuildContext context, {
    required ClassroomModel room,
    required List<ClassroomStructureMember> structureList,
    required List<ClassroomTeam> teamsList,
    required List<ClassroomJournalOfficer> officersList,
    required Color borderColor,
    required bool isDark,
    required bool isNarrowModal,
  }) {
    final theme = Theme.of(context);
    final subtleBg = _surfaceSubtle(theme, isDark);
    final pillBg = _surfacePill(theme, isDark);

    final bool canSeeJournalInView = room.canViewJournalOfficersList(
      _currentUser?.id,
      _currentUser?.role,
    );
    final teachers =
        structureList
            .where(
              (m) => m.memberType == 'teacher' && m.userName.trim().isNotEmpty,
            )
            .toList()
          ..sort((a, b) => a.level.compareTo(b.level));

    final students =
        structureList
            .where(
              (m) => m.memberType != 'teacher' && m.userName.trim().isNotEmpty,
            )
            .toList()
          ..sort((a, b) {
            final c = a.level.compareTo(b.level);
            if (c != 0) return c;
            return a.orderIndex.compareTo(b.orderIndex);
          });

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Seksi Wali Kelas & Guru Pembina
          _buildViewSectionHeader(
            context,
            icon: Remix.vip_crown_2_line,
            title: AppHelper.translate('homeroom_and_advisors_section'),
            count: teachers.length,
          ),
          const SizedBox(height: 8),
          if (teachers.isEmpty)
            _buildEmptyViewBox(
              context,
              AppHelper.translate('no_structure_positions_yet'),
              borderColor,
              isDark,
            )
          else
            _buildChunkedRowsGrid(
              columns: isNarrowModal ? 1 : 2,
              gap: 9,
              items: teachers.map((t) {
                return Container(
                  padding: const EdgeInsets.all(11.5),
                  decoration: BoxDecoration(
                    color: subtleBg,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: borderColor),
                        ),
                        child: ImageWidget(
                          width: 36,
                          height: 36,
                          borderRadius: 8,
                          imageUrl: t.userImage,
                          initial: AppHelper.getInitials(t.userName),
                          bgColor: theme.cardColor,
                          initialFontSize: 11.5,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary(theme),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: const BoxDecoration(
                                    color: _teacherDotColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    t.roleTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color: _textSecondary(theme),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          const SizedBox(height: 18),

          // 2. Seksi Hierarki Pengurus Inti Siswa
          _buildViewSectionHeader(
            context,
            icon: Remix.award_line,
            title: AppHelper.translate('student_core_officers_section'),
            count: students.length,
          ),
          const SizedBox(height: 8),
          if (students.isEmpty)
            _buildEmptyViewBox(
              context,
              AppHelper.translate('no_structure_positions_yet'),
              borderColor,
              isDark,
            )
          else
            Column(
              children: students.map((s) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 7),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9.5,
                  ),
                  decoration: BoxDecoration(
                    color: subtleBg,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: pillBg,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'L${s.level}',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w600,
                            color: _textSecondary(theme),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ImageWidget(
                        width: 32,
                        height: 32,
                        borderRadius: 8,
                        imageUrl: s.userImage,
                        initial: AppHelper.getInitials(s.userName),
                        bgColor: theme.cardColor,
                        initialFontSize: 10.5,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              s.userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary(theme),
                              ),
                            ),
                            const SizedBox(height: 1.5),
                            Text(
                              '${s.roleTitle}${s.userIdNumber != null && s.userIdNumber!.isNotEmpty ? " • ID: ${s.userIdNumber}" : ""}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: _textSecondary(theme),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (canSeeJournalInView && s.isJournalOfficer)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: theme.cardColor,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Remix.book_read_line,
                                size: 11.5,
                                color: _journalDotColor,
                              ),
                              if (!isNarrowModal) ...[
                                const SizedBox(width: 4),
                                Text(
                                  AppHelper.translate('journal_officer_badge'),
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600,
                                    color: _textPrimary(theme),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                    ],
                  ),
                );
              }).toList(),
            ),
          const SizedBox(height: 18),

          // 3. Seksi Tim & Komite Kerja Kelas
          _buildViewSectionHeader(
            context,
            icon: Remix.layout_grid_line,
            title: AppHelper.translate('classroom_teams_and_divisions'),
            count: teamsList.length,
          ),
          const SizedBox(height: 8),
          if (teamsList.isEmpty)
            _buildEmptyViewBox(
              context,
              AppHelper.translate('no_classroom_teams_yet'),
              borderColor,
              isDark,
            )
          else
            Column(
              children: teamsList.map((team) {
                final leader = team.leader;
                return Container(
                  margin: const EdgeInsets.only(bottom: 9),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: subtleBg,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _teamCategoryIcon(team.categoryKey),
                            size: 14.5,
                            color: _textSecondary(theme),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              team.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary(theme),
                              ),
                            ),
                          ),
                          if (canSeeJournalInView && team.isJournalOfficerTeam)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6.5,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: theme.cardColor,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: borderColor),
                              ),
                              child: Text(
                                AppHelper.translate('journal_officer_badge'),
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: _textSecondary(theme),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (team.description.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          team.description,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: _textSecondary(theme),
                          ),
                        ),
                      ],
                      if (team.members.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: team.members.map((m) {
                            final bool isLead = leader != null && leader.userId == m.userId;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3.5,
                              ),
                              decoration: BoxDecoration(
                                color: theme.cardColor,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: borderColor),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isLead) ...[
                                    const Icon(
                                      Remix.vip_crown_2_fill,
                                      size: 10,
                                      color: _teacherDotColor,
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Text(
                                    m.userName,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: isLead ? FontWeight.w600 : FontWeight.w400,
                                      color: _textPrimary(theme),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                );
              }).toList(),
            ),
          if (canSeeJournalInView) ...[
            const SizedBox(height: 18),

            // 4. Seksi Petugas Jurnal & Absensi Kelas
            _buildViewSectionHeader(
              context,
              icon: Remix.book_read_line,
              title: AppHelper.translate('class_journal_officers_title'),
              count: officersList.length,
            ),
            const SizedBox(height: 8),
            if (officersList.isEmpty)
              _buildEmptyViewBox(
                context,
                AppHelper.translate('no_journal_officers_assigned'),
                borderColor,
                isDark,
              )
            else
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: officersList.map((o) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7.5,
                    ),
                    decoration: BoxDecoration(
                      color: subtleBg,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ImageWidget(
                          width: 24,
                          height: 24,
                          borderRadius: 6,
                          imageUrl: o.userImage,
                          initial: AppHelper.getInitials(o.userName),
                          bgColor: theme.cardColor,
                          initialFontSize: 9.5,
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              o.userName,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: _textPrimary(theme),
                              ),
                            ),
                            Text(
                              o.roleLabel,
                              style: TextStyle(
                                fontSize: 10,
                                color: _textSecondary(theme),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildViewSectionHeader(
    BuildContext context, {
    required IconData icon,
    required String title,
    required int count,
  }) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 14, color: _textSecondary(theme)),
        const SizedBox(width: 6.5),
        Expanded(
          child: Text(
            '$title ($count)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: _textPrimary(theme),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyViewBox(
    BuildContext context,
    String message,
    Color borderColor,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 13),
      decoration: BoxDecoration(
        color: _surfaceSubtle(theme, isDark),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        message,
        style: TextStyle(fontSize: 11.5, color: _textSecondary(theme)),
      ),
    );
  }
}
