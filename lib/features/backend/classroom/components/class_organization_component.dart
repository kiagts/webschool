import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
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
/// - Responsif penuh untuk Mobile, Tablet, dan Desktop (pada Mobile tombol aksi otomatis menggunakan ikon agar tidak sempit/overflow).
/// - Semua pengguna dapat melihat daftar organisasi kelas pada **Mode Lihat (View Mode)**.
/// - **Mode Edit** hanya tersedia untuk:
///   - **Admin & Kepala Sekolah**: Mengelola posisi Guru (Wali Kelas/Pembina) serta Pengurus Siswa, Tim, & Petugas Jurnal.
///   - **Wali Kelas & Wakil Wali Kelas**: Mengelola khusus **Pengurus Siswa**, **Tim/Komite Siswa**, dan **Petugas Jurnal Siswa**.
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

  ClassroomController get _classroomController => Get.find<ClassroomController>();

  UserModel? get _currentUser => Get.find<UserController>().userData.value;

  Color _teamCategoryColor(String categoryKey) {
    switch (categoryKey) {
      case 'security':
        return const Color(0xFFE11D48);
      case 'religion':
        return const Color(0xFF059669);
      case 'cleanliness':
        return const Color(0xFF0EA5E9);
      case 'logistics':
        return const Color(0xFFF59E0B);
      case 'academic':
        return const Color(0xFF6366F1);
      case 'wellbeing':
        return const Color(0xFFEC4899);
      default:
        return const Color(0xFF8B5CF6);
    }
  }

  IconData _teamCategoryIcon(String categoryKey) {
    switch (categoryKey) {
      case 'security':
        return Remix.shield_star_line;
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
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: theme.colorScheme.onSurface.withOpacity(0.82),
          ),
          children: [
            if (isRequired)
              const TextSpan(
                text: ' *',
                style: TextStyle(
                  color: Color(0xFFF43F5E),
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
    final borderColor = isDark ? Colors.white.withOpacity(0.09) : const Color(0xFFCBD5E1).withOpacity(0.75);

    return InputDecoration(
      hintText: hintText,
      hintStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w400,
        color: theme.colorScheme.onSurface.withOpacity(0.42),
      ),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: fillColor ?? theme.cardColor,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 13,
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
        borderSide: BorderSide(color: theme.primaryColor, width: 1.3),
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
    final subtleBorder = isDark ? Colors.white.withOpacity(0.06) : theme.dividerColor.withOpacity(0.07);

    final double screenWidth = MediaQuery.of(context).size.width;
    final bool useCompactIconButtons = isMobile || screenWidth < 640;

    final currentUid = _currentUser?.id;
    final bool isMyHomeroom = classroom.isHomeroomTeacher(currentUid);
    final bool isStudentOfficer = classroom.isStudentJournalOfficer(currentUid);
    final bool canManageStructure = _classroomController.canManageStructureAndOfficers(classroom);
    final bool canAccessJournal = _classroomController.canFillClassJournal(classroom);

    // Demi privasi & mencegah intimidasi siswa, daftar dan badge Petugas Jurnal Kelas
    // HANYA ditampilkan kepada Admin, Principal, dan Guru/Staff di struktur organisasi kelas (Wali Kelas / Advisor Lv 1..6)
    final bool canSeeJournalInfo = classroom.canViewJournalOfficersList(
      currentUid,
      _currentUser?.role,
    );

    final String? myRoleTitle = isMyHomeroom ? (classroom.getTeacherRoleTitleInClass(currentUid) ?? AppHelper.translate('homeroom_teacher_role')) : (canSeeJournalInfo ? classroom.getStructureRoleForUser(currentUid) : null);

    final List<ClassroomStructureMember> teacherLeaders = _resolveTeacherLeaders(classroom);
    final List<ClassroomStructureMember> studentLeaders = classroom.orderedStudentStructureMembers;
    final List<ClassroomTeam> teamsList = classroom.classroomTeams;
    final List<ClassroomJournalOfficer> officersList = classroom.effectiveJournalOfficers;
    final List<ClassroomJournalOfficer> dedicatedOfficers = canSeeJournalInfo ? officersList.where((o) => !studentLeaders.any((m) => m.userId == o.userId)).toList() : const <ClassroomJournalOfficer>[];

    final List<Widget> memberCards = [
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
      ...dedicatedOfficers.map(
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
      ),
    ];

    final int memberCols = screenWidth < 380 ? 1 : (isMobile ? 2 : (isTablet ? 3 : 4));
    final int teamCols = isMobile ? 1 : (isTablet ? 2 : 3);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 13 : 18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar (Responsif: Ikon di Mobile, Ikon + Teks di Tablet/Desktop)
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: theme.primaryColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Remix.organization_chart,
                  size: 17,
                  color: theme.primaryColor,
                ),
              ),
              const SizedBox(width: 10),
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
                              fontSize: isMobile ? 13 : 13.5,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        if ((isMyHomeroom || isStudentOfficer) && myRoleTitle != null && myRoleTitle.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6.5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.primaryColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              myRoleTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: theme.primaryColor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      (teacherLeaders.isEmpty && studentLeaders.isEmpty && teamsList.isEmpty && (!canSeeJournalInfo || officersList.isEmpty))
                          ? AppHelper.translate('class_structure_and_journal_subtitle')
                          : '${teacherLeaders.length + studentLeaders.length} ${AppHelper.translate("positions_label")} • ${teamsList.length} ${AppHelper.translate("teams_count_label")}${canSeeJournalInfo ? " • ${officersList.length} ${AppHelper.translate("journal_officers_count")}" : ""}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        color: theme.hintColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),

              // 1. Tombol Lihat Struktur (Tersedia untuk SEMUA pengguna)
              Tooltip(
                message: AppHelper.translate('view_class_organization'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => showOrganizationModal(
                    context,
                    classroom,
                    initialEditMode: false,
                  ),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: useCompactIconButtons ? 8.5 : 10,
                      vertical: 7.5,
                    ),
                    decoration: BoxDecoration(
                      color: theme.scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: subtleBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Remix.eye_line,
                          size: 15,
                          color: theme.primaryColor,
                        ),
                        if (!useCompactIconButtons) ...[
                          const SizedBox(width: 5),
                          Text(
                            AppHelper.translate('view_class_organization'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              // 2. Tombol Mode Edit (HANYA muncul untuk Admin, Principal, Wali Kelas, & Wakil Wali Kelas)
              if (canManageStructure) ...[
                const SizedBox(width: 6),
                Tooltip(
                  message: AppHelper.translate('manage_structure_short'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => showOrganizationModal(
                      context,
                      classroom,
                      initialEditMode: true,
                    ),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: useCompactIconButtons ? 8.5 : 10,
                        vertical: 7.5,
                      ),
                      decoration: BoxDecoration(
                        color: theme.primaryColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: theme.primaryColor.withOpacity(0.28),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Remix.settings_4_line,
                            size: 15,
                            color: theme.primaryColor,
                          ),
                          if (!useCompactIconButtons) ...[
                            const SizedBox(width: 5),
                            Text(
                              AppHelper.translate('manage_structure_short'),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: theme.primaryColor,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],

              // 3. Tombol Buka Jurnal Kelas
              if (canAccessJournal) ...[
                const SizedBox(width: 6),
                Tooltip(
                  message: AppHelper.translate('open_class_journal'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => AppRoutes.pushGlobalScreen(
                      child: ClassroomJournalScreen(classroom: classroom),
                    ),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: useCompactIconButtons ? 8.5 : 11,
                        vertical: 7.5,
                      ),
                      decoration: BoxDecoration(
                        color: theme.primaryColor,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Remix.book_read_line,
                            size: 15,
                            color: Colors.white,
                          ),
                          if (!useCompactIconButtons) ...[
                            const SizedBox(width: 5),
                            Text(
                              AppHelper.translate('open_class_journal'),
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),

          // Tier 1 & 2: Wali Kelas / Pembina & Hierarki Pengurus Siswa (Sorted by Level)
          if (memberCards.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildChunkedRowsGrid(
              items: memberCards,
              columns: memberCols,
              gap: 9.0,
            ),
          ],

          // Tier 3: Tim & Komite Kerja Kelas
          if (teamsList.isNotEmpty) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: subtleBorder),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(
                  Remix.team_line,
                  size: 13.5,
                  color: theme.hintColor,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    AppHelper.translate('classroom_teams_and_divisions'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurface.withOpacity(0.75),
                    ),
                  ),
                ),
                if (canManageStructure)
                  InkWell(
                    borderRadius: BorderRadius.circular(6),
                    onTap: () => showOrganizationModal(
                      context,
                      classroom,
                      initialEditMode: true,
                      initialTab: 1,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Remix.edit_2_line,
                            size: 12.5,
                            color: theme.primaryColor,
                          ),
                          if (!useCompactIconButtons) ...[
                            const SizedBox(width: 4),
                            Text(
                              AppHelper.translate('edit_classroom_team'),
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: theme.primaryColor,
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
                final Color tColor = _teamCategoryColor(team.categoryKey);
                final leader = team.leader;

                return Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: theme.scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: subtleBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _teamCategoryIcon(team.categoryKey),
                            size: 14,
                            color: tColor,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              team.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                          if (canSeeJournalInfo && team.isJournalOfficerTeam)
                            Tooltip(
                              message: AppHelper.translate('journal_officer_badge'),
                              child: const Padding(
                                padding: EdgeInsets.only(right: 4),
                                child: Icon(
                                  Remix.book_read_line,
                                  size: 12.5,
                                  color: Color(0xFF10B981),
                                ),
                              ),
                            ),
                          if (canManageStructure)
                            InkWell(
                              borderRadius: BorderRadius.circular(5),
                              onTap: () => showOrganizationModal(
                                context,
                                classroom,
                                initialEditMode: true,
                                initialTab: 1,
                                initialEditTeamIndex: teamIdx,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(3),
                                child: Icon(
                                  Remix.edit_2_line,
                                  size: 13,
                                  color: theme.hintColor,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (team.description.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          team.description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10,
                            color: theme.hintColor,
                          ),
                        ),
                      ],
                      if (team.members.isNotEmpty) ...[
                        const SizedBox(height: 7),
                        Wrap(
                          spacing: 5,
                          runSpacing: 5,
                          children: team.members.map((m) {
                            final bool isLead = leader != null && leader.userId == m.userId;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: theme.cardColor,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: isLead ? tColor.withOpacity(0.35) : subtleBorder,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isLead) ...[
                                    Icon(
                                      Remix.vip_crown_2_line,
                                      size: 9.5,
                                      color: tColor,
                                    ),
                                    const SizedBox(width: 3),
                                  ],
                                  Flexible(
                                    child: Text(
                                      m.userName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: isLead ? FontWeight.w600 : FontWeight.w400,
                                        color: theme.colorScheme.onSurface,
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
              gap: 9.0,
            ),
          ],
        ],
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
    final subtleBorder = isDark ? Colors.white.withOpacity(0.06) : theme.dividerColor.withOpacity(0.07);
    final Color accentColor = isTeacher ? const Color(0xFFF59E0B) : theme.primaryColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9.5),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: subtleBorder),
      ),
      child: Row(
        children: [
          ImageWidget(
            width: 32,
            height: 32,
            borderRadius: 8,
            imageUrl: userImage,
            initial: AppHelper.getInitials(userName),
            bgColor: accentColor.withOpacity(0.1),
            initialFontSize: 10.5,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    if (levelNumber != null) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4.5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: accentColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(3.5),
                        ),
                        child: Text(
                          'Lv.$levelNumber',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: accentColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                    ] else ...[
                      Icon(icon, size: 11, color: accentColor),
                      const SizedBox(width: 4),
                    ],
                    Flexible(
                      child: Text(
                        roleTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w500,
                          color: accentColor,
                        ),
                      ),
                    ),
                    if (isJournalOfficer) ...[
                      const SizedBox(width: 4),
                      Tooltip(
                        message: AppHelper.translate('journal_officer_badge'),
                        child: const Icon(
                          Remix.book_read_line,
                          size: 11,
                          color: Color(0xFF10B981),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  userName.isNotEmpty ? userName : '-',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // MODAL ORGANISASI KELAS: MENDUKUNG MODE LIHAT (UNTUK SEMUA) & MODE EDIT (BERBASIS HAK AKSES)
  // ===========================================================================
  void showOrganizationModal(
    BuildContext context,
    ClassroomModel room, {
    bool initialEditMode = false,
    int initialTab = 0,
    int? initialEditTeamIndex,
  }) {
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

    final ValueNotifier<List<ClassroomStructureMember>> tempStructure = ValueNotifier<List<ClassroomStructureMember>>(
      room.structureMembers.map((e) => e.copyWith()).toList(),
    );
    final ValueNotifier<List<ClassroomTeam>> tempTeams = ValueNotifier<List<ClassroomTeam>>(
      room.classroomTeams.map((e) => e.copyWith()).toList(),
    );
    final ValueNotifier<List<ClassroomJournalOfficer>> tempOfficers = ValueNotifier<List<ClassroomJournalOfficer>>(
      room.effectiveJournalOfficers.map((e) => e.copyWith()).toList(),
    );

    // --- State Tab 0: Struktur Pengurus ---
    final ValueNotifier<int?> editingStructureIdxVN = ValueNotifier<int?>(null);
    final roleTitleCtrl = TextEditingController();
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
      roleTitleCtrl.clear();
      structureCandidateSearchCtrl.clear();
      structureCandidateSearchQueryVN.value = '';
      selectedMemberType.value = 'student';
      selectedRoleKey.value = 'captain';
      selectedLevelVN.value = 1;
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

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      constraints: const BoxConstraints(maxWidth: 780),
      builder: (ctx) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final borderColor = isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFCBD5E1).withOpacity(0.75);
        final double modalWidth = MediaQuery.of(ctx).size.width;
        final bool isNarrowModal = modalWidth < 560;

        return ValueListenableBuilder<bool>(
          valueListenable: isEditModeVN,
          builder: (_, isEditMode, __) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.90,
              decoration: BoxDecoration(
                color: theme.cardColor,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              ),
              padding: EdgeInsets.fromLTRB(
                isNarrowModal ? 16 : 22,
                14,
                isNarrowModal ? 16 : 22,
                20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: theme.dividerColor.withOpacity(0.22),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Top Header Modal (Responsif Mobile & Desktop)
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
                                fontSize: isNarrowModal ? 14 : 15.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isEditMode ? (canManageTeachers ? AppHelper.translate('homeroom_can_manage_teams_desc') : AppHelper.translate('homeroom_student_only_edit_desc')) : AppHelper.translate('view_class_organization_subtitle'),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.hintColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (canManageStudents) ...[
                        Tooltip(
                          message: isEditMode ? AppHelper.translate('switch_to_view_mode') : AppHelper.translate('switch_to_edit_mode'),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(9),
                            onTap: () => isEditModeVN.value = !isEditMode,
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: isNarrowModal ? 9 : 11,
                                vertical: 7.5,
                              ),
                              decoration: BoxDecoration(
                                color: isEditMode ? theme.scaffoldBackgroundColor : theme.primaryColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: isEditMode ? borderColor : theme.primaryColor.withOpacity(0.35),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isEditMode ? Remix.eye_line : Remix.edit_2_line,
                                    size: 15,
                                    color: isEditMode ? theme.colorScheme.onSurface : theme.primaryColor,
                                  ),
                                  if (!isNarrowModal) ...[
                                    const SizedBox(width: 5),
                                    Text(
                                      isEditMode ? AppHelper.translate('switch_to_view_mode') : AppHelper.translate('switch_to_edit_mode'),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: isEditMode ? theme.colorScheme.onSurface : theme.primaryColor,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Remix.close_line, size: 19),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // ===========================================================
                  // 1. TAMPILAN MODE LIHAT (VIEW MODE) — DAPAT DIAKSES SEMUA ROLE
                  // ===========================================================
                  if (!isEditMode)
                    Expanded(
                      child: _buildReadOnlyOrganizationView(
                        ctx,
                        room: room,
                        structureList: tempStructure.value,
                        teamsList: tempTeams.value,
                        officersList: tempOfficers.value,
                        borderColor: borderColor,
                        isDark: isDark,
                        isNarrowModal: isNarrowModal,
                      ),
                    )
                  else ...[
                    // =========================================================
                    // 2. TAMPILAN MODE EDIT — KHUSUS WALI KELAS/CO-WALI KELAS (SISWA) & ADMIN/PRINCIPAL (GURU+SISWA)
                    // =========================================================
                    ValueListenableBuilder<int>(
                      valueListenable: activeTabVN,
                      builder: (_, currentTab, __) {
                        final tabs = [
                          (0, AppHelper.translate('class_organization_structure'), Remix.organization_chart),
                          (1, AppHelper.translate('classroom_teams_and_divisions'), Remix.team_line),
                          (2, AppHelper.translate('class_journal_officers_title'), Remix.book_read_line),
                        ];
                        return Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(color: borderColor),
                          ),
                          child: Row(
                            children: tabs.map((t) {
                              final bool isSel = currentTab == t.$1;
                              return Expanded(
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () => activeTabVN.value = t.$1,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 9,
                                      horizontal: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSel ? theme.cardColor : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          t.$3,
                                          size: 14,
                                          color: isSel ? theme.primaryColor : theme.hintColor,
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
                                              color: isSel ? theme.colorScheme.onSurface : theme.hintColor,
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
                              // TAB 0: STRUKTUR PENGURUS
                              // -----------------------------------------------
                              return SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (!canManageTeachers)
                                      Container(
                                        width: double.infinity,
                                        margin: const EdgeInsets.only(bottom: 12),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF59E0B).withOpacity(0.08),
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(
                                            color: const Color(0xFFF59E0B).withOpacity(0.32),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              Remix.information_line,
                                              size: 15,
                                              color: Color(0xFFD97706),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                AppHelper.translate('teacher_role_admin_only_notice'),
                                                style: const TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w500,
                                                  color: Color(0xFFD97706),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                    Container(
                                      padding: EdgeInsets.all(isNarrowModal ? 13 : 16),
                                      decoration: BoxDecoration(
                                        color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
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
                                                ('captain', AppHelper.translate('captain_role'), 1),
                                                ('vice_captain', AppHelper.translate('vice_captain_role'), 2),
                                                ('secretary', AppHelper.translate('secretary'), 3),
                                                ('treasurer', AppHelper.translate('treasurer'), 4),
                                                ('coordinator', AppHelper.translate('coordinator_role'), 5),
                                                ('member', AppHelper.translate('student_board'), 6),
                                              ];

                                              final teacherKeys = [
                                                ('homeroom_teacher', AppHelper.translate('homeroom_teacher_role'), 1),
                                                ('co_homeroom_teacher', AppHelper.translate('co_homeroom_teacher'), 2),
                                                ('pastoral_advisor', AppHelper.translate('pastoral_advisor'), 3),
                                                ('academic_advisor', AppHelper.translate('academic_advisor'), 4),
                                              ];

                                              final allPresetTitles = {
                                                ...studentKeys.map((e) => e.$2),
                                                ...teacherKeys.map((e) => e.$2),
                                              };

                                              final visiblePresets = ClassroomFormController.presetStructureRoles.where((p) => canManageTeachers || p['type'] != 'teacher').toList();

                                              final Widget roleTitleField = Column(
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
                                                    style: const TextStyle(fontSize: 12.5),
                                                    decoration: _cleanBoxDecoration(
                                                      context,
                                                      hintText: AppHelper.translate(
                                                        'position_role_name_hint',
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              );

                                              final Widget levelDropdownField = Column(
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
                                                    builder: (_, curLv, __) {
                                                      return DropdownButtonFormField<int>(
                                                        value: curLv.clamp(1, 6),
                                                        isExpanded: true,
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight: FontWeight.w600,
                                                          color: theme.colorScheme.onSurface,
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
                                              );

                                              final Widget? roleTypeDropdownField = canManageTeachers
                                                  ? Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        _buildDialogFieldLabel(
                                                          context,
                                                          AppHelper.translate('role'),
                                                        ),
                                                        DropdownButtonFormField<String>(
                                                          value: mType,
                                                          isExpanded: true,
                                                          style: TextStyle(
                                                            fontSize: 12.5,
                                                            color: theme.colorScheme.onSurface,
                                                          ),
                                                          decoration: _cleanBoxDecoration(
                                                            context,
                                                            hintText: '',
                                                          ),
                                                          items: [
                                                            DropdownMenuItem(
                                                              value: 'student',
                                                              child: Text(AppHelper.translate('student')),
                                                            ),
                                                            DropdownMenuItem(
                                                              value: 'teacher',
                                                              child: Text(AppHelper.translate('teacher')),
                                                            ),
                                                          ],
                                                          onChanged: (v) {
                                                            if (v != null) {
                                                              selectedMemberType.value = v;
                                                              selectedRoleKey.value = v == 'teacher' ? 'homeroom_teacher' : 'captain';
                                                              selectedLevelVN.value = 1;
                                                              selectedCandidate.value = null;
                                                            }
                                                          },
                                                        ),
                                                      ],
                                                    )
                                                  : null;

                                              return Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                    children: [
                                                      Expanded(
                                                        child: Text(
                                                          editingIdx != null ? AppHelper.translate('edit_structure_position') : AppHelper.translate('add_new_dynamic_position'),
                                                          style: TextStyle(
                                                            fontSize: 13,
                                                            fontWeight: FontWeight.w600,
                                                            color: editingIdx != null ? theme.primaryColor : theme.colorScheme.onSurface,
                                                          ),
                                                        ),
                                                      ),
                                                      if (editingIdx != null)
                                                        InkWell(
                                                          onTap: resetStructureForm,
                                                          child: Text(
                                                            AppHelper.translate('cancel_edit'),
                                                            style: const TextStyle(
                                                              fontSize: 11.5,
                                                              fontWeight: FontWeight.w600,
                                                              color: Color(0xFFF43F5E),
                                                            ),
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                  const SizedBox(height: 10),

                                                  // Template Cepat
                                                  Wrap(
                                                    spacing: 6,
                                                    runSpacing: 6,
                                                    children: visiblePresets.map((preset) {
                                                      final String title = AppHelper.translate(preset['title_key'] ?? '');
                                                      final String pType = preset['type'] ?? 'student';
                                                      final String rKey = preset['role_key'] ?? 'captain';
                                                      final int defLv = int.tryParse(preset['level'] ?? '1') ?? 1;
                                                      final bool jAccess = preset['journal'] == 'true';
                                                      return InkWell(
                                                        borderRadius: BorderRadius.circular(7),
                                                        onTap: () {
                                                          roleTitleCtrl.text = title;
                                                          selectedMemberType.value = canManageTeachers ? pType : 'student';
                                                          selectedRoleKey.value = rKey;
                                                          selectedLevelVN.value = defLv;
                                                          grantJournalAccess.value = jAccess;
                                                          selectedCandidate.value = null;
                                                        },
                                                        child: Container(
                                                          padding: const EdgeInsets.symmetric(
                                                            horizontal: 9,
                                                            vertical: 5,
                                                          ),
                                                          decoration: BoxDecoration(
                                                            color: theme.cardColor,
                                                            borderRadius: BorderRadius.circular(7),
                                                            border: Border.all(color: borderColor),
                                                          ),
                                                          child: Text(
                                                            '+ $title${pType == "student" ? " (Lv.$defLv)" : ""}',
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              fontWeight: FontWeight.w500,
                                                              color: pType == 'teacher' ? const Color(0xFFF59E0B) : theme.primaryColor,
                                                            ),
                                                          ),
                                                        ),
                                                      );
                                                    }).toList(),
                                                  ),
                                                  const SizedBox(height: 14),

                                                  // Pilihan Jenis Key Struktur
                                                  _buildDialogFieldLabel(
                                                    context,
                                                    mType == 'teacher' ? AppHelper.translate('teacher_role_level_label') : AppHelper.translate('structure_position_key_label'),
                                                    isRequired: true,
                                                  ),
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
                                                            borderRadius: BorderRadius.circular(8),
                                                            onTap: () {
                                                              selectedRoleKey.value = lv.$1;
                                                              selectedLevelVN.value = lv.$3;
                                                              if (roleTitleCtrl.text.trim().isEmpty || allPresetTitles.contains(roleTitleCtrl.text.trim())) {
                                                                roleTitleCtrl.text = lv.$2;
                                                              }
                                                            },
                                                            child: Container(
                                                              padding: const EdgeInsets.symmetric(
                                                                horizontal: 10,
                                                                vertical: 6,
                                                              ),
                                                              decoration: BoxDecoration(
                                                                color: isSel ? theme.primaryColor.withOpacity(0.1) : theme.cardColor,
                                                                borderRadius: BorderRadius.circular(8),
                                                                border: Border.all(
                                                                  color: isSel ? theme.primaryColor : borderColor,
                                                                ),
                                                              ),
                                                              child: Row(
                                                                mainAxisSize: MainAxisSize.min,
                                                                children: [
                                                                  Text(
                                                                    lv.$2,
                                                                    style: TextStyle(
                                                                      fontSize: 11,
                                                                      fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                                                                      color: isSel ? theme.primaryColor : theme.colorScheme.onSurface,
                                                                    ),
                                                                  ),
                                                                  const SizedBox(width: 5),
                                                                  Container(
                                                                    padding: const EdgeInsets.symmetric(
                                                                      horizontal: 4.5,
                                                                      vertical: 1,
                                                                    ),
                                                                    decoration: BoxDecoration(
                                                                      color: isSel ? theme.primaryColor : theme.dividerColor.withOpacity(0.12),
                                                                      borderRadius: BorderRadius.circular(4),
                                                                    ),
                                                                    child: Text(
                                                                      lv.$1,
                                                                      style: TextStyle(
                                                                        fontSize: 9,
                                                                        fontWeight: FontWeight.w600,
                                                                        color: isSel ? Colors.white : theme.hintColor,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                          );
                                                        }).toList(),
                                                      );
                                                    },
                                                  ),
                                                  const SizedBox(height: 14),

                                                  // Responsif: di Mobile susun vertikal, di Desktop sejajar
                                                  if (isNarrowModal) ...[
                                                    roleTitleField,
                                                    const SizedBox(height: 12),
                                                    Row(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Expanded(
                                                          child: levelDropdownField,
                                                        ),
                                                        if (roleTypeDropdownField != null) ...[
                                                          const SizedBox(width: 10),
                                                          Expanded(
                                                            child: roleTypeDropdownField,
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  ] else
                                                    Row(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Expanded(
                                                          flex: 6,
                                                          child: roleTitleField,
                                                        ),
                                                        const SizedBox(width: 10),
                                                        Expanded(
                                                          flex: 3,
                                                          child: levelDropdownField,
                                                        ),
                                                        if (roleTypeDropdownField != null) ...[
                                                          const SizedBox(width: 10),
                                                          Expanded(
                                                            flex: 3,
                                                            child: roleTypeDropdownField,
                                                          ),
                                                        ],
                                                      ],
                                                    ),
                                                  const SizedBox(height: 12),

                                                  // Pilihan Siswa atau Guru/Staff (dengan fitur Pencarian Cepat)
                                                  _buildDialogFieldLabel(
                                                    context,
                                                    mType == 'teacher' ? '${AppHelper.translate("select_teacher")} / Staff' : AppHelper.translate('select_student'),
                                                    isRequired: true,
                                                  ),
                                                  TextField(
                                                    controller: structureCandidateSearchCtrl,
                                                    onChanged: (val) => structureCandidateSearchQueryVN.value = val,
                                                    style: const TextStyle(fontSize: 12.5),
                                                    decoration: _cleanBoxDecoration(
                                                      context,
                                                      hintText: mType == 'teacher' ? AppHelper.translate('search_teacher_name') : AppHelper.translate('search_student_name_or_id'),
                                                      prefixIcon: Icon(
                                                        Remix.search_line,
                                                        size: 16,
                                                        color: theme.hintColor,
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
                                                              size: 16,
                                                              color: theme.hintColor,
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
                                                    height: 185,
                                                    decoration: BoxDecoration(
                                                      color: theme.cardColor,
                                                      borderRadius: BorderRadius.circular(10),
                                                      border: Border.all(color: borderColor),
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
                                                          return n.contains(q) || rId.contains(q) || uRole.contains(q) || uid.contains(q);
                                                        }).toList();

                                                        if (filteredPool.isEmpty) {
                                                          return Center(
                                                            child: Text(
                                                              AppHelper.translate('no_matching_records'),
                                                              style: TextStyle(
                                                                fontSize: 12,
                                                                color: theme.hintColor,
                                                              ),
                                                            ),
                                                          );
                                                        }

                                                        return ValueListenableBuilder<UserModel?>(
                                                          valueListenable: selectedCandidate,
                                                          builder: (_, selUser, __) {
                                                            return ListView.separated(
                                                              padding: const EdgeInsets.all(7),
                                                              itemCount: filteredPool.length,
                                                              separatorBuilder: (_, __) => const SizedBox(height: 4),
                                                              itemBuilder: (_, idx) {
                                                                final u = filteredPool[idx];
                                                                final bool isSel = selUser?.id == u.id;
                                                                final String roleLower = (u.role ?? '').toLowerCase();
                                                                final String roleBadge = roleLower == 'staff' ? 'Staff' : (roleLower == 'principal' ? 'Principal' : AppHelper.translate('teacher'));

                                                                return InkWell(
                                                                  borderRadius: BorderRadius.circular(8),
                                                                  onTap: () => selectedCandidate.value = u,
                                                                  child: Container(
                                                                    padding: const EdgeInsets.symmetric(
                                                                      horizontal: 10,
                                                                      vertical: 7.5,
                                                                    ),
                                                                    decoration: BoxDecoration(
                                                                      color: isSel ? theme.primaryColor.withOpacity(0.10) : Colors.transparent,
                                                                      borderRadius: BorderRadius.circular(8),
                                                                      border: Border.all(
                                                                        color: isSel ? theme.primaryColor : Colors.transparent,
                                                                      ),
                                                                    ),
                                                                    child: Row(
                                                                      children: [
                                                                        ImageWidget(
                                                                          width: 28,
                                                                          height: 28,
                                                                          borderRadius: 7,
                                                                          imageUrl: u.image,
                                                                          initial: AppHelper.getInitials(u.name),
                                                                          bgColor: isSel ? theme.primaryColor.withOpacity(0.15) : theme.scaffoldBackgroundColor,
                                                                          initialFontSize: 10,
                                                                        ),
                                                                        const SizedBox(width: 9),
                                                                        Expanded(
                                                                          child: Column(
                                                                            crossAxisAlignment: CrossAxisAlignment.start,
                                                                            children: [
                                                                              Text(
                                                                                u.name ?? '-',
                                                                                maxLines: 1,
                                                                                overflow: TextOverflow.ellipsis,
                                                                                style: TextStyle(
                                                                                  fontSize: 12.5,
                                                                                  fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                                                                                  color: theme.colorScheme.onSurface,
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
                                                                                    fontSize: 10.5,
                                                                                    color: theme.hintColor,
                                                                                  ),
                                                                                ),
                                                                            ],
                                                                          ),
                                                                        ),
                                                                        if (isSel)
                                                                          Icon(
                                                                            Remix.checkbox_circle_fill,
                                                                            size: 17,
                                                                            color: theme.primaryColor,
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
                                                  const SizedBox(height: 12),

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
                                                                    size: 17,
                                                                    color: grant ? const Color(0xFF10B981) : theme.hintColor,
                                                                  ),
                                                                  const SizedBox(width: 7),
                                                                  Flexible(
                                                                    child: Text(
                                                                      AppHelper.translate(
                                                                        'grant_class_journal_officer_access',
                                                                      ),
                                                                      style: const TextStyle(fontSize: 12),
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
                                                        onTap: () {
                                                          final title = roleTitleCtrl.text.trim();
                                                          final u = selectedCandidate.value;
                                                          if (title.isEmpty || u == null) {
                                                            AppSnackbar.error(
                                                              context,
                                                              AppHelper.translate('fill_required_field'),
                                                            );
                                                            return;
                                                          }
                                                          final nextList = [...tempStructure.value];
                                                          final effectiveType = canManageTeachers ? mType : 'student';
                                                          final resolvedKey = ClassroomStructureMember.normalizeRoleKey(
                                                            selectedRoleKey.value,
                                                            title,
                                                            effectiveType,
                                                          );
                                                          final memberObj = ClassroomStructureMember(
                                                            id: editingIdx != null && editingIdx >= 0 && editingIdx < nextList.length ? nextList[editingIdx].id : 'role_${DateTime.now().microsecondsSinceEpoch}',
                                                            roleTitle: title,
                                                            roleKey: resolvedKey,
                                                            level: selectedLevelVN.value,
                                                            memberType: effectiveType,
                                                            userId: u.id ?? '',
                                                            userName: u.name ?? '',
                                                            userImage: u.image,
                                                            userIdNumber: u.regId,
                                                            orderIndex: editingIdx ?? nextList.length,
                                                            isJournalOfficer: effectiveType == 'student' && grantJournalAccess.value,
                                                          );
                                                          if (editingIdx != null && editingIdx >= 0 && editingIdx < nextList.length) {
                                                            nextList[editingIdx] = memberObj;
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
                                                                roleLabel: title,
                                                              ),
                                                            ];
                                                          }
                                                          resetStructureForm();
                                                        },
                                                        backgroundColor: theme.primaryColor,
                                                        borderRadius: BorderRadius.circular(9),
                                                        padding: const EdgeInsets.symmetric(
                                                          horizontal: 15,
                                                          vertical: 9.5,
                                                        ),
                                                        builder: (_) => Text(
                                                          editingIdx != null ? AppHelper.translate('save') : '+ ${AppHelper.translate("add")}',
                                                          style: const TextStyle(
                                                            fontSize: 12,
                                                            fontWeight: FontWeight.w600,
                                                            color: Colors.white,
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
                                    const SizedBox(height: 16),

                                    // Daftar Jabatan Struktur Kelas Saat Ini
                                    ValueListenableBuilder<List<ClassroomStructureMember>>(
                                      valueListenable: tempStructure,
                                      builder: (_, list, __) {
                                        if (list.isEmpty) {
                                          return Text(
                                            AppHelper.translate('no_structure_positions_yet'),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: theme.hintColor,
                                            ),
                                          );
                                        }
                                        return Column(
                                          children: List.generate(list.length, (i) {
                                            final m = list[i];
                                            final bool isT = m.memberType == 'teacher';
                                            final bool canModifyThisRow = !isT || canManageTeachers;
                                            final String keyBadge = isT ? AppHelper.translate(m.roleKey) : _localizedStudentKeyLabel(m.roleKey);
                                            return Container(
                                              margin: const EdgeInsets.only(bottom: 8),
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 12,
                                                vertical: 10,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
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
                                                      color: (isT ? const Color(0xFFF59E0B) : theme.primaryColor).withOpacity(0.1),
                                                      borderRadius: BorderRadius.circular(6),
                                                    ),
                                                    child: isT
                                                        ? Icon(
                                                            _teacherRoleIcon(m.roleKey),
                                                            size: 13,
                                                            color: const Color(0xFFF59E0B),
                                                          )
                                                        : Text(
                                                            'Lv.${m.level}',
                                                            style: TextStyle(
                                                              fontSize: 10.5,
                                                              fontWeight: FontWeight.w600,
                                                              color: theme.primaryColor,
                                                            ),
                                                          ),
                                                  ),
                                                  const SizedBox(width: 10),
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment: CrossAxisAlignment.start,
                                                      children: [
                                                        Text(
                                                          '${m.roleTitle} — ${m.userName}',
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: const TextStyle(
                                                            fontSize: 12,
                                                            fontWeight: FontWeight.w600,
                                                          ),
                                                        ),
                                                        const SizedBox(height: 2),
                                                        Text(
                                                          keyBadge,
                                                          maxLines: 1,
                                                          overflow: TextOverflow.ellipsis,
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            color: theme.hintColor,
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
                                                        copy[i] = copy[i].copyWith(isJournalOfficer: nextVal);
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
                                                          color: m.isJournalOfficer ? const Color(0xFF10B981).withOpacity(0.12) : theme.cardColor,
                                                          borderRadius: BorderRadius.circular(6),
                                                        ),
                                                        child: Icon(
                                                          Remix.book_read_line,
                                                          size: 13,
                                                          color: m.isJournalOfficer ? const Color(0xFF10B981) : theme.hintColor,
                                                        ),
                                                      ),
                                                    ),
                                                  if (canModifyThisRow) ...[
                                                    IconButton(
                                                      tooltip: AppHelper.translate('edit'),
                                                      onPressed: () => loadStructureIntoForm(i, m),
                                                      icon: Icon(
                                                        Remix.edit_2_line,
                                                        size: 15,
                                                        color: theme.primaryColor,
                                                      ),
                                                      visualDensity: VisualDensity.compact,
                                                    ),
                                                    IconButton(
                                                      tooltip: AppHelper.translate('delete'),
                                                      onPressed: () {
                                                        if (editingStructureIdxVN.value == i) {
                                                          resetStructureForm();
                                                        }
                                                        final copy = [...list]..removeAt(i);
                                                        tempStructure.value = copy;
                                                      },
                                                      icon: const Icon(
                                                        Remix.delete_bin_line,
                                                        size: 15,
                                                        color: Colors.redAccent,
                                                      ),
                                                      visualDensity: VisualDensity.compact,
                                                    ),
                                                  ] else
                                                    Padding(
                                                      padding: const EdgeInsets.only(left: 8),
                                                      child: Tooltip(
                                                        message: AppHelper.translate('teacher_role_admin_only_notice'),
                                                        child: Icon(
                                                          Remix.lock_2_line,
                                                          size: 15,
                                                          color: theme.hintColor,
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
                              // TAB 1: PEMBENTUKAN & EDIT TIM / KOMITE KELAS DINAMIS
                              // -----------------------------------------------
                              return SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: EdgeInsets.all(isNarrowModal ? 13 : 16),
                                      decoration: BoxDecoration(
                                        color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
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
                                                AppHelper.translate('team_name_label'),
                                                isRequired: true,
                                              ),
                                              TextField(
                                                controller: teamNameCtrl,
                                                style: const TextStyle(fontSize: 12.5),
                                                decoration: _cleanBoxDecoration(
                                                  context,
                                                  hintText: AppHelper.translate('team_preset_security_name'),
                                                ),
                                              ),
                                            ],
                                          );

                                          final Widget teamDescField = Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              _buildDialogFieldLabel(
                                                context,
                                                AppHelper.translate('team_task_description_label'),
                                              ),
                                              TextField(
                                                controller: teamDescCtrl,
                                                style: const TextStyle(fontSize: 12.5),
                                                decoration: _cleanBoxDecoration(
                                                  context,
                                                  hintText: AppHelper.translate('team_task_description_hint'),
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
                                                      editingTIdx != null ? AppHelper.translate('edit_classroom_team') : AppHelper.translate('create_classroom_team'),
                                                      style: TextStyle(
                                                        fontSize: 13,
                                                        fontWeight: FontWeight.w600,
                                                        color: editingTIdx != null ? const Color(0xFF0EA5E9) : theme.colorScheme.onSurface,
                                                      ),
                                                    ),
                                                  ),
                                                  if (editingTIdx != null)
                                                    InkWell(
                                                      onTap: resetTeamForm,
                                                      child: Text(
                                                        AppHelper.translate('cancel_edit'),
                                                        style: const TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight: FontWeight.w600,
                                                          color: Color(0xFFF43F5E),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                              const SizedBox(height: 10),

                                              // Template Cepat Tim / Komite
                                              Wrap(
                                                spacing: 6,
                                                runSpacing: 6,
                                                children: ClassroomFormController.presetClassroomTeams.map((tp) {
                                                  final String tName = AppHelper.translate(tp['name_key'] ?? '');
                                                  final String tCat = tp['category'] ?? 'custom';
                                                  final String tDesc = AppHelper.translate(tp['desc_key'] ?? '');
                                                  final Color cColor = _teamCategoryColor(tCat);
                                                  return InkWell(
                                                    borderRadius: BorderRadius.circular(7),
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
                                                        border: Border.all(color: borderColor),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          Icon(
                                                            _teamCategoryIcon(tCat),
                                                            size: 12,
                                                            color: cColor,
                                                          ),
                                                          const SizedBox(width: 5),
                                                          Text(
                                                            '+ $tName',
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                              fontWeight: FontWeight.w500,
                                                              color: theme.colorScheme.onSurface,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  );
                                                }).toList(),
                                              ),
                                              const SizedBox(height: 14),

                                              if (isNarrowModal) ...[
                                                teamNameField,
                                                const SizedBox(height: 12),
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
                                              const SizedBox(height: 14),

                                              _buildDialogFieldLabel(
                                                context,
                                                AppHelper.translate('select_team_leader_and_members_hint'),
                                                isRequired: true,
                                              ),
                                              TextField(
                                                controller: teamStudentSearchCtrl,
                                                onChanged: (v) => teamStudentSearchQueryVN.value = v,
                                                style: const TextStyle(fontSize: 12.5),
                                                decoration: _cleanBoxDecoration(
                                                  context,
                                                  hintText: AppHelper.translate('search_student_name_or_id'),
                                                  prefixIcon: Icon(
                                                    Remix.search_line,
                                                    size: 16,
                                                    color: theme.hintColor,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 8),

                                              Container(
                                                height: 175,
                                                decoration: BoxDecoration(
                                                  color: theme.cardColor,
                                                  borderRadius: BorderRadius.circular(10),
                                                  border: Border.all(color: borderColor),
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
                                                          AppHelper.translate('no_matching_records'),
                                                          style: TextStyle(
                                                            fontSize: 12,
                                                            color: theme.hintColor,
                                                          ),
                                                        ),
                                                      );
                                                    }

                                                    return ValueListenableBuilder<List<ClassroomTeamMember>>(
                                                      valueListenable: draftTeamMembersVN,
                                                      builder: (_, selectedMembers, __) {
                                                        return ListView.builder(
                                                          padding: const EdgeInsets.all(6),
                                                          itemCount: students.length,
                                                          itemBuilder: (_, idx) {
                                                            final s = students[idx];
                                                            final mIdx = selectedMembers.indexWhere((m) => m.userId == s.id);
                                                            final bool isSelected = mIdx >= 0;
                                                            final bool isLead = isSelected && selectedMembers[mIdx].isLeader;
                                                            return InkWell(
                                                              borderRadius: BorderRadius.circular(7),
                                                              onTap: () {
                                                                final copy = [...selectedMembers];
                                                                if (isSelected) {
                                                                  copy.removeAt(mIdx);
                                                                  if (copy.isNotEmpty && !copy.any((m) => m.isLeader)) {
                                                                    copy[0] = copy[0].copyWith(isLeader: true);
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
                                                                      color: isSelected ? theme.primaryColor : theme.hintColor,
                                                                    ),
                                                                    const SizedBox(width: 9),
                                                                    Expanded(
                                                                      child: Text(
                                                                        s.name ?? '-',
                                                                        maxLines: 1,
                                                                        overflow: TextOverflow.ellipsis,
                                                                        style: TextStyle(
                                                                          fontSize: 12,
                                                                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                                                        ),
                                                                      ),
                                                                    ),
                                                                    if (isSelected)
                                                                      InkWell(
                                                                        onTap: () {
                                                                          draftTeamMembersVN.value = selectedMembers.map((m) => m.copyWith(isLeader: m.userId == s.id)).toList();
                                                                        },
                                                                        child: Container(
                                                                          padding: const EdgeInsets.symmetric(
                                                                            horizontal: 7,
                                                                            vertical: 2.5,
                                                                          ),
                                                                          decoration: BoxDecoration(
                                                                            color: isLead ? const Color(0xFFF59E0B).withOpacity(0.15) : theme.scaffoldBackgroundColor,
                                                                            borderRadius: BorderRadius.circular(5),
                                                                          ),
                                                                          child: Text(
                                                                            isLead ? AppHelper.translate('team_leader_short') : AppHelper.translate('set_as_leader'),
                                                                            style: TextStyle(
                                                                              fontSize: 10,
                                                                              fontWeight: FontWeight.w600,
                                                                              color: isLead ? const Color(0xFFF59E0B) : theme.hintColor,
                                                                            ),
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
                                              const SizedBox(height: 12),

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
                                                              size: 17,
                                                              color: grant ? const Color(0xFF10B981) : theme.hintColor,
                                                            ),
                                                            const SizedBox(width: 7),
                                                            Flexible(
                                                              child: Text(
                                                                AppHelper.translate(
                                                                  'grant_class_journal_officer_access',
                                                                ),
                                                                style: const TextStyle(fontSize: 12),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                  DynamicButton(
                                                    onTap: () {
                                                      final tName = teamNameCtrl.text.trim();
                                                      if (tName.isEmpty || draftTeamMembersVN.value.isEmpty) {
                                                        AppSnackbar.error(
                                                          context,
                                                          AppHelper.translate('fill_required_field'),
                                                        );
                                                        return;
                                                      }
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
                                                    },
                                                    backgroundColor: const Color(0xFF0EA5E9),
                                                    borderRadius: BorderRadius.circular(9),
                                                    padding: const EdgeInsets.symmetric(
                                                      horizontal: 15,
                                                      vertical: 9.5,
                                                    ),
                                                    builder: (_) => Text(
                                                      editingTIdx != null ? AppHelper.translate('update_classroom_team') : '+ ${AppHelper.translate("create_classroom_team")}',
                                                      style: const TextStyle(
                                                        fontSize: 12,
                                                        fontWeight: FontWeight.w600,
                                                        color: Colors.white,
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
                                    const SizedBox(height: 16),

                                    ValueListenableBuilder<List<ClassroomTeam>>(
                                      valueListenable: tempTeams,
                                      builder: (_, tList, __) {
                                        if (tList.isEmpty) {
                                          return Text(
                                            AppHelper.translate('no_classroom_teams_yet'),
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: theme.hintColor,
                                            ),
                                          );
                                        }
                                        return Column(
                                          children: List.generate(tList.length, (tIdx) {
                                            final team = tList[tIdx];
                                            final Color tColor = _teamCategoryColor(team.categoryKey);
                                            final leader = team.leader;

                                            return Container(
                                              margin: const EdgeInsets.only(bottom: 10),
                                              padding: const EdgeInsets.all(13),
                                              decoration: BoxDecoration(
                                                color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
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
                                                        size: 16,
                                                        color: tColor,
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
                                                              style: const TextStyle(
                                                                fontSize: 13,
                                                                fontWeight: FontWeight.w600,
                                                              ),
                                                            ),
                                                            if (team.description.isNotEmpty)
                                                              Text(
                                                                team.description,
                                                                maxLines: 1,
                                                                overflow: TextOverflow.ellipsis,
                                                                style: TextStyle(
                                                                  fontSize: 11,
                                                                  color: theme.hintColor,
                                                                ),
                                                              ),
                                                          ],
                                                        ),
                                                      ),
                                                      IconButton(
                                                        tooltip: AppHelper.translate('edit'),
                                                        onPressed: () => loadTeamIntoForm(tIdx, team),
                                                        icon: Icon(
                                                          Remix.edit_2_line,
                                                          size: 16,
                                                          color: theme.primaryColor,
                                                        ),
                                                        visualDensity: VisualDensity.compact,
                                                      ),
                                                      IconButton(
                                                        onPressed: () {
                                                          if (editingTeamIdxVN.value == tIdx) {
                                                            resetTeamForm();
                                                          }
                                                          final copy = [...tList]..removeAt(tIdx);
                                                          tempTeams.value = copy;
                                                        },
                                                        icon: const Icon(
                                                          Remix.delete_bin_line,
                                                          size: 16,
                                                          color: Colors.redAccent,
                                                        ),
                                                        visualDensity: VisualDensity.compact,
                                                      ),
                                                    ],
                                                  ),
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
                                                            border: Border.all(
                                                              color: isLead ? tColor.withOpacity(0.4) : borderColor,
                                                            ),
                                                          ),
                                                          child: Row(
                                                            mainAxisSize: MainAxisSize.min,
                                                            children: [
                                                              if (isLead) ...[
                                                                Icon(
                                                                  Remix.vip_crown_2_line,
                                                                  size: 10.5,
                                                                  color: tColor,
                                                                ),
                                                                const SizedBox(width: 4),
                                                              ],
                                                              Text(
                                                                m.userName,
                                                                style: TextStyle(
                                                                  fontSize: 10.5,
                                                                  fontWeight: isLead ? FontWeight.w600 : FontWeight.w500,
                                                                  color: isLead ? tColor : theme.colorScheme.onSurface,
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
                                    padding: EdgeInsets.all(isNarrowModal ? 13 : 16),
                                    decoration: BoxDecoration(
                                      color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(color: borderColor),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _buildDialogFieldLabel(
                                          context,
                                          AppHelper.translate('officer_custom_label'),
                                        ),
                                        TextField(
                                          controller: officerRoleLabelCtrl,
                                          style: const TextStyle(fontSize: 12.5),
                                          decoration: _cleanBoxDecoration(
                                            context,
                                            hintText: AppHelper.translate('class_journal_officer'),
                                            prefixIcon: Icon(
                                              Remix.shield_user_line,
                                              size: 16,
                                              color: theme.hintColor,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 14),

                                        _buildDialogFieldLabel(
                                          context,
                                          AppHelper.translate('add_student_officer'),
                                          isRequired: true,
                                        ),
                                        TextField(
                                          controller: studentIdQuickCtrl,
                                          onChanged: (val) => officerSearchQueryVN.value = val,
                                          style: const TextStyle(fontSize: 12.5),
                                          decoration: _cleanBoxDecoration(
                                            context,
                                            hintText: AppHelper.translate(
                                              'enter_student_id_or_name_for_officer',
                                            ),
                                            prefixIcon: Icon(
                                              Remix.search_line,
                                              size: 16,
                                              color: theme.hintColor,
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
                                                    size: 16,
                                                    color: theme.hintColor,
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
                                          height: 215,
                                          decoration: BoxDecoration(
                                            color: theme.cardColor,
                                            borderRadius: BorderRadius.circular(11),
                                            border: Border.all(color: borderColor),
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
                                                    AppHelper.translate('no_matching_records'),
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      color: theme.hintColor,
                                                    ),
                                                  ),
                                                );
                                              }

                                              return ValueListenableBuilder<List<ClassroomJournalOfficer>>(
                                                valueListenable: tempOfficers,
                                                builder: (_, currentOfficers, __) {
                                                  final assignedIds = currentOfficers.map((o) => o.userId).toSet();

                                                  return ListView.separated(
                                                    padding: const EdgeInsets.all(8),
                                                    itemCount: filteredStudents.length,
                                                    separatorBuilder: (_, __) => const SizedBox(height: 4),
                                                    itemBuilder: (_, idx) {
                                                      final student = filteredStudents[idx];
                                                      final sid = student.id ?? '';
                                                      final bool isAssigned = assignedIds.contains(sid);
                                                      final existingOfficer = currentOfficers.firstWhereOrNull((o) => o.userId == sid);

                                                      return InkWell(
                                                        borderRadius: BorderRadius.circular(8),
                                                        onTap: () {
                                                          if (isAssigned) {
                                                            tempOfficers.value = currentOfficers.where((o) => o.userId != sid).toList();
                                                            tempStructure.value = tempStructure.value.map((m) => m.userId == sid ? m.copyWith(isJournalOfficer: false) : m).toList();
                                                          } else {
                                                            final structRole = tempStructure.value.firstWhereOrNull((m) => m.userId == sid && m.roleTitle.trim().isNotEmpty)?.roleTitle;
                                                            final customLabel = officerRoleLabelCtrl.text.trim().isNotEmpty ? officerRoleLabelCtrl.text.trim() : AppHelper.translate('class_journal_officer');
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
                                                            horizontal: 11,
                                                            vertical: 8,
                                                          ),
                                                          decoration: BoxDecoration(
                                                            color: isAssigned ? const Color(0xFF10B981).withOpacity(0.09) : Colors.transparent,
                                                            borderRadius: BorderRadius.circular(8),
                                                            border: Border.all(
                                                              color: isAssigned ? const Color(0xFF10B981).withOpacity(0.35) : Colors.transparent,
                                                            ),
                                                          ),
                                                          child: Row(
                                                            children: [
                                                              ImageWidget(
                                                                width: 30,
                                                                height: 30,
                                                                borderRadius: 8,
                                                                imageUrl: student.image,
                                                                initial: AppHelper.getInitials(student.name),
                                                                bgColor: isAssigned ? const Color(0xFF10B981).withOpacity(0.15) : theme.scaffoldBackgroundColor,
                                                                initialFontSize: 10.5,
                                                              ),
                                                              const SizedBox(width: 10),
                                                              Expanded(
                                                                child: Column(
                                                                  crossAxisAlignment: CrossAxisAlignment.start,
                                                                  children: [
                                                                    Text(
                                                                      student.name ?? '-',
                                                                      maxLines: 1,
                                                                      overflow: TextOverflow.ellipsis,
                                                                      style: TextStyle(
                                                                        fontSize: 12.5,
                                                                        fontWeight: isAssigned ? FontWeight.w600 : FontWeight.w500,
                                                                        color: theme.colorScheme.onSurface,
                                                                      ),
                                                                    ),
                                                                    if ((student.regId != null && student.regId!.isNotEmpty) || existingOfficer != null)
                                                                      Text(
                                                                        [
                                                                          if (student.regId != null && student.regId!.isNotEmpty) 'ID: ${student.regId}',
                                                                          if (existingOfficer != null) existingOfficer.roleLabel,
                                                                        ].join(' • '),
                                                                        maxLines: 1,
                                                                        overflow: TextOverflow.ellipsis,
                                                                        style: TextStyle(
                                                                          fontSize: 10.5,
                                                                          color: isAssigned ? const Color(0xFF10B981) : theme.hintColor,
                                                                        ),
                                                                      ),
                                                                  ],
                                                                ),
                                                              ),
                                                              Container(
                                                                padding: const EdgeInsets.symmetric(
                                                                  horizontal: 9,
                                                                  vertical: 4,
                                                                ),
                                                                decoration: BoxDecoration(
                                                                  color: isAssigned ? const Color(0xFF10B981) : theme.primaryColor.withOpacity(0.1),
                                                                  borderRadius: BorderRadius.circular(6),
                                                                ),
                                                                child: Row(
                                                                  mainAxisSize: MainAxisSize.min,
                                                                  children: [
                                                                    Icon(
                                                                      isAssigned ? Remix.check_line : Remix.add_line,
                                                                      size: 13,
                                                                      color: isAssigned ? Colors.white : theme.primaryColor,
                                                                    ),
                                                                    const SizedBox(width: 3),
                                                                    Text(
                                                                      isAssigned ? AppHelper.translate('added') : AppHelper.translate('add'),
                                                                      style: TextStyle(
                                                                        fontSize: 10.5,
                                                                        fontWeight: FontWeight.w600,
                                                                        color: isAssigned ? Colors.white : theme.primaryColor,
                                                                      ),
                                                                    ),
                                                                  ],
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
                                          AppHelper.translate('no_journal_officers_assigned'),
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: theme.hintColor,
                                          ),
                                        );
                                      }
                                      return Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: oList.map((o) {
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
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
                                                  bgColor: const Color(0xFF10B981).withOpacity(0.12),
                                                  initialFontSize: 9.5,
                                                ),
                                                const SizedBox(width: 7),
                                                Flexible(
                                                  child: Text(
                                                    '${o.userName} (${o.roleLabel})',
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w600,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                InkWell(
                                                  onTap: () {
                                                    tempOfficers.value = oList.where((x) => x.userId != o.userId).toList();
                                                    tempStructure.value = tempStructure.value.map((m) => m.userId == o.userId ? m.copyWith(isJournalOfficer: false) : m).toList();
                                                  },
                                                  child: const Icon(
                                                    Remix.close_circle_line,
                                                    size: 16,
                                                    color: Colors.redAccent,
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
                    const SizedBox(height: 14),

                    // Bottom Save Button (Hanya tampil saat Mode Edit)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(AppHelper.translate('cancel')),
                        ),
                        const SizedBox(width: 8),
                        Obx(
                          () => DynamicButton(
                            isLoading: _classroomController.isSavingStructure.value,
                            onTap: () async {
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
                            backgroundColor: theme.primaryColor,
                            borderRadius: BorderRadius.circular(10),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 11,
                            ),
                            builder: (_) => Text(
                              AppHelper.translate('save'),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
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

  /// Tampilan Read-Only (Mode Lihat) Daftar Struktur Organisasi Kelas, Wali Kelas, Pengurus Siswa, Tim, & Petugas Jurnal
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
    // Demi privasi & mencegah intimidasi, seksi & badge Petugas Jurnal di Mode Lihat
    // HANYA ditampilkan untuk Admin, Principal, dan Guru/Staff di struktur organisasi kelas (Wali Kelas / Advisor Lv 1..6)
    final bool canSeeJournalInView = room.canViewJournalOfficersList(
      _currentUser?.id,
      _currentUser?.role,
    );
    final teachers = structureList.where((m) => m.memberType == 'teacher' && m.userName.trim().isNotEmpty).toList()..sort((a, b) => a.level.compareTo(b.level));

    if (teachers.isEmpty && room.homeroomTeacherName != null && room.homeroomTeacherName!.trim().isNotEmpty) {
      teachers.add(
        ClassroomStructureMember(
          id: 'homeroom_view_fallback',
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

    final students = structureList.where((m) => m.memberType != 'teacher' && m.userName.trim().isNotEmpty).toList()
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
            color: const Color(0xFFF59E0B),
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
              gap: 10,
              items: teachers.map((t) {
                return Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      ImageWidget(
                        width: 38,
                        height: 38,
                        borderRadius: 10,
                        imageUrl: t.userImage,
                        initial: AppHelper.getInitials(t.userName),
                        bgColor: const Color(0xFFF59E0B).withOpacity(0.14),
                        initialFontSize: 12,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t.roleTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFF59E0B),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              t.userName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface,
                              ),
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
            color: theme.primaryColor,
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
                final String keyLabel = _localizedStudentKeyLabel(s.roleKey);
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: theme.primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Lv.${s.level}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: theme.primaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      ImageWidget(
                        width: 34,
                        height: 34,
                        borderRadius: 8,
                        imageUrl: s.userImage,
                        initial: AppHelper.getInitials(s.userName),
                        bgColor: theme.primaryColor.withOpacity(0.12),
                        initialFontSize: 11,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    s.roleTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: theme.primaryColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5.5,
                                    vertical: 1.5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: theme.cardColor,
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Text(
                                    keyLabel,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: theme.hintColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${s.userName}${s.userIdNumber != null && s.userIdNumber!.isNotEmpty ? " • ID: ${s.userIdNumber}" : ""}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (canSeeJournalInView && s.isJournalOfficer)
                        Tooltip(
                          message: AppHelper.translate('journal_officer_badge'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Remix.book_read_line,
                                  size: 12,
                                  color: Color(0xFF10B981),
                                ),
                                if (!isNarrowModal) ...[
                                  const SizedBox(width: 4),
                                  Text(
                                    AppHelper.translate('journal_officer_badge'),
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF10B981),
                                    ),
                                  ),
                                ],
                              ],
                            ),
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
            icon: Remix.team_line,
            color: const Color(0xFF0EA5E9),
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
                final Color tColor = _teamCategoryColor(team.categoryKey);
                final leader = team.leader;
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _teamCategoryIcon(team.categoryKey),
                            size: 16,
                            color: tColor,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              team.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (canSeeJournalInView && team.isJournalOfficerTeam)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF10B981).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              child: Text(
                                AppHelper.translate('journal_officer_badge'),
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF10B981),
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
                            fontSize: 11,
                            color: theme.hintColor,
                          ),
                        ),
                      ],
                      if (team.members.isNotEmpty) ...[
                        const SizedBox(height: 9),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: team.members.map((m) {
                            final bool isLead = leader != null && leader.userId == m.userId;
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8.5,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: theme.cardColor,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: isLead ? tColor.withOpacity(0.4) : borderColor,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (isLead) ...[
                                    Icon(
                                      Remix.vip_crown_2_line,
                                      size: 11,
                                      color: tColor,
                                    ),
                                    const SizedBox(width: 4),
                                  ],
                                  Text(
                                    m.userName,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: isLead ? FontWeight.w600 : FontWeight.w500,
                                      color: isLead ? tColor : theme.colorScheme.onSurface,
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

            // 4. Seksi Petugas Jurnal & Absensi Kelas (Hanya terlihat oleh Petugas Jurnal, Guru Struktur Kelas, Admin & Principal)
            _buildViewSectionHeader(
              context,
              icon: Remix.book_read_line,
              color: const Color(0xFF10B981),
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
                spacing: 8,
                runSpacing: 8,
                children: officersList.map((o) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ImageWidget(
                          width: 26,
                          height: 26,
                          borderRadius: 7,
                          imageUrl: o.userImage,
                          initial: AppHelper.getInitials(o.userName),
                          bgColor: const Color(0xFF10B981).withOpacity(0.12),
                          initialFontSize: 10,
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              o.userName,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              o.roleLabel,
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF10B981),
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
    required Color color,
    required String title,
    required int count,
  }) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            '$title ($count)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface,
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
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
      decoration: BoxDecoration(
        color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        message,
        style: TextStyle(fontSize: 11.5, color: theme.hintColor),
      ),
    );
  }
}
