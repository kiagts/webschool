import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/classroom_form_controller.dart';

class ClassroomFormScreen extends StatefulWidget {
  final ClassroomModel? classroom;
  const ClassroomFormScreen({super.key, this.classroom});

  @override
  State<ClassroomFormScreen> createState() => _ClassroomFormScreenState();
}

class _ClassroomFormScreenState extends State<ClassroomFormScreen> {
  late ClassroomFormController controller;
  final InstitutionSettingController institutionController = Get.find<InstitutionSettingController>();

  @override
  void initState() {
    super.initState();
    controller = Get.put(ClassroomFormController(classroomData: widget.classroom));
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<ClassroomFormController>();
  }

  // Helper untuk membuat label field di atas kotak input (bukan menempel di garis border)
  Widget _buildCleanFieldLabel(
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
            color: theme.colorScheme.onSurface.withOpacity(0.8),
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

  InputDecoration _cleanBoxInputDecoration(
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
        color: theme.colorScheme.onSurface.withOpacity(0.4),
      ),
      prefixIcon: prefixIcon,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: fillColor ?? (isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC)),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('classroom_form').toTitleCase(),
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            vertical: kSpacing,
            horizontal: isDesktop ? desktopContentPadding : kSpacing,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Kartu Informasi Utama Kelas
              Container(
                padding: const EdgeInsets.symmetric(vertical: kSpacing),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(kBorderRadius),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(kSpacing),
                  child: FormBuilder(
                    key: controller.formKey,
                    child: StaggeredGrid.count(
                      crossAxisCount: isDesktop ? 2 : 1,
                      crossAxisSpacing: kSpacing,
                      mainAxisSpacing: kSpacing * 2,
                      children: [
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 2,
                          child: _buildImageField(),
                        ),
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 1,
                          child: FormBuilderTextField(
                            name: 'name',
                            controller: controller.nameController,
                            decoration: AppDecoration.customInputDecoration(
                              context,
                              labelText: '${AppHelper.translate('name').toTitleCase()}*',
                              hintText: AppHelper.translate('name').toTitleCase(),
                              prefixIcon: Icon(
                                Remix.user_line,
                                color: theme.colorScheme.onSurface.withOpacity(0.5),
                              ),
                            ),
                            style: AppDecoration.inputTextStyle(context),
                            validator: FormBuilderValidators.compose([
                              FormBuilderValidators.required(
                                errorText: AppHelper.translate('required'),
                              ),
                            ]),
                          ),
                        ),
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 1,
                          child: FormBuilderTextField(
                            name: 'code',
                            controller: controller.codeController,
                            decoration: AppDecoration.customInputDecoration(
                              context,
                              labelText: '${AppHelper.translate('code').toTitleCase()}*',
                              hintText: AppHelper.translate('code').toTitleCase(),
                              prefixIcon: Icon(
                                Remix.code_line,
                                color: theme.colorScheme.onSurface.withOpacity(0.5),
                              ),
                            ),
                            style: AppDecoration.inputTextStyle(context),
                            validator: FormBuilderValidators.compose([
                              FormBuilderValidators.required(
                                errorText: AppHelper.translate('required'),
                              ),
                              FormBuilderValidators.maxLength(
                                4,
                                errorText: '${AppHelper.translate('code_max_length')} 4',
                              ),
                            ]),
                          ),
                        ),
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 1,
                          child: _buildRunningYearField(),
                        ),
                        if (institutionController.schoolSetting.value?.type == 'university') ...[
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: DropdownSearchFieldWidget<FacultyModel>(
                              labelText: '${AppHelper.translate('faculty').toTitleCase()}*',
                              hintText: AppHelper.translate('select_faculty').toSentenceCase(),
                              selectedValue: controller.selectedFaculty.value,
                              asyncItems: (filter) async => controller.fetchFaculties(),
                              itemAsString: (FacultyModel item) => item.name ?? '',
                              dropdownBuilder: (context, selectedItem) => Text(
                                controller.selectedFaculty.value?.name ?? AppHelper.translate('select_faculty').toSentenceCase(),
                                style: AppDecoration.inputTextStyle(context),
                              ),
                              onChanged: (item) {
                                controller.selectedFaculty.value = item;
                                controller.selectedDepartment.value = null;
                                controller.selectedTrackMajor.value = null;
                                controller.selectedSection.value = null;
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: DropdownSearchFieldWidget<DepartmentModel>(
                              labelText: '${AppHelper.translate('department').toTitleCase()}*',
                              hintText: AppHelper.translate('select_department').toSentenceCase(),
                              selectedValue: controller.selectedDepartment.value,
                              asyncItems: (filter) async => controller.fetchDepartments(),
                              itemAsString: (DepartmentModel item) => item.name ?? '',
                              enable: controller.selectedFaculty.value != null,
                              dropdownBuilder: (context, selectedItem) => Text(
                                controller.selectedDepartment.value?.name ?? AppHelper.translate('select_department').toSentenceCase(),
                                style: AppDecoration.inputTextStyle(context),
                              ),
                              onChanged: (item) {
                                controller.selectedDepartment.value = item;
                                controller.selectedTrackMajor.value = null;
                                controller.selectedSection.value = null;
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                        ],
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 1,
                          child: DropdownSearchFieldWidget<TrackMajorModel>(
                            labelText: '${AppHelper.translate('track_major').toTitleCase()}*',
                            hintText: AppHelper.translate('select_track_major').toSentenceCase(),
                            selectedValue: controller.selectedTrackMajor.value,
                            asyncItems: (filter) async => controller.fetchTrackMajors(),
                            itemAsString: (TrackMajorModel item) => item.name,
                            enable: institutionController.schoolSetting.value?.type == 'university' ? controller.selectedDepartment.value != null : true,
                            dropdownBuilder: (context, selectedItem) => Text(
                              controller.selectedTrackMajor.value?.name ?? AppHelper.translate('select_track_major').toSentenceCase(),
                              style: AppDecoration.inputTextStyle(context),
                            ),
                            onChanged: (item) {
                              controller.selectedTrackMajor.value = item;
                              controller.selectedSection.value = null;
                            },
                            compareFn: (i, s) => i.id == s.id,
                          ),
                        ),
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 1,
                          child: DropdownSearchFieldWidget<StudyYearModel>(
                            labelText: '${AppHelper.translate('study_year').toTitleCase()}*',
                            hintText: AppHelper.translate('select_study_year').toSentenceCase(),
                            selectedValue: controller.selectedStudyYear.value,
                            asyncItems: (filter) async => controller.fetchStudyYears(),
                            itemAsString: (StudyYearModel item) => item.name,
                            dropdownBuilder: (context, selectedItem) => Text(
                              controller.selectedStudyYear.value?.name ?? AppHelper.translate('select_study_year').toSentenceCase(),
                              style: AppDecoration.inputTextStyle(context),
                            ),
                            onChanged: (item) {
                              controller.selectedStudyYear.value = item;
                              controller.selectedSection.value = null;
                            },
                            compareFn: (i, s) => i.id == s.id,
                          ),
                        ),
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 1,
                          child: DropdownSearchFieldWidget<SectionModel>(
                            labelText: '${AppHelper.translate('section').toTitleCase()}*',
                            hintText: AppHelper.translate('select_section').toSentenceCase(),
                            selectedValue: controller.selectedSection.value,
                            asyncItems: (filter) async => controller.fetchSections(),
                            itemAsString: (SectionModel item) => item.name ?? '',
                            enable: controller.selectedTrackMajor.value != null,
                            dropdownBuilder: (context, selectedItem) => Text(
                              controller.selectedSection.value?.name ?? AppHelper.translate('select_section').toSentenceCase(),
                              style: AppDecoration.inputTextStyle(context),
                            ),
                            onChanged: (item) {
                              controller.selectedSection.value = item;
                            },
                            compareFn: (i, s) => i.id == s.id,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 2. Kartu Struktur Organisasi Kelas Dinamis (Wali Kelas, Pembina, & Hierarki Pengurus Siswa)
              _buildDynamicStructureCard(context),
              const SizedBox(height: 16),

              // 3. Kartu Tim & Komite Kerja Kelas Dinamis
              _buildClassroomTeamsCard(context),
              const SizedBox(height: 16),

              // 4. Kartu Petugas Jurnal & Absensi Kelas
              _buildJournalOfficersCard(context),
              const SizedBox(height: 16),

              // 5. Tombol Simpan
              Container(
                padding: const EdgeInsets.all(kSpacing),
                decoration: BoxDecoration(
                  color: theme.cardColor,
                  borderRadius: BorderRadius.circular(kBorderRadius),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '* ${AppHelper.translate('is_required')}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                    DynamicButton(
                      isLoading: controller.isLoading.value,
                      onTap: controller.isLoading.value ? null : () => controller.save(context: context),
                      builder: (isHovered) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Remix.save_line, color: Colors.white, size: 17),
                          const SizedBox(width: 6),
                          Text(
                            AppHelper.translate('save').toTitleCase(),
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      backgroundColor: theme.primaryColor,
                      hoverColor: theme.primaryColor.withOpacity(0.85),
                      padding: const EdgeInsets.symmetric(
                        horizontal: kSpacing,
                        vertical: 16,
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ===========================================================================
  // KARTU STRUKTUR ORGANISASI KELAS DINAMIS (DENGAN KEY, NAMA BEBAS, & LEVEL DINAMIS)
  // ===========================================================================
  Widget _buildDynamicStructureCard(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark ? Colors.white.withOpacity(0.07) : theme.dividerColor.withOpacity(0.08);

    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kBorderRadius),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: theme.primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Remix.organization_chart,
                  color: theme.primaryColor,
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('class_organization_structure'),
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppHelper.translate('class_structure_dynamic_desc'),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurface.withOpacity(0.55),
                      ),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: AppHelper.translate('add_structure_position'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => _showAddOrEditStructureRoleDialog(context),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: MediaQuery.of(context).size.width < 540 ? 9 : 13,
                      vertical: 8.5,
                    ),
                    decoration: BoxDecoration(
                      color: theme.primaryColor,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Remix.add_line, size: 16, color: Colors.white),
                        if (MediaQuery.of(context).size.width >= 540) ...[
                          const SizedBox(width: 5),
                          Text(
                            AppHelper.translate('add_structure_position'),
                            style: const TextStyle(
                              fontSize: 11.5,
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
          ),
          const SizedBox(height: 14),

          // Quick Add Preset Position Chips (Sepenuhnya Terlokalisasi)
          Text(
            AppHelper.translate('quick_add_position_template'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface.withOpacity(0.65),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: ClassroomFormController.presetStructureRoles.map((preset) {
              final String titleKey = preset['title_key'] ?? '';
              final String localizedTitle = AppHelper.translate(titleKey);
              final String mType = preset['type'] ?? 'student';
              final String rKey = preset['role_key'] ?? 'captain';
              final int defLevel = int.tryParse(preset['level'] ?? '1') ?? 1;
              final bool defaultJournal = preset['journal'] == 'true';

              return InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _showAddOrEditStructureRoleDialog(
                  context,
                  initialRoleTitle: localizedTitle,
                  initialRoleKey: rKey,
                  initialLevel: defLevel,
                  initialMemberType: mType,
                  initialJournalOfficer: defaultJournal,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: theme.scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        mType == 'teacher' ? Remix.user_star_line : Remix.award_line,
                        size: 12.5,
                        color: mType == 'teacher' ? const Color(0xFFF59E0B) : theme.primaryColor,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        '+ $localizedTitle',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: theme.colorScheme.onSurface.withOpacity(0.85),
                        ),
                      ),
                      if (mType == 'student') ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4.5,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: theme.primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            'Lv.$defLevel',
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
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // Daftar Jabatan yang Sudah Ditambahkan
          Obx(() {
            if (controller.structureMembers.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: borderColor),
                ),
                child: Center(
                  child: Text(
                    AppHelper.translate('no_structure_positions_yet'),
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurface.withOpacity(0.5),
                    ),
                  ),
                ),
              );
            }

            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.structureMembers.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, idx) {
                final member = controller.structureMembers[idx];
                final bool isTeacher = member.memberType == 'teacher';
                final Color accent = isTeacher ? const Color(0xFFF59E0B) : theme.primaryColor;
                final String keyLabel = isTeacher ? AppHelper.translate(member.roleKey) : _localizedStudentKeyLabel(member.roleKey);

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
                  decoration: BoxDecoration(
                    color: theme.scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      // Badge Level / Urutan Hierarki
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: isTeacher
                            ? Icon(
                                Remix.vip_crown_2_line,
                                size: 13,
                                color: accent,
                              )
                            : Text(
                                'Lv.${member.level}',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  color: accent,
                                ),
                              ),
                      ),
                      const SizedBox(width: 10),
                      ImageWidget(
                        width: 34,
                        height: 34,
                        borderRadius: 8,
                        imageUrl: member.userImage,
                        initial: AppHelper.getInitials(member.userName),
                        bgColor: accent.withOpacity(0.12),
                        initialFontSize: 11,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  member.roleTitle,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: accent,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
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
                                      fontWeight: FontWeight.w500,
                                      color: theme.hintColor,
                                    ),
                                  ),
                                ),
                                if (member.isJournalOfficer)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10B981).withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(4),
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
                            const SizedBox(height: 2),
                            Text(
                              '${member.userName.isNotEmpty ? member.userName : "-"}${member.userIdNumber != null && member.userIdNumber!.isNotEmpty ? " • ${member.userIdNumber}" : ""}',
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
                      if (controller.structureMembers.length > 1) ...[
                        IconButton(
                          tooltip: AppHelper.translate('move_up'),
                          onPressed: idx > 0 ? () => controller.moveStructureRole(idx, -1) : null,
                          icon: Icon(
                            Remix.arrow_up_s_line,
                            size: 16,
                            color: idx > 0 ? theme.hintColor : theme.disabledColor,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                        IconButton(
                          tooltip: AppHelper.translate('move_down'),
                          onPressed: idx < controller.structureMembers.length - 1 ? () => controller.moveStructureRole(idx, 1) : null,
                          icon: Icon(
                            Remix.arrow_down_s_line,
                            size: 16,
                            color: idx < controller.structureMembers.length - 1 ? theme.hintColor : theme.disabledColor,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                      IconButton(
                        tooltip: AppHelper.translate('edit'),
                        onPressed: () => _showAddOrEditStructureRoleDialog(
                          context,
                          editIndex: idx,
                          existingMember: member,
                        ),
                        icon: Icon(
                          Remix.edit_2_line,
                          size: 16,
                          color: theme.primaryColor,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      IconButton(
                        tooltip: AppHelper.translate('delete'),
                        onPressed: () => controller.removeStructureRoleAt(idx),
                        icon: const Icon(
                          Remix.delete_bin_line,
                          size: 16,
                          color: Colors.redAccent,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                );
              },
            );
          }),
        ],
      ),
    );
  }

  // ===========================================================================
  // KARTU TIM & KOMITE KERJA KELAS DINAMIS (DENGAN KEMAMPUAN EDIT ANGGOTA & NAMA)
  // ===========================================================================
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

  Widget _buildClassroomTeamsCard(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark ? Colors.white.withOpacity(0.07) : theme.dividerColor.withOpacity(0.08);

    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kBorderRadius),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFF0EA5E9).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Remix.team_line,
                  color: Color(0xFF0EA5E9),
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('classroom_teams_and_divisions'),
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppHelper.translate('classroom_teams_dynamic_desc'),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurface.withOpacity(0.55),
                      ),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: AppHelper.translate('create_classroom_team'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => _showAddOrEditClassroomTeamDialog(context),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: MediaQuery.of(context).size.width < 540 ? 9 : 13,
                      vertical: 8.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0EA5E9),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Remix.add_line, size: 16, color: Colors.white),
                        if (MediaQuery.of(context).size.width >= 540) ...[
                          const SizedBox(width: 5),
                          Text(
                            AppHelper.translate('create_classroom_team'),
                            style: const TextStyle(
                              fontSize: 11.5,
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
          ),
          const SizedBox(height: 14),

          Text(
            AppHelper.translate('quick_add_team_template'),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: theme.colorScheme.onSurface.withOpacity(0.65),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: ClassroomFormController.presetClassroomTeams.map((tp) {
              final String tName = AppHelper.translate(tp['name_key'] ?? '');
              final String tCat = tp['category'] ?? 'custom';
              final String tDesc = AppHelper.translate(tp['desc_key'] ?? '');
              final Color cColor = _teamCategoryColor(tCat);

              return InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _showAddOrEditClassroomTeamDialog(
                  context,
                  initialName: tName,
                  initialCategory: tCat,
                  initialDescription: tDesc,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: theme.scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_teamCategoryIcon(tCat), size: 12.5, color: cColor),
                      const SizedBox(width: 5),
                      Text(
                        '+ $tName',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: theme.colorScheme.onSurface.withOpacity(0.85),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          Obx(() {
            if (controller.classroomTeams.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 16),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: borderColor),
                ),
                child: Center(
                  child: Text(
                    AppHelper.translate('no_classroom_teams_yet'),
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurface.withOpacity(0.5),
                    ),
                  ),
                ),
              );
            }

            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.classroomTeams.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, idx) {
                final team = controller.classroomTeams[idx];
                final Color tColor = _teamCategoryColor(team.categoryKey);
                final leader = team.leader;

                return Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: theme.scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: tColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              _teamCategoryIcon(team.categoryKey),
                              size: 15,
                              color: tColor,
                            ),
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
                                        team.name,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                    ),
                                    if (team.isJournalOfficerTeam) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF10B981).withOpacity(0.12),
                                          borderRadius: BorderRadius.circular(4),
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
                                  ],
                                ),
                                if (team.description.isNotEmpty)
                                  Text(
                                    team.description,
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: theme.hintColor,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(7),
                            onTap: () => _showAddOrEditClassroomTeamDialog(
                              context,
                              editIndex: idx,
                              existingTeam: team,
                            ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: theme.primaryColor.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Remix.edit_2_line,
                                    size: 13.5,
                                    color: theme.primaryColor,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    AppHelper.translate('edit'),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: theme.primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            onPressed: () => controller.removeClassroomTeamAt(idx),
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
                        const SizedBox(height: 10),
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
              },
            );
          }),
        ],
      ),
    );
  }

  // ===========================================================================
  // DIALOG TAMBAH / EDIT TIM & KOMITE KELAS (DESAIN LEGA & FORM FIELD BERSIH)
  // ===========================================================================
  void _showAddOrEditClassroomTeamDialog(
    BuildContext context, {
    int? editIndex,
    ClassroomTeam? existingTeam,
    String initialName = '',
    String initialCategory = 'security',
    String initialDescription = '',
  }) {
    final nameCtrl = TextEditingController(
      text: existingTeam?.name ?? initialName,
    );
    final descCtrl = TextEditingController(
      text: existingTeam?.description ?? initialDescription,
    );
    final searchCtrl = TextEditingController();
    final ValueNotifier<String> categoryNotifier = ValueNotifier<String>(
      existingTeam?.categoryKey ?? initialCategory,
    );
    final ValueNotifier<bool> journalTeamNotifier = ValueNotifier<bool>(
      existingTeam?.isJournalOfficerTeam ?? false,
    );
    final ValueNotifier<List<ClassroomTeamMember>> membersNotifier = ValueNotifier<List<ClassroomTeamMember>>(
      existingTeam?.members.map((e) => e.copyWith()).toList() ?? [],
    );
    final ValueNotifier<String> searchQueryNotifier = ValueNotifier<String>('');

    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final borderColor = isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFCBD5E1).withOpacity(0.7);

        return Dialog(
          backgroundColor: theme.cardColor,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540, maxHeight: 720),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header Dialog
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0EA5E9).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Remix.team_line,
                          size: 18,
                          color: Color(0xFF0EA5E9),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              editIndex != null ? AppHelper.translate('edit_classroom_team') : AppHelper.translate('create_classroom_team'),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppHelper.translate('classroom_teams_dynamic_desc'),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: theme.hintColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Remix.close_line, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Divider(height: 1, color: borderColor),
                  const SizedBox(height: 16),

                  // Body Form
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildCleanFieldLabel(
                            context,
                            AppHelper.translate('team_name_label'),
                            isRequired: true,
                          ),
                          TextField(
                            controller: nameCtrl,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: theme.colorScheme.onSurface,
                            ),
                            decoration: _cleanBoxInputDecoration(
                              context,
                              hintText: AppHelper.translate('team_preset_security_name'),
                              prefixIcon: Icon(
                                Remix.bookmark_3_line,
                                size: 16,
                                color: theme.hintColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          _buildCleanFieldLabel(
                            context,
                            AppHelper.translate('team_task_description_label'),
                          ),
                          TextField(
                            controller: descCtrl,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: theme.colorScheme.onSurface,
                            ),
                            decoration: _cleanBoxInputDecoration(
                              context,
                              hintText: AppHelper.translate('team_task_description_hint'),
                              prefixIcon: Icon(
                                Remix.file_list_2_line,
                                size: 16,
                                color: theme.hintColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          _buildCleanFieldLabel(
                            context,
                            AppHelper.translate('category'),
                          ),
                          ValueListenableBuilder<String>(
                            valueListenable: categoryNotifier,
                            builder: (_, selCat, __) {
                              final cats = [
                                ('security', AppHelper.translate('team_cat_security')),
                                ('religion', AppHelper.translate('team_cat_religion')),
                                ('cleanliness', AppHelper.translate('team_cat_cleanliness')),
                                ('logistics', AppHelper.translate('team_cat_logistics')),
                                ('academic', AppHelper.translate('team_cat_academic')),
                                ('wellbeing', AppHelper.translate('team_cat_wellbeing')),
                              ];
                              return Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                children: cats.map((cat) {
                                  final bool isSel = selCat == cat.$1;
                                  final Color cColor = _teamCategoryColor(cat.$1);
                                  return InkWell(
                                    borderRadius: BorderRadius.circular(8),
                                    onTap: () => categoryNotifier.value = cat.$1,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isSel ? cColor.withOpacity(0.12) : theme.scaffoldBackgroundColor,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: isSel ? cColor : borderColor,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _teamCategoryIcon(cat.$1),
                                            size: 13,
                                            color: isSel ? cColor : theme.hintColor,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            cat.$2,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                                              color: isSel ? cColor : theme.colorScheme.onSurface,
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
                          const SizedBox(height: 16),

                          _buildCleanFieldLabel(
                            context,
                            AppHelper.translate('select_team_leader_and_members_hint'),
                            isRequired: true,
                          ),
                          TextField(
                            controller: searchCtrl,
                            onChanged: (v) => searchQueryNotifier.value = v,
                            style: const TextStyle(fontSize: 12.5),
                            decoration: _cleanBoxInputDecoration(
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
                            height: 200,
                            decoration: BoxDecoration(
                              color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(11),
                              border: Border.all(color: borderColor),
                            ),
                            child: ValueListenableBuilder<String>(
                              valueListenable: searchQueryNotifier,
                              builder: (_, query, __) {
                                final q = query.trim().toLowerCase();
                                final students = controller.availableStudents.where((s) {
                                  if (q.isEmpty) return true;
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
                                  valueListenable: membersNotifier,
                                  builder: (_, selectedMembers, __) {
                                    return ListView.separated(
                                      padding: const EdgeInsets.all(8),
                                      itemCount: students.length,
                                      separatorBuilder: (_, __) => const SizedBox(height: 4),
                                      itemBuilder: (_, i) {
                                        final s = students[i];
                                        final idxInTeam = selectedMembers.indexWhere((m) => m.userId == s.id);
                                        final bool isMember = idxInTeam >= 0;
                                        final bool isLead = isMember && selectedMembers[idxInTeam].isLeader;

                                        return InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: () {
                                            final copy = [...selectedMembers];
                                            if (isMember) {
                                              copy.removeAt(idxInTeam);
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
                                            membersNotifier.value = copy;
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 8,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isMember ? theme.primaryColor.withOpacity(0.08) : Colors.transparent,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: isMember ? theme.primaryColor.withOpacity(0.3) : Colors.transparent,
                                              ),
                                            ),
                                            child: Row(
                                              children: [
                                                Icon(
                                                  isMember ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                                  size: 17,
                                                  color: isMember ? theme.primaryColor : theme.hintColor,
                                                ),
                                                const SizedBox(width: 9),
                                                Expanded(
                                                  child: Text(
                                                    s.name ?? '-',
                                                    style: TextStyle(
                                                      fontSize: 12.5,
                                                      fontWeight: isMember ? FontWeight.w600 : FontWeight.w500,
                                                      color: theme.colorScheme.onSurface,
                                                    ),
                                                  ),
                                                ),
                                                if (isMember)
                                                  InkWell(
                                                    onTap: () {
                                                      final copy = selectedMembers.map((m) => m.copyWith(isLeader: m.userId == s.id)).toList();
                                                      membersNotifier.value = copy;
                                                    },
                                                    child: Container(
                                                      padding: const EdgeInsets.symmetric(
                                                        horizontal: 8,
                                                        vertical: 3.5,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: isLead ? const Color(0xFFF59E0B).withOpacity(0.16) : theme.cardColor,
                                                        borderRadius: BorderRadius.circular(6),
                                                        border: Border.all(
                                                          color: isLead ? const Color(0xFFF59E0B) : borderColor,
                                                        ),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize: MainAxisSize.min,
                                                        children: [
                                                          Icon(
                                                            Remix.vip_crown_2_line,
                                                            size: 11,
                                                            color: isLead ? const Color(0xFFF59E0B) : theme.hintColor,
                                                          ),
                                                          const SizedBox(width: 4),
                                                          Text(
                                                            isLead ? AppHelper.translate('team_leader_short') : AppHelper.translate('set_as_leader'),
                                                            style: TextStyle(
                                                              fontSize: 10,
                                                              fontWeight: FontWeight.w600,
                                                              color: isLead ? const Color(0xFFF59E0B) : theme.hintColor,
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
                          const SizedBox(height: 12),

                          ValueListenableBuilder<bool>(
                            valueListenable: journalTeamNotifier,
                            builder: (_, isJournalTeam, __) {
                              return InkWell(
                                borderRadius: BorderRadius.circular(10),
                                onTap: () => journalTeamNotifier.value = !isJournalTeam,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 10,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isJournalTeam ? const Color(0xFF10B981).withOpacity(0.08) : (isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC)),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: isJournalTeam ? const Color(0xFF10B981).withOpacity(0.45) : borderColor,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        isJournalTeam ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                        size: 17,
                                        color: isJournalTeam ? const Color(0xFF10B981) : theme.hintColor,
                                      ),
                                      const SizedBox(width: 9),
                                      Expanded(
                                        child: Text(
                                          AppHelper.translate(
                                            'grant_class_journal_officer_access',
                                          ),
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w500,
                                            color: theme.colorScheme.onSurface,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Divider(height: 1, color: borderColor),
                  const SizedBox(height: 14),

                  // Actions
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                          AppHelper.translate('cancel'),
                          style: const TextStyle(fontSize: 12.5),
                        ),
                      ),
                      const SizedBox(width: 8),
                      DynamicButton(
                        onTap: () {
                          final tName = nameCtrl.text.trim();
                          if (tName.isEmpty) {
                            AppSnackbar.error(
                              context,
                              AppHelper.translate('fill_required_field'),
                            );
                            return;
                          }
                          controller.saveClassroomTeam(
                            editIndex: editIndex,
                            name: tName,
                            categoryKey: categoryNotifier.value,
                            description: descCtrl.text.trim(),
                            isJournalOfficerTeam: journalTeamNotifier.value,
                            members: membersNotifier.value,
                          );
                          Navigator.pop(ctx);
                        },
                        backgroundColor: theme.primaryColor,
                        borderRadius: BorderRadius.circular(9),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        builder: (_) => Text(
                          editIndex != null ? AppHelper.translate('update_classroom_team') : AppHelper.translate('save'),
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // ===========================================================================
  // KARTU PETUGAS JURNAL & ABSENSI KELAS
  // ===========================================================================
  Widget _buildJournalOfficersCard(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final borderColor = isDark ? Colors.white.withOpacity(0.07) : theme.dividerColor.withOpacity(0.08);

    return Container(
      padding: const EdgeInsets.all(kSpacing),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(kBorderRadius),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Remix.shield_user_line,
                  color: Color(0xFF10B981),
                  size: 19,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('class_journal_officers_title'),
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppHelper.translate('class_journal_officers_desc'),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.onSurface.withOpacity(0.55),
                      ),
                    ),
                  ],
                ),
              ),
              Tooltip(
                message: AppHelper.translate('add_student_officer'),
                child: InkWell(
                  borderRadius: BorderRadius.circular(9),
                  onTap: () => _showPickJournalOfficerModal(context),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: MediaQuery.of(context).size.width < 540 ? 9 : 13,
                      vertical: 8.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Remix.user_add_line, size: 16, color: Colors.white),
                        if (MediaQuery.of(context).size.width >= 540) ...[
                          const SizedBox(width: 5),
                          Text(
                            AppHelper.translate('add_student_officer'),
                            style: const TextStyle(
                              fontSize: 11.5,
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
          ),
          const SizedBox(height: 14),

          // Pencarian & Pilihan Langsung Siswa Kelas untuk Petugas Jurnal
          TextField(
            controller: controller.studentOfficerIdInputController,
            onChanged: (val) => controller.candidateSearchQuery.value = val,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: theme.colorScheme.onSurface,
            ),
            decoration: _cleanBoxInputDecoration(
              context,
              hintText: AppHelper.translate('enter_student_id_or_name_for_officer'),
              prefixIcon: Icon(
                Remix.search_line,
                size: 16,
                color: theme.colorScheme.onSurface.withOpacity(0.5),
              ),
            ),
            onSubmitted: (val) {
              if (controller.addJournalOfficerByCodeOrId(val, context)) {
                controller.candidateSearchQuery.value = '';
              }
            },
          ),
          const SizedBox(height: 10),

          Obx(() {
            final q = controller.candidateSearchQuery.value.trim().toLowerCase();
            final assignedIds = controller.journalOfficers.map((o) => o.userId).toSet();
            final students = controller.availableStudents.where((s) {
              if (q.isEmpty) return true;
              return (s.name ?? '').toLowerCase().contains(q) || (s.regId ?? '').toLowerCase().contains(q) || (s.id ?? '').toLowerCase().contains(q);
            }).toList();

            if (students.isEmpty) {
              return const SizedBox.shrink();
            }

            return Container(
              height: 185,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: borderColor),
              ),
              child: ListView.separated(
                padding: const EdgeInsets.all(8),
                itemCount: students.length,
                separatorBuilder: (_, __) => const SizedBox(height: 4),
                itemBuilder: (_, idx) {
                  final student = students[idx];
                  final sid = student.id ?? '';
                  final bool isAdded = assignedIds.contains(sid);
                  return InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () {
                      if (isAdded) {
                        controller.removeJournalOfficer(sid);
                      } else {
                        controller.addJournalOfficerFromStudent(student);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isAdded ? const Color(0xFF10B981).withOpacity(0.09) : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isAdded ? const Color(0xFF10B981).withOpacity(0.35) : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        children: [
                          ImageWidget(
                            width: 28,
                            height: 28,
                            borderRadius: 7,
                            imageUrl: student.image,
                            initial: AppHelper.getInitials(student.name),
                            bgColor: theme.cardColor,
                            initialFontSize: 10,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              '${student.name ?? "-"}${student.regId != null && student.regId!.isNotEmpty ? " (${student.regId})" : ""}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: isAdded ? FontWeight.w600 : FontWeight.w500,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
                          Icon(
                            isAdded ? Remix.checkbox_circle_fill : Remix.add_circle_line,
                            size: 18,
                            color: isAdded ? const Color(0xFF10B981) : theme.primaryColor,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          }),

          Obx(() {
            final officers = controller.journalOfficers;
            if (officers.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 14),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor.withOpacity(0.6),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: borderColor),
                ),
                child: Center(
                  child: Text(
                    AppHelper.translate('no_journal_officers_assigned'),
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurface.withOpacity(0.5),
                    ),
                  ),
                ),
              );
            }

            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: officers.map((officer) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  decoration: BoxDecoration(
                    color: theme.scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ImageWidget(
                        width: 28,
                        height: 28,
                        borderRadius: 7,
                        imageUrl: officer.userImage,
                        initial: AppHelper.getInitials(officer.userName),
                        bgColor: const Color(0xFF10B981).withOpacity(0.12),
                        initialFontSize: 10,
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            officer.userName,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          Text(
                            '${officer.roleLabel}${officer.userIdNumber != null && officer.userIdNumber!.isNotEmpty ? " • ID: ${officer.userIdNumber}" : ""}',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF10B981),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 8),
                      InkWell(
                        onTap: () => controller.removeJournalOfficer(officer.userId),
                        borderRadius: BorderRadius.circular(6),
                        child: const Padding(
                          padding: EdgeInsets.all(3),
                          child: Icon(
                            Remix.close_circle_line,
                            size: 15,
                            color: Colors.redAccent,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            );
          }),
        ],
      ),
    );
  }

  // ===========================================================================
  // DIALOG TAMBAH / EDIT JABATAN STRUKTUR KELAS DINAMIS (KEY, NAMA, & LEVEL DINAMIS)
  // ===========================================================================
  void _showAddOrEditStructureRoleDialog(
    BuildContext context, {
    int? editIndex,
    ClassroomStructureMember? existingMember,
    String initialRoleTitle = '',
    String initialRoleKey = '',
    int? initialLevel,
    String initialMemberType = 'student',
    bool initialJournalOfficer = false,
  }) {
    final String startType = existingMember?.memberType ?? initialMemberType;
    final String startKey = existingMember != null && existingMember.roleKey.isNotEmpty ? existingMember.roleKey : (initialRoleKey.isNotEmpty ? initialRoleKey : (startType == 'teacher' ? 'homeroom_teacher' : 'captain'));
    final int startLevel = existingMember != null && existingMember.level > 0 ? existingMember.level : (initialLevel ?? ClassroomStructureMember.defaultLevelForKey(startKey, startType));

    final roleTitleCtrl = TextEditingController(
      text: existingMember?.roleTitle ?? initialRoleTitle,
    );
    final searchCtrl = TextEditingController();
    final ValueNotifier<String> memberTypeNotifier = ValueNotifier<String>(startType);
    final ValueNotifier<String> roleKeyNotifier = ValueNotifier<String>(startKey);
    final ValueNotifier<int> levelNotifier = ValueNotifier<int>(startLevel);
    final ValueNotifier<UserModel?> selectedUserNotifier = ValueNotifier<UserModel?>(null);
    final ValueNotifier<bool> isJournalOfficerNotifier = ValueNotifier<bool>(
      existingMember?.isJournalOfficer ?? initialJournalOfficer,
    );
    final ValueNotifier<String> searchQueryNotifier = ValueNotifier<String>('');

    if (existingMember != null) {
      final pool = existingMember.memberType == 'teacher' ? controller.availableTeachers : controller.availableStudents;
      selectedUserNotifier.value =
          pool.firstWhereOrNull((u) => u.id == existingMember.userId) ??
          UserModel(
            id: existingMember.userId,
            name: existingMember.userName,
            image: existingMember.userImage,
            regId: existingMember.userIdNumber,
          );
    }

    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final borderColor = isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFCBD5E1).withOpacity(0.7);

        return Dialog(
          backgroundColor: theme.cardColor,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 740),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              child: ValueListenableBuilder<String>(
                valueListenable: memberTypeNotifier,
                builder: (_, mType, __) {
                  final teacherRoleOptions = [
                    ('homeroom_teacher', AppHelper.translate('homeroom_teacher_role'), 1, Remix.vip_crown_2_line),
                    ('co_homeroom_teacher', AppHelper.translate('co_homeroom_teacher'), 2, Remix.shield_user_line),
                    ('pastoral_advisor', AppHelper.translate('pastoral_advisor'), 3, Remix.heart_pulse_line),
                    ('academic_advisor', AppHelper.translate('academic_advisor'), 4, Remix.graduation_cap_line),
                  ];

                  final studentPositionOptions = [
                    ('captain', AppHelper.translate('captain_role'), 1),
                    ('vice_captain', AppHelper.translate('vice_captain_role'), 2),
                    ('secretary', AppHelper.translate('secretary'), 3),
                    ('treasurer', AppHelper.translate('treasurer'), 4),
                    ('coordinator', AppHelper.translate('coordinator_role'), 5),
                    ('member', AppHelper.translate('student_board'), 6),
                  ];

                  final allPresetTitles = {
                    ...teacherRoleOptions.map((e) => e.$2),
                    ...studentPositionOptions.map((e) => e.$2),
                  };

                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Dialog Header
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: theme.primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Remix.organization_chart,
                              size: 18,
                              color: theme.primaryColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  editIndex != null ? AppHelper.translate('edit_structure_position') : AppHelper.translate('add_structure_position'),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  AppHelper.translate('class_structure_dynamic_desc'),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: theme.hintColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Remix.close_line, size: 18),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Divider(height: 1, color: borderColor),
                      const SizedBox(height: 16),

                      Flexible(
                        child: SingleChildScrollView(
                          physics: const BouncingScrollPhysics(),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 1. Kategori Anggota (Siswa vs Guru)
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildTypeOptionBtn(
                                      context,
                                      label: AppHelper.translate('student_member_type'),
                                      icon: Remix.user_follow_line,
                                      isSelected: mType == 'student',
                                      onTap: () {
                                        memberTypeNotifier.value = 'student';
                                        roleKeyNotifier.value = 'captain';
                                        levelNotifier.value = 1;
                                        selectedUserNotifier.value = null;
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: _buildTypeOptionBtn(
                                      context,
                                      label: AppHelper.translate('teacher_homeroom_type'),
                                      icon: Remix.user_star_line,
                                      isSelected: mType == 'teacher',
                                      onTap: () {
                                        memberTypeNotifier.value = 'teacher';
                                        roleKeyNotifier.value = 'homeroom_teacher';
                                        levelNotifier.value = 1;
                                        selectedUserNotifier.value = null;
                                        isJournalOfficerNotifier.value = false;
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // 2. Pilih Jenis Key Struktur Umum (`captain`, `vice_captain`, `secretary`, `treasurer`, dll.)
                              _buildCleanFieldLabel(
                                context,
                                mType == 'teacher' ? AppHelper.translate('teacher_role_level_label') : AppHelper.translate('structure_position_key_label'),
                                isRequired: true,
                              ),
                              ValueListenableBuilder<String>(
                                valueListenable: roleKeyNotifier,
                                builder: (_, selRoleKey, __) {
                                  if (mType == 'teacher') {
                                    return Wrap(
                                      spacing: 7,
                                      runSpacing: 7,
                                      children: teacherRoleOptions.map((opt) {
                                        final bool isSel = selRoleKey == opt.$1;
                                        return InkWell(
                                          borderRadius: BorderRadius.circular(8),
                                          onTap: () {
                                            roleKeyNotifier.value = opt.$1;
                                            levelNotifier.value = opt.$3;
                                            if (roleTitleCtrl.text.trim().isEmpty || allPresetTitles.contains(roleTitleCtrl.text.trim())) {
                                              roleTitleCtrl.text = opt.$2;
                                            }
                                          },
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 6.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isSel ? theme.primaryColor.withOpacity(0.1) : theme.scaffoldBackgroundColor,
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(
                                                color: isSel ? theme.primaryColor : borderColor,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  opt.$4,
                                                  size: 13,
                                                  color: isSel ? theme.primaryColor : theme.hintColor,
                                                ),
                                                const SizedBox(width: 5),
                                                Text(
                                                  opt.$2,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                                                    color: isSel ? theme.primaryColor : theme.colorScheme.onSurface,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    );
                                  }

                                  return Wrap(
                                    spacing: 7,
                                    runSpacing: 7,
                                    children: studentPositionOptions.map((opt) {
                                      final bool isSel = selRoleKey == opt.$1;
                                      return InkWell(
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: () {
                                          roleKeyNotifier.value = opt.$1;
                                          levelNotifier.value = opt.$3;
                                          if (roleTitleCtrl.text.trim().isEmpty || allPresetTitles.contains(roleTitleCtrl.text.trim())) {
                                            roleTitleCtrl.text = opt.$2;
                                          }
                                        },
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 6.5,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isSel ? theme.primaryColor.withOpacity(0.1) : theme.scaffoldBackgroundColor,
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: isSel ? theme.primaryColor : borderColor,
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                opt.$2,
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
                                                  opt.$1,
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

                              // 3. Nama Jabatan Dinamis + Level Hierarki Dinamis (1..6)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    flex: 7,
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        _buildCleanFieldLabel(
                                          context,
                                          AppHelper.translate('position_role_name_label'),
                                          isRequired: true,
                                        ),
                                        TextField(
                                          controller: roleTitleCtrl,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w500,
                                            color: theme.colorScheme.onSurface,
                                          ),
                                          decoration: _cleanBoxInputDecoration(
                                            context,
                                            hintText: AppHelper.translate('position_role_name_hint'),
                                            prefixIcon: Icon(
                                              Remix.award_line,
                                              size: 16,
                                              color: theme.hintColor,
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
                                        _buildCleanFieldLabel(
                                          context,
                                          AppHelper.translate('hierarchy_level_label'),
                                        ),
                                        ValueListenableBuilder<int>(
                                          valueListenable: levelNotifier,
                                          builder: (_, curLv, __) {
                                            return DropdownButtonFormField<int>(
                                              value: curLv.clamp(1, 6),
                                              isExpanded: true,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w600,
                                                color: theme.colorScheme.onSurface,
                                              ),
                                              decoration: _cleanBoxInputDecoration(
                                                context,
                                                hintText: 'Level',
                                              ),
                                              items: List.generate(
                                                6,
                                                (index) => DropdownMenuItem<int>(
                                                  value: index + 1,
                                                  child: Text(
                                                    'Level ${index + 1}${index == 0 ? " (Top)" : ""}',
                                                  ),
                                                ),
                                              ),
                                              onChanged: (val) {
                                                if (val != null) {
                                                  levelNotifier.value = val;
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
                              const SizedBox(height: 14),

                              // 4. Pencarian Kandidat Siswa / Guru
                              _buildCleanFieldLabel(
                                context,
                                mType == 'teacher' ? AppHelper.translate('select_teacher') : AppHelper.translate('select_student'),
                                isRequired: true,
                              ),
                              TextField(
                                controller: searchCtrl,
                                onChanged: (v) => searchQueryNotifier.value = v,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: theme.colorScheme.onSurface,
                                ),
                                decoration: _cleanBoxInputDecoration(
                                  context,
                                  hintText: mType == 'teacher' ? AppHelper.translate('search_teacher_name') : AppHelper.translate('search_student_name_or_id'),
                                  prefixIcon: Icon(
                                    Remix.search_line,
                                    size: 16,
                                    color: theme.hintColor,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),

                              // 5. Daftar Pilihan Siswa / Guru
                              Container(
                                height: 185,
                                decoration: BoxDecoration(
                                  color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(color: borderColor),
                                ),
                                child: ValueListenableBuilder<String>(
                                  valueListenable: searchQueryNotifier,
                                  builder: (_, query, __) {
                                    final q = query.trim().toLowerCase();
                                    final sourceList = mType == 'teacher' ? controller.availableTeachers : controller.availableStudents;
                                    final filtered = sourceList.where((u) {
                                      if (q.isEmpty) return true;
                                      final n = (u.name ?? '').toLowerCase();
                                      final c = (u.regId ?? '').toLowerCase();
                                      final r = (u.role ?? '').toLowerCase();
                                      final id = (u.id ?? '').toLowerCase();
                                      return n.contains(q) || c.contains(q) || r.contains(q) || id.contains(q);
                                    }).toList();

                                    if (filtered.isEmpty) {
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
                                      valueListenable: selectedUserNotifier,
                                      builder: (_, selectedUser, __) {
                                        return ListView.separated(
                                          padding: const EdgeInsets.all(8),
                                          itemCount: filtered.length,
                                          separatorBuilder: (_, __) => const SizedBox(height: 4),
                                          itemBuilder: (_, i) {
                                            final u = filtered[i];
                                            final isSel = selectedUser?.id == u.id;
                                            return InkWell(
                                              borderRadius: BorderRadius.circular(8),
                                              onTap: () => selectedUserNotifier.value = u,
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(
                                                  horizontal: 11,
                                                  vertical: 8,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isSel ? theme.primaryColor.withOpacity(0.1) : Colors.transparent,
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
                                                      bgColor: theme.cardColor,
                                                      initialFontSize: 10,
                                                    ),
                                                    const SizedBox(width: 9),
                                                    Expanded(
                                                      child: Text(
                                                        u.name ?? '-',
                                                        maxLines: 1,
                                                        overflow: TextOverflow.ellipsis,
                                                        style: TextStyle(
                                                          fontSize: 12.5,
                                                          fontWeight: isSel ? FontWeight.w600 : FontWeight.w500,
                                                          color: theme.colorScheme.onSurface,
                                                        ),
                                                      ),
                                                    ),
                                                    if (mType == 'teacher')
                                                      Container(
                                                        margin: const EdgeInsets.only(right: 6),
                                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                                        decoration: BoxDecoration(
                                                          color: theme.cardColor,
                                                          borderRadius: BorderRadius.circular(5),
                                                          border: Border.all(color: borderColor),
                                                        ),
                                                        child: Text(
                                                          (u.role ?? '').toLowerCase() == 'staff' ? 'Staff' : ((u.role ?? '').toLowerCase() == 'principal' ? 'Principal' : AppHelper.translate('teacher')),
                                                          style: TextStyle(
                                                            fontSize: 10,
                                                            fontWeight: FontWeight.w500,
                                                            color: theme.hintColor,
                                                          ),
                                                        ),
                                                      ),
                                                    if (u.regId != null && u.regId!.isNotEmpty)
                                                      Text(
                                                        u.regId!,
                                                        style: TextStyle(
                                                          fontSize: 11,
                                                          color: theme.hintColor,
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

                              if (mType == 'student') ...[
                                const SizedBox(height: 12),
                                ValueListenableBuilder<bool>(
                                  valueListenable: isJournalOfficerNotifier,
                                  builder: (_, isOfficer, __) {
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(10),
                                      onTap: () => isJournalOfficerNotifier.value = !isOfficer,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 10,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isOfficer ? const Color(0xFF10B981).withOpacity(0.08) : (isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC)),
                                          borderRadius: BorderRadius.circular(10),
                                          border: Border.all(
                                            color: isOfficer ? const Color(0xFF10B981).withOpacity(0.45) : borderColor,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              isOfficer ? Remix.checkbox_circle_fill : Remix.checkbox_blank_circle_line,
                                              size: 17,
                                              color: isOfficer ? const Color(0xFF10B981) : theme.hintColor,
                                            ),
                                            const SizedBox(width: 9),
                                            Expanded(
                                              child: Text(
                                                AppHelper.translate(
                                                  'grant_class_journal_officer_access',
                                                ),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                  color: theme.colorScheme.onSurface,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Divider(height: 1, color: borderColor),
                      const SizedBox(height: 14),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: Text(
                              AppHelper.translate('cancel'),
                              style: const TextStyle(fontSize: 12.5),
                            ),
                          ),
                          const SizedBox(width: 8),
                          DynamicButton(
                            onTap: () {
                              final title = roleTitleCtrl.text.trim();
                              final pickedUser = selectedUserNotifier.value;
                              if (title.isEmpty || pickedUser == null) {
                                AppSnackbar.error(
                                  context,
                                  AppHelper.translate('fill_required_field'),
                                );
                                return;
                              }
                              final String resolvedRoleKey = roleKeyNotifier.value;
                              final int resolvedLevel = levelNotifier.value;
                              if (editIndex != null) {
                                controller.updateStructureRoleAt(
                                  index: editIndex,
                                  roleTitle: title,
                                  roleKey: resolvedRoleKey,
                                  level: resolvedLevel,
                                  memberType: memberTypeNotifier.value,
                                  user: pickedUser,
                                  isJournalOfficer: isJournalOfficerNotifier.value,
                                );
                              } else {
                                controller.addStructureRole(
                                  roleTitle: title,
                                  roleKey: resolvedRoleKey,
                                  level: resolvedLevel,
                                  user: pickedUser,
                                  memberType: memberTypeNotifier.value,
                                  isJournalOfficer: isJournalOfficerNotifier.value,
                                );
                              }
                              Navigator.pop(ctx);
                            },
                            backgroundColor: theme.primaryColor,
                            borderRadius: BorderRadius.circular(9),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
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
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTypeOptionBtn(
    BuildContext context, {
    required String label,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected ? theme.primaryColor.withOpacity(0.1) : theme.scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? theme.primaryColor : theme.dividerColor.withOpacity(0.12),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: isSelected ? theme.primaryColor : theme.hintColor,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected ? theme.primaryColor : theme.colorScheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showPickJournalOfficerModal(BuildContext context) {
    final searchCtrl = TextEditingController();
    final roleLabelCtrl = TextEditingController(
      text: AppHelper.translate('class_journal_officer'),
    );
    final ValueNotifier<String> queryNotifier = ValueNotifier<String>('');

    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final borderColor = isDark ? Colors.white.withOpacity(0.08) : const Color(0xFFCBD5E1).withOpacity(0.7);

        return Dialog(
          backgroundColor: theme.cardColor,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460, maxHeight: 640),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        AppHelper.translate('add_student_officer'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Remix.close_line, size: 18),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: borderColor),
                  const SizedBox(height: 14),

                  _buildCleanFieldLabel(
                    context,
                    AppHelper.translate('officer_custom_label'),
                  ),
                  TextField(
                    controller: roleLabelCtrl,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.onSurface,
                    ),
                    decoration: _cleanBoxInputDecoration(
                      context,
                      hintText: AppHelper.translate('class_journal_officer'),
                    ),
                  ),
                  const SizedBox(height: 14),

                  _buildCleanFieldLabel(
                    context,
                    AppHelper.translate('select_student'),
                  ),
                  TextField(
                    controller: searchCtrl,
                    onChanged: (v) => queryNotifier.value = v,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: theme.colorScheme.onSurface,
                    ),
                    decoration: _cleanBoxInputDecoration(
                      context,
                      hintText: AppHelper.translate('search_student_name_or_id'),
                      prefixIcon: Icon(
                        Remix.search_line,
                        size: 16,
                        color: theme.hintColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? theme.scaffoldBackgroundColor : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(color: borderColor),
                      ),
                      child: ValueListenableBuilder<String>(
                        valueListenable: queryNotifier,
                        builder: (_, qStr, __) {
                          final q = qStr.trim().toLowerCase();
                          final filtered = controller.availableStudents.where((s) {
                            if (q.isEmpty) return true;
                            return (s.name ?? '').toLowerCase().contains(q) || (s.regId ?? '').toLowerCase().contains(q) || (s.id ?? '').toLowerCase().contains(q);
                          }).toList();

                          if (filtered.isEmpty) {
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

                          return Obx(() {
                            final assignedIds = controller.journalOfficers.map((o) => o.userId).toSet();
                            return ListView.separated(
                              padding: const EdgeInsets.all(8),
                              itemCount: filtered.length,
                              separatorBuilder: (_, __) => const SizedBox(height: 4),
                              itemBuilder: (_, idx) {
                                final student = filtered[idx];
                                final isAdded = assignedIds.contains(student.id);
                                return InkWell(
                                  borderRadius: BorderRadius.circular(8),
                                  onTap: () {
                                    if (isAdded) {
                                      controller.removeJournalOfficer(student.id ?? '');
                                    } else {
                                      controller.addJournalOfficerFromStudent(
                                        student,
                                        roleLabel: roleLabelCtrl.text.trim(),
                                      );
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 11,
                                      vertical: 8.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isAdded ? const Color(0xFF10B981).withOpacity(0.1) : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      children: [
                                        ImageWidget(
                                          width: 28,
                                          height: 28,
                                          borderRadius: 7,
                                          imageUrl: student.image,
                                          initial: AppHelper.getInitials(student.name),
                                          bgColor: theme.cardColor,
                                          initialFontSize: 10,
                                        ),
                                        const SizedBox(width: 9),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                student.name ?? '-',
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: theme.colorScheme.onSurface,
                                                ),
                                              ),
                                              if (student.regId != null && student.regId!.isNotEmpty)
                                                Text(
                                                  'ID: ${student.regId}',
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    color: theme.hintColor,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        Icon(
                                          isAdded ? Remix.checkbox_circle_fill : Remix.add_circle_line,
                                          size: 18,
                                          color: isAdded ? const Color(0xFF10B981) : theme.primaryColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            );
                          });
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerRight,
                    child: DynamicButton(
                      onTap: () => Navigator.pop(ctx),
                      backgroundColor: theme.primaryColor,
                      borderRadius: BorderRadius.circular(9),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 10,
                      ),
                      builder: (_) => Text(
                        AppHelper.translate('done'),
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
            ),
          ),
        );
      },
    );
  }

  Widget _buildImageField() => Center(
    child: ImageFieldWidget(
      imageUrl: controller.imageUrl.value,
      fileImage: controller.fileImage.value,
      width: 100,
      height: 100,
      borderRadius: 100,
      onTap: () => AppModal.show(
        context: context,
        builder: (ctx) => ImagePickerSheet(
          cameraTap: () async {
            Navigator.pop(ctx);
            var getImage = await StorageService.getImage(
              source: ImageSource.camera,
              context: context,
            );
            if (getImage == null) return;
            controller.fileImage.value = getImage;
          },
          galleryTap: () async {
            Navigator.pop(ctx);
            var getImage = await StorageService.getImage(
              source: ImageSource.gallery,
              context: context,
            );
            if (getImage == null) return;
            controller.fileImage.value = getImage;
          },
        ),
        alignment: Alignment.bottomCenter,
      ),
    ),
  );

  Widget _buildRunningYearField() => Obx(
    () => FormBuilderDropdown<String>(
      name: 'running_year',
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: '${AppHelper.translate('running_year').toTitleCase()}*',
        hintText: AppHelper.translate('select_running_year').toSentenceCase(),
        prefixIcon: Icon(
          Remix.calendar_line,
          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
        ),
      ),
      items: controller.runningYears.map((year) {
        return DropdownMenuItem<String>(
          value: year,
          child: Text(year, style: AppDecoration.inputTextStyle(context)),
        );
      }).toList(),
      initialValue: controller.selectedRunningYear.value,
      onChanged: (value) {
        controller.selectedRunningYear.value = value;
        controller.loadTeacherAndStudentCandidates();
      },
      validator: FormBuilderValidators.required(
        errorText: AppHelper.translate('required'),
      ),
    ),
  );
}
