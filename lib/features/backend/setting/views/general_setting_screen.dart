// general_setting_screen.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

import '../controllers/general_setting_controller.dart';

class GeneralSettingScreen extends StatefulWidget {
  const GeneralSettingScreen({super.key});

  @override
  State<GeneralSettingScreen> createState() => _GeneralSettingScreenState();
}

class _GeneralSettingScreenState extends State<GeneralSettingScreen> {
  late GeneralSettingController controller;

  // ── Soft Pastel Palette ─────────────────────────────────────────────────
  static const Color _softBlue = Color(0xFF5B8DEF);
  static const Color _softGreen = Color(0xFF10B981);
  static const Color _softPurple = Color(0xFF8B5CF6);
  static const Color _softAmber = Color(0xFFF59E0B);
  static const Color _softRose = Color(0xFFE11D48);
  static const Color _softOrange = Color(0xFFF97316);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _subtleBorder => _isDark ? Colors.white.withOpacity(0.07) : Theme.of(context).dividerColor.withOpacity(0.08);

  @override
  void initState() {
    super.initState();
    controller = Get.put(GeneralSettingController(context: context));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<GeneralSettingController>()) {
        Get.delete<GeneralSettingController>();
      }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, _) => _buildLayout(isDesktop: false),
      desktopBuilder: (context, _) => _buildLayout(isDesktop: true),
    );
  }

  Widget _buildLayout({required bool isDesktop}) {
    final theme = Theme.of(context);
    return Obx(() {
      if (controller.firstLoading.value) {
        return const Center(child: LoadingAnimationWidget());
      }

      final activeTab = controller.activeTab.value;

      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1020),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.all(isDesktop ? 22 : 14),
            child: FormBuilder(
              key: controller.formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── 1. Top Navigation Grouping Bar ───────────────────────
                  _buildTopGroupingBar(theme, isDesktop: isDesktop),
                  const SizedBox(height: 14),

                  // ── 2. Grouped Content (Offstage menjaga state FormBuilder
                  //       tanpa menyisakan ruang kosong seperti IndexedStack) ──
                  Offstage(
                    offstage: activeTab != 'identity',
                    child: _buildIdentityTabContent(isDesktop: isDesktop),
                  ),
                  Offstage(
                    offstage: activeTab != 'point_policy',
                    child: _buildPointPolicyTabContent(isDesktop: isDesktop),
                  ),
                  Offstage(
                    offstage: activeTab != 'contact_social',
                    child: _buildContactAndSocialTabContent(
                      isDesktop: isDesktop,
                    ),
                  ),

                  const SizedBox(height: 16),
                  _buildFooterAction(isDesktop: isDesktop),
                  const SafeArea(top: false, child: SizedBox(height: 12)),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }

  // ===========================================================================
  // 1. TOP GROUPING BAR (MEMUDAHKAN AKSES TANPA SCROLL PANJANG)
  // ===========================================================================
  Widget _buildTopGroupingBar(ThemeData theme, {required bool isDesktop}) {
    final active = controller.activeTab.value;
    final pointEnabled = controller.enableStudentPointSystem.value;

    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _subtleBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                children: [
                  _buildGroupTabButton(
                    id: 'identity',
                    label: AppHelper.translate('setting_tab_identity_academic'),
                    icon: Remix.building_4_line,
                    accentColor: _softBlue,
                    isSelected: active == 'identity',
                  ),
                  const SizedBox(width: 6),
                  _buildGroupTabButton(
                    id: 'point_policy',
                    label: AppHelper.translate('setting_tab_point_discipline'),
                    icon: Remix.medal_2_line,
                    accentColor: _softAmber,
                    isSelected: active == 'point_policy',
                    badgeText: pointEnabled ? AppHelper.translate('active') : AppHelper.translate('off_label'),
                  ),
                  const SizedBox(width: 6),
                  _buildGroupTabButton(
                    id: 'contact_social',
                    label: AppHelper.translate('setting_tab_contact_social'),
                    icon: Remix.contacts_book_line,
                    accentColor: _softGreen,
                    isSelected: active == 'contact_social',
                  ),
                ],
              ),
            ),
          ),
          if (isDesktop) ...[
            const SizedBox(width: 10),
            InkWell(
              onTap: () => _showPointSystemGuideDialog(),
              borderRadius: BorderRadius.circular(9),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                decoration: BoxDecoration(
                  color: _softAmber.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: _softAmber.withOpacity(0.28)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Remix.question_line, size: 14, color: _softAmber),
                    const SizedBox(width: 5),
                    Text(
                      AppHelper.translate('point_system_guide_btn'),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w500,
                        color: _softAmber,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildGroupTabButton({
    required String id,
    required String label,
    required IconData icon,
    required Color accentColor,
    required bool isSelected,
    String? badgeText,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => controller.activeTab.value = id,
      borderRadius: BorderRadius.circular(9),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? accentColor.withOpacity(0.10) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
          border: Border.all(
            color: isSelected ? accentColor.withOpacity(0.32) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 14.5,
              color: isSelected ? accentColor : theme.hintColor,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? accentColor : theme.colorScheme.onSurface.withOpacity(0.75),
              ),
            ),
            if (badgeText != null) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                decoration: BoxDecoration(
                  color: accentColor.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // TAB 0: IDENTITAS & AKADEMIK
  // ===========================================================================
  Widget _buildIdentityTabContent({required bool isDesktop}) {
    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: _buildBrandAndProfileCard(isDesktop: isDesktop),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 5,
            child: _buildAcademicAndPeriodCard(isDesktop: isDesktop),
          ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildBrandAndProfileCard(isDesktop: isDesktop),
        const SizedBox(height: 14),
        _buildAcademicAndPeriodCard(isDesktop: isDesktop),
      ],
    );
  }

  Widget _buildBrandAndProfileCard({required bool isDesktop}) {
    return _SectionCard(
      title: AppHelper.translate('institution_identity_section_title'),
      subtitle: AppHelper.translate('institution_identity_section_subtitle'),
      icon: Remix.building_4_line,
      iconColor: _softBlue,
      isDesktop: isDesktop,
      children: [
        Center(
          child: Wrap(
            spacing: 24,
            runSpacing: 14,
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _buildImageField(
                controller.logoController,
                controller.logoImage,
                label: AppHelper.translate('logo').toTitleCase(),
                isCircular: true,
                size: 80,
                accentColor: _softBlue,
              ),
              _buildImageField(
                controller.textLogoController,
                controller.textLogoImage,
                label: 'Text Logo',
                isCircular: false,
                width: 136,
                height: 64,
                accentColor: _softBlue,
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        _buildTextField(
          name: 'name',
          label: AppHelper.translate('school_name'),
          controller: controller.nameController,
          icon: Remix.school_line,
          iconColor: _softBlue,
          isRequired: true,
        ),
        const SizedBox(height: 14),
        InputDecorator(
          decoration:
              AppDecoration.customInputDecoration(
                context,
                labelText: 'Institution ID',
                prefixIcon: Icon(
                  Remix.qr_code_line,
                  color: _softBlue.withOpacity(0.7),
                  size: 16,
                ),
              ).copyWith(
                filled: true,
                fillColor: Theme.of(context).disabledColor.withOpacity(0.04),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
              ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  controller.institutionIdController.text.isEmpty ? '-' : controller.institutionIdController.text,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w400,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
              ),
              InkWell(
                onTap: () async {
                  if (controller.institutionIdController.text.isNotEmpty) {
                    await Clipboard.setData(
                      ClipboardData(
                        text: controller.institutionIdController.text,
                      ),
                    );
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            AppHelper.translate("institution_id_copied"),
                          ),
                        ),
                      );
                    }
                  }
                },
                borderRadius: BorderRadius.circular(7),
                child: Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: Icon(
                    Remix.file_copy_line,
                    size: 15,
                    color: _softBlue.withOpacity(0.8),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _buildTextField(
          name: 'description',
          label: AppHelper.translate('description'),
          controller: controller.descriptionController,
          icon: Remix.file_text_line,
          iconColor: _softBlue,
          maxLines: 3,
        ),
      ],
    );
  }

  Widget _buildAcademicAndPeriodCard({required bool isDesktop}) {
    final theme = Theme.of(context);
    return _SectionCard(
      title: AppHelper.translate('academic_period_timezone_section_title'),
      subtitle: AppHelper.translate('academic_period_timezone_section_subtitle'),
      icon: Remix.calendar_check_line,
      iconColor: _softPurple,
      isDesktop: isDesktop,
      children: [
        _buildDropdown(
          name: 'type',
          label: AppHelper.translate('institution_type').toTitleCase(),
          icon: Remix.building_line,
          iconColor: _softPurple,
          items: ['school', 'university'],
          initialValue: controller.selectedType.value,
          onChanged: (val) => controller.selectedType.value = val,
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: _buildDropdown(
                name: 'running_year',
                label: AppHelper.translate('running_year').toTitleCase(),
                icon: Remix.calendar_line,
                iconColor: _softPurple,
                items: controller.runningYears,
                initialValue: controller.selectedRunningYear.value,
                onChanged: (val) => controller.selectedRunningYear.value = val,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildDropdown(
                name: 'semester',
                label: AppHelper.translate('semester').toTitleCase(),
                icon: Remix.time_line,
                iconColor: _softPurple,
                items: controller.semestersList,
                initialValue: controller.selectedSemester.value,
                onChanged: (val) => controller.selectedSemester.value = val,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        FormBuilderDropdown<int>(
          name: 'gmt_offset',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w400,
            color: theme.colorScheme.onSurface,
          ),
          decoration:
              AppDecoration.customInputDecoration(
                context,
                labelText: 'Timezone / GMT Offset*',
                prefixIcon: Icon(
                  Remix.global_line,
                  size: 16,
                  color: _softPurple.withOpacity(0.7),
                ),
              ).copyWith(
                filled: true,
                fillColor: theme.scaffoldBackgroundColor.withOpacity(0.5),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
          items: controller.timezoneList.map((tz) {
            return DropdownMenuItem<int>(
              value: tz['offset'] as int,
              child: Text(tz['name'] as String, maxLines: 1),
            );
          }).toList(),
          initialValue: controller.selectedGmtOffset.value,
          onChanged: (val) {
            if (val != null) {
              controller.selectedGmtOffset.value = val;
              final selectedTz = controller.timezoneList.firstWhere(
                (e) => e['offset'] == val,
              );
              controller.selectedTimezoneName.value = selectedTz['name'] as String;
            }
          },
          validator: FormBuilderValidators.required(
            errorText: AppHelper.translate('required'),
          ),
        ),
        const SizedBox(height: 14),
        Divider(height: 1, color: _subtleBorder),
        const SizedBox(height: 6),
        FormBuilderCheckbox(
          name: 'supports_dual_paths',
          title: Text(
            AppHelper.translate('supports_dual_paths').toTitleCase(),
            style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 11.5),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 2.0),
            child: Text(
              AppHelper.translate(
                "enable_if_institution_supports_learning_paths",
              ),
              style: TextStyle(color: theme.hintColor, fontSize: 10.5),
            ),
          ),
          decoration: AppDecoration.customInputDecoration(context),
          initialValue: controller.supportsDualPaths.value,
          onChanged: (val) => controller.supportsDualPaths.value = val ?? false,
          activeColor: _softPurple,
        ),
      ],
    );
  }

  // ===========================================================================
  // TAB 1: SISTEM POIN & DISIPLIN SISWA (USER-FRIENDLY GROUPED + DIALOG PENJELASAN)
  // ===========================================================================
  Widget _buildPointPolicyTabContent({required bool isDesktop}) {
    final theme = Theme.of(context);

    return Obx(() {
      final isEnabled = controller.enableStudentPointSystem.value;
      final calcMode = controller.pointCalculationMode.value;

      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Kartu 1: Saklar Utama & Pilihan Mode Perhitungan Poin ──────
          _SectionCard(
            title: AppHelper.translate('global_student_point_policy_title'),
            subtitle: AppHelper.translate('global_student_point_policy_desc'),
            icon: Remix.medal_2_line,
            iconColor: _softAmber,
            isDesktop: isDesktop,
            // Di mobile hanya tampil icon rata atas dengan teks judul; di desktop tampil icon + label
            headerTrailing: Tooltip(
              message: AppHelper.translate('point_system_guide_btn'),
              child: InkWell(
                onTap: () => _showPointSystemGuideDialog(initialTopic: 'modes'),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: isDesktop ? 9 : 6.5,
                    vertical: isDesktop ? 5 : 6.5,
                  ),
                  decoration: BoxDecoration(
                    color: _softAmber.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: _softAmber.withOpacity(0.28)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Remix.question_line,
                        size: 14,
                        color: _softAmber,
                      ),
                      if (isDesktop) ...[
                        const SizedBox(width: 5),
                        Text(
                          AppHelper.translate('point_system_guide_btn'),
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w500,
                            color: _softAmber,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            children: [
              // Saklar Aktifkan Sistem Poin Siswa
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: isEnabled ? _softAmber.withOpacity(0.06) : theme.scaffoldBackgroundColor.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isEnabled ? _softAmber.withOpacity(0.28) : _subtleBorder,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      isEnabled ? Remix.checkbox_circle_line : Remix.pause_circle_line,
                      size: 16,
                      color: isEnabled ? _softAmber : theme.hintColor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('enable_student_point_system_label'),
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 12,
                              color: theme.colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 1.5),
                          Text(
                            AppHelper.translate('point_where_to_configure_hint'),
                            style: TextStyle(
                              fontSize: 10.5,
                              color: theme.hintColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      height: 24,
                      child: Transform.scale(
                        scale: 0.78,
                        child: Switch(
                          value: isEnabled,
                          activeColor: Colors.white,
                          activeTrackColor: _softAmber,
                          onChanged: (v) => controller.enableStudentPointSystem.value = v,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              if (isEnabled) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        AppHelper.translate('point_calculation_mode_label'),
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                    ),
                    InkWell(
                      onTap: () => _showPointSystemGuideDialog(initialTopic: 'modes'),
                      borderRadius: BorderRadius.circular(6),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Remix.information_line,
                              size: 13,
                              color: _softBlue,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              AppHelper.translate('see_comparison_example_btn'),
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: _softBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // 3 Kartu Pilihan Mode Perhitungan Poin yang Mudah Dipahami
                if (isDesktop)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _buildModeOptionCard(
                          modeKey: 'separate',
                          title: AppHelper.translate('point_mode_separate'),
                          badgeText: AppHelper.translate('point_mode_separate_tag'),
                          description: AppHelper.translate('point_mode_separate_desc'),
                          icon: Remix.git_branch_line,
                          selected: calcMode == 'separate',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildModeOptionCard(
                          modeKey: 'net_offset',
                          title: AppHelper.translate('point_mode_net_offset'),
                          badgeText: AppHelper.translate('point_mode_net_offset_tag'),
                          description: AppHelper.translate('point_mode_net_offset_desc'),
                          icon: Remix.scales_3_line,
                          selected: calcMode == 'net_offset',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildModeOptionCard(
                          modeKey: 'credit_score',
                          title: AppHelper.translate('point_mode_credit_score'),
                          badgeText: AppHelper.translate('point_mode_credit_score_tag'),
                          description: AppHelper.translate('point_mode_credit_score_desc'),
                          icon: Remix.shield_star_line,
                          selected: calcMode == 'credit_score',
                        ),
                      ),
                    ],
                  )
                else
                  Column(
                    children: [
                      _buildModeOptionCard(
                        modeKey: 'separate',
                        title: AppHelper.translate('point_mode_separate'),
                        badgeText: AppHelper.translate('point_mode_separate_tag'),
                        description: AppHelper.translate('point_mode_separate_desc'),
                        icon: Remix.git_branch_line,
                        selected: calcMode == 'separate',
                      ),
                      const SizedBox(height: 8),
                      _buildModeOptionCard(
                        modeKey: 'net_offset',
                        title: AppHelper.translate('point_mode_net_offset'),
                        badgeText: AppHelper.translate('point_mode_net_offset_tag'),
                        description: AppHelper.translate('point_mode_net_offset_desc'),
                        icon: Remix.scales_3_line,
                        selected: calcMode == 'net_offset',
                      ),
                      const SizedBox(height: 8),
                      _buildModeOptionCard(
                        modeKey: 'credit_score',
                        title: AppHelper.translate('point_mode_credit_score'),
                        badgeText: AppHelper.translate('point_mode_credit_score_tag'),
                        description: AppHelper.translate('point_mode_credit_score_desc'),
                        icon: Remix.shield_star_line,
                        selected: calcMode == 'credit_score',
                      ),
                    ],
                  ),

                if (calcMode == 'credit_score') ...[
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 280),
                    child: _buildPointNumberInput(
                      label: AppHelper.translate('initial_credit_score_label'),
                      helperText: AppHelper.translate('initial_credit_score_helper'),
                      ctrl: controller.initialCreditScoreCtrl,
                      color: _softBlue,
                    ),
                  ),
                ],
              ],
            ],
          ),

          if (isEnabled) ...[
            const SizedBox(height: 14),
            if (isDesktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _buildSanctionThresholdsCard(isDesktop: isDesktop),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: _buildRewardThresholdsCard(isDesktop: isDesktop),
                  ),
                ],
              )
            else ...[
              _buildSanctionThresholdsCard(isDesktop: isDesktop),
              const SizedBox(height: 14),
              _buildRewardThresholdsCard(isDesktop: isDesktop),
            ],
          ],
        ],
      );
    });
  }

  Widget _buildModeOptionCard({
    required String modeKey,
    required String title,
    required String badgeText,
    required String description,
    required IconData icon,
    required bool selected,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => controller.pointCalculationMode.value = modeKey,
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: selected ? _softAmber.withOpacity(0.08) : theme.scaffoldBackgroundColor.withOpacity(0.45),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? _softAmber.withOpacity(0.55) : _subtleBorder,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  selected ? Remix.radio_button_line : Remix.checkbox_blank_circle_line,
                  size: 14.5,
                  color: selected ? _softAmber : theme.hintColor,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      color: selected ? _softAmber : theme.colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: selected ? _softAmber.withOpacity(0.14) : theme.dividerColor.withOpacity(0.08),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                badgeText,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w500,
                  color: selected ? _softAmber : theme.hintColor,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              description,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w400,
                color: theme.colorScheme.onSurface.withOpacity(0.72),
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSanctionThresholdsCard({required bool isDesktop}) {
    return _SectionCard(
      title: AppHelper.translate('sanction_negative_thresholds_header'),
      subtitle: AppHelper.translate('sanction_negative_thresholds_subtitle'),
      icon: Remix.error_warning_line,
      iconColor: _softRose,
      isDesktop: isDesktop,
      headerTrailing: Tooltip(
        message: AppHelper.translate('point_system_guide_btn'),
        child: InkWell(
          onTap: () => _showPointSystemGuideDialog(initialTopic: 'thresholds'),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.all(6.5),
            decoration: BoxDecoration(
              color: _softRose.withOpacity(0.09),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _softRose.withOpacity(0.24)),
            ),
            child: const Icon(
              Remix.question_line,
              size: 14,
              color: _softRose,
            ),
          ),
        ),
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: _buildPointNumberInput(
                label: AppHelper.translate('warning_threshold_label'),
                helperText: AppHelper.translate('warning_threshold_helper'),
                ctrl: controller.warningThresholdCtrl,
                color: _softOrange,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildPointNumberInput(
                label: AppHelper.translate('sp1_threshold_label'),
                helperText: AppHelper.translate('sp1_threshold_helper'),
                ctrl: controller.sp1ThresholdCtrl,
                color: _softRose,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _buildPointNumberInput(
                label: AppHelper.translate('sp2_threshold_label'),
                helperText: AppHelper.translate('sp2_threshold_helper'),
                ctrl: controller.sp2ThresholdCtrl,
                color: _softRose,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildPointNumberInput(
                label: AppHelper.translate('sp3_threshold_label'),
                helperText: AppHelper.translate('sp3_threshold_helper'),
                ctrl: controller.sp3ThresholdCtrl,
                color: const Color(0xFF9F1239),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRewardThresholdsCard({required bool isDesktop}) {
    return _SectionCard(
      title: AppHelper.translate('reward_positive_thresholds_header'),
      subtitle: AppHelper.translate('reward_positive_thresholds_subtitle'),
      icon: Remix.award_line,
      iconColor: _softGreen,
      isDesktop: isDesktop,
      headerTrailing: Tooltip(
        message: AppHelper.translate('point_system_guide_btn'),
        child: InkWell(
          onTap: () => _showPointSystemGuideDialog(initialTopic: 'thresholds'),
          borderRadius: BorderRadius.circular(8),
          child: Container(
            padding: const EdgeInsets.all(6.5),
            decoration: BoxDecoration(
              color: _softGreen.withOpacity(0.09),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: _softGreen.withOpacity(0.24)),
            ),
            child: const Icon(
              Remix.question_line,
              size: 14,
              color: _softGreen,
            ),
          ),
        ),
      ),
      children: [
        Row(
          children: [
            Expanded(
              child: _buildPointNumberInput(
                label: AppHelper.translate('reward_tier1_threshold_label'),
                helperText: AppHelper.translate('reward_tier1_threshold_helper'),
                ctrl: controller.rewardTier1ThresholdCtrl,
                color: _softGreen,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildPointNumberInput(
                label: AppHelper.translate('reward_tier2_threshold_label'),
                helperText: AppHelper.translate('reward_tier2_threshold_helper'),
                ctrl: controller.rewardTier2ThresholdCtrl,
                color: const Color(0xFF059669),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: _softGreen.withOpacity(0.06),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _softGreen.withOpacity(0.20)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Remix.sparkling_2_line, size: 14, color: _softGreen),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  AppHelper.translate('reward_positive_sources_note'),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w400,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.75),
                    height: 1.35,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // TAB 2: KONTAK & MEDIA SOSIAL
  // ===========================================================================
  Widget _buildContactAndSocialTabContent({required bool isDesktop}) {
    if (isDesktop) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: _buildContactSection(isDesktop: isDesktop),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 5,
            child: _buildSocialMediaSection(isDesktop: isDesktop),
          ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildContactSection(isDesktop: isDesktop),
        const SizedBox(height: 14),
        _buildSocialMediaSection(isDesktop: isDesktop),
      ],
    );
  }

  Widget _buildContactSection({required bool isDesktop}) {
    return _SectionCard(
      title: AppHelper.translate('contact_information_section_title'),
      subtitle: AppHelper.translate('contact_information_section_subtitle'),
      icon: Remix.contacts_book_line,
      iconColor: _softGreen,
      isDesktop: isDesktop,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildTextField(
                name: 'email',
                label: AppHelper.translate('email'),
                controller: controller.emailController,
                icon: Remix.mail_line,
                iconColor: _softGreen,
                isRequired: true,
                validator: FormBuilderValidators.email(),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _buildTextField(
                name: 'phone',
                label: AppHelper.translate('phone'),
                controller: controller.phoneController,
                icon: Remix.phone_line,
                iconColor: _softGreen,
                isRequired: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _buildTextField(
          name: 'address',
          label: AppHelper.translate('address'),
          controller: controller.addressController,
          icon: Remix.map_pin_line,
          iconColor: _softGreen,
          isRequired: true,
          maxLines: 3,
        ),
      ],
    );
  }

  Widget _buildSocialMediaSection({required bool isDesktop}) {
    return _SectionCard(
      title: AppHelper.translate('social_media_section_title'),
      subtitle: AppHelper.translate('social_media_section_subtitle'),
      icon: Remix.share_circle_line,
      iconColor: _softPurple,
      isDesktop: isDesktop,
      children: [
        _buildTextField(
          name: 'whatsapp_url',
          label: 'WhatsApp URL',
          controller: controller.whatsappUrlController,
          icon: Remix.whatsapp_line,
          iconColor: _softPurple,
          hint: 'https://wa.me/62...',
        ),
        const SizedBox(height: 12),
        _buildTextField(
          name: 'facebook_url',
          label: 'Facebook URL',
          controller: controller.facebookUrlController,
          icon: Remix.facebook_circle_line,
          iconColor: _softPurple,
          hint: 'https://facebook.com/...',
        ),
        const SizedBox(height: 12),
        _buildTextField(
          name: 'instagram_url',
          label: 'Instagram URL',
          controller: controller.instagramUrlController,
          icon: Remix.instagram_line,
          iconColor: _softPurple,
          hint: 'https://instagram.com/...',
        ),
        const SizedBox(height: 12),
        _buildTextField(
          name: 'youtube_url',
          label: 'YouTube URL',
          controller: controller.youtubeUrlController,
          icon: Remix.youtube_line,
          iconColor: _softPurple,
          hint: 'https://youtube.com/...',
        ),
      ],
    );
  }

  // ===========================================================================
  // DIALOG PENJELASAN & SIMULASI SISTEM POIN SISWA (USER-FRIENDLY GUIDE MODAL)
  // ===========================================================================
  void _showPointSystemGuideDialog({String initialTopic = 'modes'}) {
    final topicRx = initialTopic.obs;
    final theme = Theme.of(context);

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return Dialog(
          backgroundColor: theme.cardColor,
          surfaceTintColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600, maxHeight: 640),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header Dialog (Rata Atas)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 14, 12, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: _softAmber.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Remix.book_read_line,
                          size: 16,
                          color: _softAmber,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('point_guide_dialog_title'),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              AppHelper.translate('point_guide_dialog_subtitle'),
                              style: TextStyle(
                                fontSize: 10.5,
                                color: theme.hintColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 28,
                          minHeight: 28,
                        ),
                        icon: const Icon(Remix.close_line, size: 18),
                        onPressed: () => Navigator.pop(dialogCtx),
                      ),
                    ],
                  ),
                ),

                // Tab Pemilih Topik Penjelasan di dalam Dialog
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Obx(() {
                    final curTopic = topicRx.value;
                    return SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildDialogTopicChip(
                            label: AppHelper.translate('point_guide_tab_modes'),
                            selected: curTopic == 'modes',
                            onTap: () => topicRx.value = 'modes',
                          ),
                          const SizedBox(width: 6),
                          _buildDialogTopicChip(
                            label: AppHelper.translate('point_guide_tab_thresholds'),
                            selected: curTopic == 'thresholds',
                            onTap: () => topicRx.value = 'thresholds',
                          ),
                          const SizedBox(width: 6),
                          _buildDialogTopicChip(
                            label: AppHelper.translate('point_guide_tab_locations'),
                            selected: curTopic == 'locations',
                            onTap: () => topicRx.value = 'locations',
                          ),
                        ],
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 10),
                Divider(height: 1, color: _subtleBorder),

                // Isi Penjelasan
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(18),
                    physics: const BouncingScrollPhysics(),
                    child: Obx(() {
                      final curTopic = topicRx.value;
                      if (curTopic == 'thresholds') {
                        return _buildGuideThresholdsContent(theme);
                      } else if (curTopic == 'locations') {
                        return _buildGuideLocationsContent(theme);
                      }
                      return _buildGuideModesContent(theme);
                    }),
                  ),
                ),

                Divider(height: 1, color: _subtleBorder),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      height: 34,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _softBlue,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        onPressed: () => Navigator.pop(dialogCtx),
                        child: Text(
                          AppHelper.translate('understand_close_btn'),
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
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
  }

  Widget _buildDialogTopicChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5.5),
        decoration: BoxDecoration(
          color: selected ? _softBlue.withOpacity(0.11) : theme.scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: selected ? _softBlue.withOpacity(0.45) : _subtleBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? _softBlue : theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }

  Widget _buildGuideModesContent(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: _softBlue.withOpacity(0.06),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: _softBlue.withOpacity(0.20)),
          ),
          child: Text(
            AppHelper.translate('point_guide_case_scenario_intro'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: theme.colorScheme.onSurface,
              height: 1.35,
            ),
          ),
        ),
        const SizedBox(height: 10),
        _buildGuideCardItem(
          title: AppHelper.translate('point_mode_separate'),
          badge: AppHelper.translate('point_mode_separate_tag'),
          color: _softAmber,
          description: AppHelper.translate('point_mode_separate_desc'),
          example: AppHelper.translate('point_guide_separate_example'),
        ),
        const SizedBox(height: 8),
        _buildGuideCardItem(
          title: AppHelper.translate('point_mode_net_offset'),
          badge: AppHelper.translate('point_mode_net_offset_tag'),
          color: _softGreen,
          description: AppHelper.translate('point_mode_net_offset_desc'),
          example: AppHelper.translate('point_guide_net_offset_example'),
        ),
        const SizedBox(height: 8),
        _buildGuideCardItem(
          title: AppHelper.translate('point_mode_credit_score'),
          badge: AppHelper.translate('point_mode_credit_score_tag'),
          color: _softBlue,
          description: AppHelper.translate('point_mode_credit_score_desc'),
          example: AppHelper.translate('point_guide_credit_score_example'),
        ),
      ],
    );
  }

  Widget _buildGuideThresholdsContent(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildGuideCardItem(
          title: AppHelper.translate('sanction_negative_thresholds_header'),
          badge: AppHelper.translate('negative_point_label'),
          color: _softRose,
          description: AppHelper.translate('point_guide_sanction_thresholds_desc'),
          example: AppHelper.translate('point_guide_sanction_thresholds_example'),
        ),
        const SizedBox(height: 10),
        _buildGuideCardItem(
          title: AppHelper.translate('reward_positive_thresholds_header'),
          badge: AppHelper.translate('positive_point_label'),
          color: _softGreen,
          description: AppHelper.translate('point_guide_reward_thresholds_desc'),
          example: AppHelper.translate('point_guide_reward_thresholds_example'),
        ),
      ],
    );
  }

  Widget _buildGuideLocationsContent(ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildGuideCardItem(
          title: AppHelper.translate('point_guide_loc_general_title'),
          badge: AppHelper.translate('setting_tab_point_discipline'),
          color: _softAmber,
          description: AppHelper.translate('point_guide_loc_general_desc'),
          example: AppHelper.translate('point_guide_loc_general_example'),
        ),
        const SizedBox(height: 8),
        _buildGuideCardItem(
          title: AppHelper.translate('point_guide_loc_daily_title'),
          badge: AppHelper.translate('daily_attendance'),
          color: _softBlue,
          description: AppHelper.translate('point_guide_loc_daily_desc'),
          example: AppHelper.translate('point_guide_loc_daily_example'),
        ),
        const SizedBox(height: 8),
        _buildGuideCardItem(
          title: AppHelper.translate('point_guide_loc_custom_title'),
          badge: AppHelper.translate('custom_attendance'),
          color: _softPurple,
          description: AppHelper.translate('point_guide_loc_custom_desc'),
          example: AppHelper.translate('point_guide_loc_custom_example'),
        ),
      ],
    );
  }

  Widget _buildGuideCardItem({
    required String title,
    required String badge,
    required Color color,
    required String description,
    required String example,
  }) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _subtleBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            description,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w400,
              color: theme.colorScheme.onSurface.withOpacity(0.78),
              height: 1.35,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            decoration: BoxDecoration(
              color: color.withOpacity(0.06),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              example,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w500,
                color: color,
                height: 1.35,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // SHARED FORM INPUT WIDGETS (CLEAN & PROPORTIONAL)
  // ===========================================================================
  Widget _buildPointNumberInput({
    required String label,
    String? helperText,
    required TextEditingController ctrl,
    required Color color,
  }) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: theme.colorScheme.onSurface.withOpacity(0.85),
          ),
        ),
        if (helperText != null && helperText.isNotEmpty) ...[
          const SizedBox(height: 1.5),
          Text(
            helperText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w400,
              color: theme.hintColor,
            ),
          ),
        ],
        const SizedBox(height: 4),
        SizedBox(
          height: 34,
          child: TextField(
            controller: ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: theme.scaffoldBackgroundColor.withOpacity(0.5),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 9,
                vertical: 7,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(7),
                borderSide: BorderSide(color: _subtleBorder),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(7),
                borderSide: BorderSide(color: _subtleBorder),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(7),
                borderSide: BorderSide(color: color.withOpacity(0.45)),
              ),
              suffixIcon: Padding(
                padding: const EdgeInsets.all(7.0),
                child: Text(
                  AppHelper.translate('points_short'),
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
              suffixIconConstraints: const BoxConstraints(
                minWidth: 0,
                minHeight: 0,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFooterAction({required bool isDesktop}) {
    return Align(
      alignment: isDesktop ? Alignment.centerRight : Alignment.center,
      child: SizedBox(
        width: isDesktop ? null : double.infinity,
        child: Obx(
          () => DynamicButton(
            isLoading: controller.isSaving.value,
            onTap: () => controller.save(context: context),
            borderRadius: BorderRadius.circular(10),
            builder: (_) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                AppHelper.translate('save').toTitleCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w500,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTextField({
    required String name,
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required Color iconColor,
    bool isRequired = false,
    String? hint,
    int maxLines = 1,
    String? Function(String?)? validator,
    bool enabled = true,
  }) {
    final theme = Theme.of(context);
    return FormBuilderTextField(
      name: name,
      controller: controller,
      maxLines: maxLines,
      enabled: enabled,
      decoration:
          AppDecoration.customInputDecoration(
            context,
            labelText: isRequired ? '$label*' : label,
            hintText: hint ?? label,
            prefixIcon: Icon(icon, color: iconColor.withOpacity(0.7), size: 16),
          ).copyWith(
            filled: true,
            fillColor: enabled ? theme.scaffoldBackgroundColor.withOpacity(0.5) : theme.disabledColor.withOpacity(0.05),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
          ),
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w400,
        color: theme.colorScheme.onSurface,
      ),
      validator: isRequired
          ? FormBuilderValidators.compose([
              FormBuilderValidators.required(
                errorText: AppHelper.translate('required'),
              ),
              if (validator != null) validator,
            ])
          : validator,
    );
  }

  Widget _buildDropdown({
    required String name,
    required String label,
    required IconData icon,
    required Color iconColor,
    required List<String> items,
    required String? initialValue,
    required Function(String?) onChanged,
  }) {
    return FormBuilderDropdown<String>(
      name: name,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w400,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      decoration:
          AppDecoration.customInputDecoration(
            context,
            labelText: '$label*',
            prefixIcon: Icon(icon, size: 16, color: iconColor.withOpacity(0.7)),
          ).copyWith(
            filled: true,
            fillColor: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 10,
            ),
          ),
      items: items.map((item) {
        return DropdownMenuItem<String>(
          value: item,
          child: Text(AppHelper.translate(item).toTitleCase()),
        );
      }).toList(),
      initialValue: initialValue,
      onChanged: onChanged,
      validator: FormBuilderValidators.required(
        errorText: AppHelper.translate('required'),
      ),
    );
  }

  Widget _buildImageField(
    TextEditingController urlController,
    Rx<XFile?> fileImage, {
    required String label,
    required Color accentColor,
    bool isCircular = true,
    double? size,
    double? width,
    double? height,
  }) {
    final actWidth = size ?? width ?? 80;
    final actHeight = size ?? height ?? 80;

    return Column(
      children: [
        Stack(
          alignment: Alignment.bottomRight,
          children: [
            Container(
              decoration: BoxDecoration(
                shape: isCircular ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: isCircular ? null : BorderRadius.circular(10),
                border: Border.all(
                  color: accentColor.withOpacity(0.18),
                  width: 1.8,
                ),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(isCircular ? actWidth : 9),
                child: ImageFieldWidget(
                  imageUrl: urlController.text,
                  fileImage: fileImage.value,
                  width: actWidth,
                  height: actHeight,
                  borderRadius: isCircular ? actWidth : 9,
                  onTap: () => _showImagePicker(context, fileImage),
                ),
              ),
            ),
            Positioned(
              bottom: 0,
              right: 0,
              child: InkWell(
                onTap: () => _showImagePicker(context, fileImage),
                child: Container(
                  padding: const EdgeInsets.all(5.5),
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Theme.of(context).cardColor,
                      width: 1.5,
                    ),
                  ),
                  child: const Icon(
                    Remix.camera_line,
                    color: Colors.white,
                    size: 11,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        Text(
          label,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            color: Theme.of(context).disabledColor,
          ),
        ),
      ],
    );
  }

  void _showImagePicker(BuildContext ctx, Rx<XFile?> fileImage) {
    AppModal.show(
      context: ctx,
      builder: (ctx) => ImagePickerSheet(
        cameraTap: () async {
          Navigator.pop(ctx);
          final img = await StorageService.getImage(
            source: ImageSource.camera,
            context: context,
            disableCrop: true,
          );
          if (img != null) fileImage.value = img;
        },
        galleryTap: () async {
          Navigator.pop(ctx);
          final img = await StorageService.getImage(
            source: ImageSource.gallery,
            context: context,
            disableCrop: true,
          );
          if (img != null) fileImage.value = img;
        },
      ),
      alignment: Alignment.bottomCenter,
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color iconColor;
  final List<Widget> children;
  final bool isDesktop;
  final Widget? headerTrailing;

  const _SectionCard({
    required this.title,
    this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.children,
    required this.isDesktop,
    this.headerTrailing,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final double hPad = isDesktop ? 18 : 14;
    final double vPad = isDesktop ? 13 : 11;

    return Container(
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withOpacity(0.07)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(hPad, vPad, hPad, vPad - 1),
            child: Row(
              // Rata atas (CrossAxisAlignment.start) agar tombol aksi/panduan sejajar dengan baris judul
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.09),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: iconColor, size: 15),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurface,
                        ),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 1.5),
                        Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w400,
                            color: theme.hintColor,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (headerTrailing != null) ...[
                  const SizedBox(width: 8),
                  headerTrailing!,
                ],
              ],
            ),
          ),
          Divider(height: 1, color: theme.dividerColor.withOpacity(0.06)),
          Padding(
            padding: EdgeInsets.all(hPad),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }
}
