import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/online_exam_form_controller.dart';
import 'online_exam_question_management_screen.dart';

class OnlineExamFormScreen extends StatefulWidget {
  final String eventId;
  final String? examId;

  const OnlineExamFormScreen({super.key, required this.eventId, this.examId});

  @override
  State<OnlineExamFormScreen> createState() => _OnlineExamFormScreenState();
}

class _OnlineExamFormScreenState extends State<OnlineExamFormScreen> {
  late OnlineExamFormController controller;
  late String _tag;

  @override
  void initState() {
    super.initState();
    _tag = 'exam_form_${widget.examId ?? 'new'}';
    controller = Get.put(
      OnlineExamFormController(context: context, eventId: widget.eventId, examId: widget.examId),
      tag: _tag,
    );
  }

  @override
  void dispose() {
    Get.delete<OnlineExamFormController>(tag: _tag);
    super.dispose();
  }

  // =======================================================================
  // --- DIALOG PENJELASAN MENU (USER-FRIENDLY GUIDE DIALOG) ---
  // =======================================================================
  void _showFeatureHelpDialog({
    required String title,
    required String description,
    IconData icon = Remix.information_line,
    Color? accentColor,
    List<String> tips = const [],
  }) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color color = accentColor ?? Theme.of(context).primaryColor;
    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(ctx).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: color, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            AppHelper.translate("feature_guide_badge").toUpperCase(),
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                              color: color,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: textMain,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                description,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: textSub,
                ),
              ),
              if (tips.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withOpacity(0.04) : color.withOpacity(0.04),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withOpacity(0.15)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: tips
                        .map(
                          (tip) => Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Icon(Remix.checkbox_circle_fill, size: 14, color: color),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    tip,
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.4,
                                      color: textMain.withOpacity(0.85),
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        actions: [
          SizedBox(
            width: double.infinity,
            height: 42,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: color,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                elevation: 0,
              ),
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(
                AppHelper.translate("i_understand_id"),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpIconButton({
    required String title,
    required String description,
    IconData icon = Remix.information_line,
    Color? accentColor,
    List<String> tips = const [],
  }) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color iconColor = accentColor ?? (isDark ? Colors.white54 : Colors.grey.shade500);
    return Tooltip(
      message: title,
      child: InkWell(
        onTap: () => _showFeatureHelpDialog(
          title: title,
          description: description,
          icon: icon,
          accentColor: accentColor,
          tips: tips,
        ),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Icon(
            Remix.question_line,
            size: 15,
            color: iconColor,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;

    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;
    final Color borderColor = isDark ? const Color(0xFF35384B) : Colors.grey.shade200;
    final Color inputBg = isDark ? scaffoldBg : const Color(0xFFF9FAFB);
    final Color accentGlow = primaryColor.withOpacity(isDark ? 0.05 : 0.15);

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        title: Text(
          (widget.examId == null ? AppHelper.translate("create_online_exam") : AppHelper.translate("edit_online_exam")).toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.5),
        ),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Remix.arrow_left_line, size: 22),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [
                if (isDesktop && !isDark) BoxShadow(color: accentGlow, blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
              border: Border.all(color: isDark ? Colors.white10 : borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Stack(
                children: [
                  SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.all(isDesktop ? 32 : 20).copyWith(bottom: MediaQuery.of(context).padding.bottom + 60),
                    child: _buildContent(
                      isMobile: isMobile,
                      isDark: isDark,
                      primaryColor: primaryColor,
                      textMain: textMain,
                      textSub: textSub,
                      borderColor: borderColor,
                      inputBg: inputBg,
                    ),
                  ),
                  Obx(() {
                    if (controller.isLoading.value) {
                      return Container(
                        color: cardBg.withOpacity(0.8),
                        child: const Center(child: CupertinoActivityIndicator()),
                      );
                    }
                    return const SizedBox.shrink();
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent({
    required bool isMobile,
    required bool isDark,
    required Color primaryColor,
    required Color textMain,
    required Color textSub,
    required Color borderColor,
    required Color inputBg,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // =======================================================================
        // 1. BASIC INFO SECTION
        // =======================================================================
        _buildSectionHeader(
          title: AppHelper.translate("basic_information"),
          subtitle: AppHelper.translate("general_details_online_exam"),
          icon: Remix.file_text_line,
          primaryColor: primaryColor,
          textMain: textMain,
          textSub: textSub,
          helpTitle: AppHelper.translate("basic_info_help_title"),
          helpDescription: AppHelper.translate("basic_info_help_desc"),
          helpTips: [
            AppHelper.translate("basic_info_help_tip_1"),
            AppHelper.translate("basic_info_help_tip_2"),
          ],
        ),
        const SizedBox(height: 24),
        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              flex: 2,
              child: _buildTextField(
                controller: controller.titleCtrl,
                label: AppHelper.translate("exam_title"),
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("exam_title_help_desc"),
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              flex: 1,
              child: _buildTextField(
                controller: controller.codeCtrl,
                label: AppHelper.translate("exam_code"),
                hint: AppHelper.translate("optional_hint"),
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("exam_code_help_desc"),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              child: _buildDropdownWrapper(
                label: AppHelper.translate("subject"),
                textSub: textSub,
                helpDescription: AppHelper.translate("subject_help_desc"),
                child: Obx(
                  () => DropdownSearchFieldWidget<String>(
                    hintText: AppHelper.translate("select_subject"),
                    selectedValue: controller.selectedSubject.value,
                    asyncItems: (filter) async => controller.subjects.map((e) => e['name'].toString()).where((name) => name.toLowerCase().contains(filter.toLowerCase())).toList(),
                    itemAsString: (item) => item,
                    compareFn: (i, s) => i == s,
                    onChanged: (val) {
                      final subj = controller.subjects.firstWhere((e) => e['name'] == val, orElse: () => {});
                      if (subj.isNotEmpty) controller.selectedSubject.value = subj['name'];
                    },
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildDropdownWrapper(
                label: AppHelper.translate("category"),
                textSub: textSub,
                helpDescription: AppHelper.translate("category_help_desc"),
                child: Obx(
                  () => DropdownSearchFieldWidget<String>(
                    hintText: AppHelper.translate("select_category"),
                    selectedValue: controller.selectedCategory.value,
                    asyncItems: (filter) async => ['UAS', 'UTS', 'QUIZ', 'TRY_OUT'].where((e) => e.toLowerCase().contains(filter.toLowerCase())).toList(),
                    itemAsString: (item) => item,
                    compareFn: (i, s) => i == s,
                    onChanged: (val) => controller.selectedCategory.value = val,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _labelWidget(
          AppHelper.translate("supported_platforms"),
          textSub,
          helpTitle: AppHelper.translate("supported_platforms"),
          helpDescription: AppHelper.translate("supported_platforms_help_desc"),
        ),
        const SizedBox(height: 12),
        _buildPlatformChips(primaryColor, inputBg),

        const SizedBox(height: 32),
        Divider(color: isDark ? Colors.white10 : Colors.grey.shade100, height: 1),
        const SizedBox(height: 32),

        // =======================================================================
        // 2. QUESTIONS CONFIGURATION
        // =======================================================================
        _buildSectionHeader(
          title: AppHelper.translate("questions_configuration"),
          subtitle: AppHelper.translate("manage_and_randomize_exam_questions"),
          icon: Remix.question_answer_line,
          primaryColor: primaryColor,
          textMain: textMain,
          textSub: textSub,
          helpTitle: AppHelper.translate("questions_config_help_title"),
          helpDescription: AppHelper.translate("questions_config_help_desc"),
          helpTips: [
            AppHelper.translate("questions_config_help_tip_1"),
            AppHelper.translate("questions_config_help_tip_2"),
          ],
        ),
        const SizedBox(height: 24),
        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              child: _buildTextField(
                controller: controller.numberOfQuestionsController,
                label: AppHelper.translate("questions_to_show"),
                hint: AppHelper.translate("questions_to_show_hint"),
                isNumeric: true,
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("questions_to_show_help_desc"),
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildTextField(
                controller: controller.passingGradeCtrl,
                label: AppHelper.translate("passing_grade"),
                hint: AppHelper.translate("passing_grade_hint"),
                isNumeric: true,
                suffixText: "%",
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("passing_grade_help_desc"),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _labelWidget(
          AppHelper.translate("question_pool"),
          textSub,
          helpTitle: AppHelper.translate("question_pool"),
          helpDescription: AppHelper.translate("question_pool_help_desc"),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () async {
            await Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => OnlineExamQuestionManagementScreen(
                  questions: controller.examQuestions,
                  onSave: (updated) => controller.examQuestions.assignAll(updated),
                ),
              ),
            );
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: isDark ? inputBg : const Color(0xFFFAFAFA),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: borderColor.withOpacity(0.5)),
                  ),
                  child: Icon(Remix.stack_line, color: primaryColor, size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Obx(
                    () => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate("manage_pool"),
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: textMain),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppHelper.translate(
                            "questions_added_count",
                            args: [controller.examQuestions.length.toString()],
                          ),
                          style: TextStyle(
                            fontSize: 11,
                            color: controller.examQuestions.isEmpty ? Colors.red.shade400 : textSub,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Icon(Remix.edit_2_line, color: primaryColor, size: 18),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: isDark ? inputBg : const Color(0xFFFAFAFA),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              _buildFuturisticToggle(
                title: AppHelper.translate("randomize_questions_title"),
                subtitle: AppHelper.translate("randomize_questions_subtitle"),
                obsValue: controller.isRandomQuestion,
                primaryColor: primaryColor,
                textMain: textMain,
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("randomize_questions_help_desc"),
              ),
              Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey.shade200, indent: 16, endIndent: 16),
              _buildFuturisticToggle(
                title: AppHelper.translate("show_statistics_and_key_title"),
                subtitle: AppHelper.translate("show_statistics_and_key_subtitle"),
                obsValue: controller.viewStatisticAfterExamFinish,
                primaryColor: primaryColor,
                textMain: textMain,
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("show_statistics_and_key_help_desc"),
              ),
            ],
          ),
        ),

        const SizedBox(height: 32),
        Divider(color: isDark ? Colors.white10 : Colors.grey.shade100, height: 1),
        const SizedBox(height: 32),

        // =======================================================================
        // 3. SECURITY & TOKENS
        // =======================================================================
        _buildSectionHeader(
          title: AppHelper.translate("security_and_tokens"),
          subtitle: AppHelper.translate("proctoring_cheating_prevention_access"),
          icon: Remix.shield_check_line,
          primaryColor: primaryColor,
          textMain: textMain,
          textSub: textSub,
          helpTitle: AppHelper.translate("security_tokens_help_title"),
          helpDescription: AppHelper.translate("security_tokens_help_desc"),
          helpTips: [
            AppHelper.translate("security_tokens_help_tip_1"),
            AppHelper.translate("security_tokens_help_tip_2"),
          ],
        ),
        const SizedBox(height: 24),
        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              child: _buildTokenField(
                controller: controller.startTokenCtrl,
                label: AppHelper.translate("start_token"),
                primaryColor: primaryColor,
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("start_token_help_desc"),
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildTokenField(
                controller: controller.endTokenCtrl,
                label: AppHelper.translate("end_token"),
                primaryColor: primaryColor,
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("end_token_help_desc"),
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildTextField(
                controller: controller.allowedTimeCtrl,
                label: AppHelper.translate("allowed_submit_time"),
                hint: AppHelper.translate("allowed_submit_time_hint"),
                isNumeric: true,
                suffixText: AppHelper.translate("mins_short_label"),
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("allowed_submit_time_help_desc"),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _labelWidget(
          AppHelper.translate("proctoring_and_rules"),
          textSub,
          helpTitle: AppHelper.translate("security_tokens_help_title"),
          helpDescription: AppHelper.translate("security_tokens_help_desc"),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: isDark ? inputBg : const Color(0xFFFAFAFA),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              _buildFuturisticToggle(
                title: AppHelper.translate("kiosk_mode_title"),
                subtitle: AppHelper.translate("kiosk_mode_subtitle"),
                obsValue: controller.kioskMode,
                primaryColor: primaryColor,
                textMain: textMain,
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("kiosk_mode_help_desc"),
              ),
              Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey.shade200, indent: 16, endIndent: 16),
              _buildFuturisticToggle(
                title: AppHelper.translate("disable_screen_capture_title"),
                subtitle: AppHelper.translate("disable_screen_capture_subtitle"),
                obsValue: controller.disableScreenCapture,
                primaryColor: primaryColor,
                textMain: textMain,
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("disable_screen_capture_help_desc"),
              ),
              Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey.shade200, indent: 16, endIndent: 16),
              _buildFuturisticToggle(
                title: AppHelper.translate("face_verification_title"),
                subtitle: AppHelper.translate("face_verification_subtitle"),
                obsValue: controller.needsFaceVerification,
                primaryColor: primaryColor,
                textMain: textMain,
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("face_verification_help_desc"),
              ),
              Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey.shade200, indent: 16, endIndent: 16),
              _buildFuturisticToggle(
                title: AppHelper.translate("anti_cheating_title"),
                subtitle: AppHelper.translate("detect_suspicious_activities"),
                obsValue: controller.isSuspicionProtectionEnabled,
                expandedInputCtrl: controller.suspiciousTolCtrl,
                expandedInputHint: AppHelper.translate("tolerance_hint"),
                primaryColor: primaryColor,
                textMain: textMain,
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("anti_cheating_help_desc"),
              ),
              Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey.shade200, indent: 16, endIndent: 16),
              _buildFuturisticToggle(
                title: AppHelper.translate("ai_proctoring"),
                subtitle: AppHelper.translate("face_activity_tracking_camera"),
                obsValue: controller.isAiProctoringEnabled,
                expandedInputCtrl: controller.aiProctoringTolCtrl,
                expandedInputHint: AppHelper.translate("tolerance_hint"),
                primaryColor: primaryColor,
                textMain: textMain,
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("ai_proctoring_help_desc"),
              ),
            ],
          ),
        ),

        const SizedBox(height: 32),
        Divider(color: isDark ? Colors.white10 : Colors.grey.shade100, height: 1),
        const SizedBox(height: 32),

        // =======================================================================
        // 4. SCHEDULING, GLOBAL STAFF (TEACHER, PROCTOR, PENGAWAS) & CLASSES
        // =======================================================================
        _buildSectionHeader(
          title: AppHelper.translate("scheduling_and_assignments"),
          subtitle: AppHelper.translate("dates_durations_targeted_classes"),
          icon: Remix.calendar_event_line,
          primaryColor: primaryColor,
          textMain: textMain,
          textSub: textSub,
          helpTitle: AppHelper.translate("scheduling_help_title"),
          helpDescription: AppHelper.translate("scheduling_help_desc"),
          helpTips: [
            AppHelper.translate("scheduling_help_tip_1"),
            AppHelper.translate("scheduling_help_tip_2"),
          ],
        ),
        const SizedBox(height: 24),
        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              child: _buildDatePicker(
                obsDate: controller.startDate,
                label: AppHelper.translate("default_start_date"),
                textSub: textSub,
                textMain: textMain,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("default_start_date_help_desc"),
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildDatePicker(
                obsDate: controller.endDate,
                label: AppHelper.translate("default_end_date"),
                textSub: textSub,
                textMain: textMain,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("default_end_date_help_desc"),
              ),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildTextField(
                controller: controller.durationCtrl,
                label: AppHelper.translate("duration"),
                isNumeric: true,
                suffixText: AppHelper.translate("mins_short_label"),
                textSub: textSub,
                inputBg: inputBg,
                helpDescription: AppHelper.translate("duration_help_desc"),
              ),
            ),
          ],
        ),
        const SizedBox(height: 32),

        // --- ASSIGNED CLASSES ---
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: _labelWidget(
                AppHelper.translate("assigned_classes"),
                textSub,
                helpTitle: AppHelper.translate("assigned_classes"),
                helpDescription: AppHelper.translate("assigned_classes_help_desc"),
              ),
            ),
            Obx(() {
              if (controller.availableClasses.isEmpty) return const SizedBox.shrink();
              final bool allSelected = controller.isAllClassesSelected;
              return TextButton.icon(
                onPressed: controller.toggleSelectAllClasses,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  foregroundColor: primaryColor,
                ),
                icon: Icon(
                  allSelected ? Remix.checkbox_indeterminate_line : Remix.checkbox_multiple_line,
                  size: 15,
                ),
                label: Text(
                  allSelected ? AppHelper.translate("clear_all") : AppHelper.translate("select_all"),
                  style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700),
                ),
              );
            }),
          ],
        ),
        const SizedBox(height: 10),
        _buildClassChips(primaryColor, isDark, inputBg, borderColor, textSub),

        const SizedBox(height: 32),

        // --- MENU BARU: PENUGASAN PETUGAS GLOBAL (GURU MAPEL, PROKTOR, PENGAWAS) ---
        _buildGlobalStaffSection(
          isMobile: isMobile,
          isDark: isDark,
          primaryColor: primaryColor,
          textMain: textMain,
          textSub: textSub,
          borderColor: borderColor,
          inputBg: inputBg,
        ),

        const SizedBox(height: 32),

        // --- CLASS CONFIGURATION OVERRIDES ---
        _labelWidget(
          AppHelper.translate("class_configuration_overrides"),
          textSub,
          helpTitle: AppHelper.translate("class_configuration_overrides"),
          helpDescription: AppHelper.translate("class_configuration_overrides_help_desc"),
        ),
        const SizedBox(height: 12),
        _buildClassConfigList(primaryColor, isDark, inputBg, textMain, textSub),

        const SizedBox(height: 40),

        // --- TOMBOL AKSI BAWAH ---
        Row(
          children: [
            Expanded(
              flex: 1,
              child: SizedBox(
                height: 46,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    side: BorderSide(color: borderColor),
                  ),
                  child: Text(
                    AppHelper.translate("cancel"),
                    style: TextStyle(color: textSub, fontWeight: FontWeight.w600, fontSize: 12.5),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 46,
                child: Obx(
                  () => DynamicButton(
                    onTap: () => controller.saveData(),
                    backgroundColor: primaryColor,
                    hoverColor: primaryColor.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(10),
                    isLoading: controller.isSaving.value,
                    builder: (isHovered) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            (widget.examId == null ? AppHelper.translate("save_exam") : AppHelper.translate("update_exam")).toUpperCase(),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.2,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Remix.arrow_right_up_line, color: Colors.white, size: 16),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // =======================================================================
  // --- KOMPONEN PENUGASAN PETUGAS GLOBAL (GURU, PROKTOR, PENGAWAS) ---
  // =======================================================================
  Widget _buildGlobalStaffSection({
    required bool isMobile,
    required bool isDark,
    required Color primaryColor,
    required Color textMain,
    required Color textSub,
    required Color borderColor,
    required Color inputBg,
  }) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 16),
      decoration: BoxDecoration(
        color: isDark ? inputBg.withOpacity(0.6) : primaryColor.withOpacity(0.025),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: primaryColor.withOpacity(isDark ? 0.22 : 0.15)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Remix.team_line, size: 18, color: primaryColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            AppHelper.translate("global_staff_assignment"),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: textMain,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        _buildHelpIconButton(
                          title: AppHelper.translate("global_staff_help_title"),
                          description: AppHelper.translate("global_staff_help_desc"),
                          icon: Remix.team_line,
                          accentColor: primaryColor,
                          tips: [
                            AppHelper.translate("global_teacher_help_desc"),
                            AppHelper.translate("global_proctor_help_desc"),
                            AppHelper.translate("global_pengawas_help_desc"),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppHelper.translate("global_staff_assignment_subtitle"),
                      style: TextStyle(fontSize: 11, color: textSub),
                    ),
                  ],
                ),
              ),
              Obx(() {
                final hasAnyGlobal = controller.globalTeachers.isNotEmpty || controller.globalProctors.isNotEmpty || controller.globalPengawas.isNotEmpty;
                if (!hasAnyGlobal || controller.selectedClassIds.isEmpty) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Tooltip(
                    message: AppHelper.translate("apply_global_to_all_classes"),
                    child: InkWell(
                      onTap: () => controller.syncGlobalStaffToAllSelectedClasses(showFeedback: true),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: primaryColor.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: primaryColor.withOpacity(0.2)),
                        ),
                        child: Icon(Remix.refresh_line, size: 15, color: primaryColor),
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
          const SizedBox(height: 16),
          _buildResponsiveRow(
            isMobile: isMobile,
            children: [
              Expanded(
                child: _buildGlobalRoleCard(
                  roleTabIndex: 0,
                  title: AppHelper.translate("global_teacher_title"),
                  subtitle: AppHelper.translate("global_teacher_subtitle"),
                  helpDescription: AppHelper.translate("global_teacher_help_desc"),
                  icon: Remix.user_star_line,
                  roleColor: const Color(0xFF2563EB),
                  obsIds: controller.globalTeachers,
                  onRemoveId: controller.removeGlobalTeacher,
                  isDark: isDark,
                  textMain: textMain,
                  textSub: textSub,
                  borderColor: borderColor,
                ),
              ),
              const SizedBox(width: 12, height: 12),
              Expanded(
                child: _buildGlobalRoleCard(
                  roleTabIndex: 1,
                  title: AppHelper.translate("global_proctor_title"),
                  subtitle: AppHelper.translate("global_proctor_subtitle"),
                  helpDescription: AppHelper.translate("global_proctor_help_desc"),
                  icon: Remix.macbook_line,
                  roleColor: const Color(0xFFD97706),
                  obsIds: controller.globalProctors,
                  onRemoveId: controller.removeGlobalProctor,
                  isDark: isDark,
                  textMain: textMain,
                  textSub: textSub,
                  borderColor: borderColor,
                ),
              ),
              const SizedBox(width: 12, height: 12),
              Expanded(
                child: _buildGlobalRoleCard(
                  roleTabIndex: 2,
                  title: AppHelper.translate("global_pengawas_title"),
                  subtitle: AppHelper.translate("global_pengawas_subtitle"),
                  helpDescription: AppHelper.translate("global_pengawas_help_desc"),
                  icon: Remix.eye_line,
                  roleColor: const Color(0xFF7C3AED),
                  obsIds: controller.globalPengawas,
                  onRemoveId: controller.removeGlobalPengawas,
                  isDark: isDark,
                  textMain: textMain,
                  textSub: textSub,
                  borderColor: borderColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildGlobalRoleCard({
    required int roleTabIndex,
    required String title,
    required String subtitle,
    required String helpDescription,
    required IconData icon,
    required Color roleColor,
    required RxList<String> obsIds,
    required void Function(String id) onRemoveId,
    required bool isDark,
    required Color textMain,
    required Color textSub,
    required Color borderColor,
  }) {
    return Obx(() {
      final ids = obsIds.toList();
      final bool hasStaff = ids.isNotEmpty;

      return InkWell(
        onTap: () => _showGlobalStaffDialog(context, initialTabIndex: roleTabIndex),
        borderRadius: BorderRadius.circular(12),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: hasStaff ? roleColor.withOpacity(0.4) : borderColor,
              width: 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: roleColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 16, color: roleColor),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: textMain,
                      ),
                    ),
                  ),
                  _buildHelpIconButton(
                    title: title,
                    description: helpDescription,
                    icon: icon,
                    accentColor: roleColor,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: textSub, height: 1.3),
              ),
              const SizedBox(height: 12),
              if (!hasStaff)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withOpacity(0.03) : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: isDark ? Colors.white10 : Colors.grey.shade200,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(Remix.add_circle_line, size: 14, color: roleColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          AppHelper.translate("no_global_staff_selected"),
                          style: TextStyle(
                            fontSize: 10.5,
                            color: textSub,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: ids.map((id) {
                    final name = controller.getTeacherName(id);
                    return Container(
                      padding: const EdgeInsets.only(left: 8, right: 4, top: 4, bottom: 4),
                      decoration: BoxDecoration(
                        color: roleColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: roleColor.withOpacity(0.25)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w500,
                                color: roleColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            onTap: () => onRemoveId(id),
                            borderRadius: BorderRadius.circular(12),
                            child: Icon(Remix.close_circle_fill, size: 14, color: roleColor.withOpacity(0.8)),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppHelper.translate("staff_selected_count", args: [ids.length.toString()]),
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: hasStaff ? roleColor : textSub,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        AppHelper.translate("select_global_staff"),
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: roleColor,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(Remix.arrow_right_s_line, size: 14, color: roleColor),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    });
  }

  // =======================================================================
  // --- DIALOG PILIH PETUGAS GLOBAL (ZERO SETSTATE - VALUE NOTIFIER) ---
  // =======================================================================
  void _showGlobalStaffDialog(BuildContext context, {int initialTabIndex = 0}) {
    final ValueNotifier<int> activeTabNotifier = ValueNotifier<int>(initialTabIndex);
    final ValueNotifier<String> searchNotifier = ValueNotifier<String>('');
    final ValueNotifier<List<String>> tempTeachersNotifier = ValueNotifier<List<String>>(List<String>.from(controller.globalTeachers));
    final ValueNotifier<List<String>> tempProctorsNotifier = ValueNotifier<List<String>>(List<String>.from(controller.globalProctors));
    final ValueNotifier<List<String>> tempPengawasNotifier = ValueNotifier<List<String>>(List<String>.from(controller.globalPengawas));

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: Theme.of(dialogCtx).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          titlePadding: const EdgeInsets.only(left: 24, top: 22, right: 24, bottom: 8),
          contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          title: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate("global_staff_assignment"),
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppHelper.translate("global_staff_assignment_subtitle"),
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(dialogCtx).colorScheme.onSurface.withOpacity(0.55),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              _buildHelpIconButton(
                title: AppHelper.translate("global_staff_help_title"),
                description: AppHelper.translate("global_staff_help_desc"),
                icon: Remix.team_line,
              ),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: ValueListenableBuilder<int>(
              valueListenable: activeTabNotifier,
              builder: (ctx, activeTab, _) {
                return ValueListenableBuilder<List<String>>(
                  valueListenable: tempTeachersNotifier,
                  builder: (ctx, tempTeachers, _) {
                    return ValueListenableBuilder<List<String>>(
                      valueListenable: tempProctorsNotifier,
                      builder: (ctx, tempProctors, _) {
                        return ValueListenableBuilder<List<String>>(
                          valueListenable: tempPengawasNotifier,
                          builder: (ctx, tempPengawas, _) {
                            final ValueNotifier<List<String>> activeListNotifier = activeTab == 0 ? tempTeachersNotifier : (activeTab == 1 ? tempProctorsNotifier : tempPengawasNotifier);
                            final List<String> activeList = activeListNotifier.value;

                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Theme.of(ctx).scaffoldBackgroundColor.withOpacity(0.6),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: _buildRoleTab(
                                          AppHelper.translate("teacher_role_short"),
                                          0,
                                          activeTab,
                                          tempTeachers.length,
                                          () => activeTabNotifier.value = 0,
                                        ),
                                      ),
                                      Expanded(
                                        child: _buildRoleTab(
                                          AppHelper.translate("proctor_role_short"),
                                          1,
                                          activeTab,
                                          tempProctors.length,
                                          () => activeTabNotifier.value = 1,
                                        ),
                                      ),
                                      Expanded(
                                        child: _buildRoleTab(
                                          AppHelper.translate("pengawas_role_short"),
                                          2,
                                          activeTab,
                                          tempPengawas.length,
                                          () => activeTabNotifier.value = 2,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  height: 44,
                                  child: TextField(
                                    textAlignVertical: TextAlignVertical.center,
                                    decoration: InputDecoration(
                                      hintText: AppHelper.translate("search_staff_hint"),
                                      hintStyle: TextStyle(
                                        fontSize: 12,
                                        color: Theme.of(ctx).colorScheme.onSurface.withOpacity(0.4),
                                      ),
                                      prefixIcon: Icon(
                                        Remix.search_line,
                                        size: 16,
                                        color: Theme.of(ctx).colorScheme.onSurface.withOpacity(0.4),
                                      ),
                                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                                      filled: true,
                                      fillColor: Theme.of(ctx).scaffoldBackgroundColor,
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide.none,
                                      ),
                                    ),
                                    style: const TextStyle(fontSize: 13),
                                    onChanged: (val) => searchNotifier.value = val,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ValueListenableBuilder<String>(
                                  valueListenable: searchNotifier,
                                  builder: (ctx, query, _) {
                                    final filteredTeachers = controller.teachers.where((t) {
                                      final name = (t['name'] as String).toLowerCase();
                                      return name.contains(query.toLowerCase());
                                    }).toList();

                                    return Container(
                                      constraints: const BoxConstraints(maxHeight: 240),
                                      decoration: BoxDecoration(
                                        color: Theme.of(ctx).scaffoldBackgroundColor.withOpacity(0.5),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: filteredTeachers.isEmpty
                                          ? Padding(
                                              padding: const EdgeInsets.all(16),
                                              child: Center(
                                                child: Text(
                                                  controller.teachers.isEmpty ? AppHelper.translate("no_staff_found") : AppHelper.translate("no_staff_match_search"),
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    color: Theme.of(ctx).colorScheme.onSurface.withOpacity(0.5),
                                                  ),
                                                ),
                                              ),
                                            )
                                          : ListView.builder(
                                              shrinkWrap: true,
                                              itemCount: filteredTeachers.length,
                                              itemBuilder: (itemCtx, index) {
                                                final teacher = filteredTeachers[index];
                                                final String teacherId = teacher['id'].toString();
                                                final bool isSelected = activeList.contains(teacherId);

                                                return CheckboxListTile(
                                                  value: isSelected,
                                                  activeColor: Theme.of(ctx).primaryColor,
                                                  checkColor: Colors.white,
                                                  visualDensity: VisualDensity.compact,
                                                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                                                  title: Text(
                                                    teacher['name'].toString(),
                                                    style: TextStyle(
                                                      fontSize: 13,
                                                      color: Theme.of(ctx).colorScheme.onSurface,
                                                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                                    ),
                                                  ),
                                                  onChanged: (val) {
                                                    final updated = List<String>.from(activeList);
                                                    if (val == true) {
                                                      if (!updated.contains(teacherId)) updated.add(teacherId);
                                                    } else {
                                                      updated.remove(teacherId);
                                                    }
                                                    activeListNotifier.value = updated;
                                                  },
                                                );
                                              },
                                            ),
                                    );
                                  },
                                ),
                              ],
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
          actionsPadding: const EdgeInsets.all(16),
          actions: [
            TextButton(
              onPressed: () {
                tempTeachersNotifier.value = [];
                tempProctorsNotifier.value = [];
                tempPengawasNotifier.value = [];
              },
              child: Text(
                AppHelper.translate("reset_label"),
                style: TextStyle(
                  color: Theme.of(dialogCtx).colorScheme.error,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text(
                AppHelper.translate("cancel"),
                style: TextStyle(
                  color: Theme.of(dialogCtx).colorScheme.onSurface.withOpacity(0.6),
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                backgroundColor: Theme.of(dialogCtx).primaryColor,
                elevation: 0,
                minimumSize: const Size(110, 40),
              ),
              onPressed: () {
                controller.updateGlobalRoles(
                  newTeachers: tempTeachersNotifier.value,
                  newProctors: tempProctorsNotifier.value,
                  newPengawas: tempPengawasNotifier.value,
                );
                Navigator.of(dialogCtx).pop();
              },
              child: Text(
                AppHelper.translate("save_config"),
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color primaryColor,
    required Color textMain,
    required Color textSub,
    String? helpTitle,
    String? helpDescription,
    List<String> helpTips = const [],
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: primaryColor, size: 20),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      title,
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: textMain),
                    ),
                  ),
                  if (helpDescription != null) ...[
                    const SizedBox(width: 6),
                    _buildHelpIconButton(
                      title: helpTitle ?? title,
                      description: helpDescription,
                      icon: icon,
                      accentColor: primaryColor,
                      tips: helpTips,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 11, color: textSub)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildResponsiveRow({required bool isMobile, required List<Widget> children}) {
    if (isMobile) {
      final mobileChildren = children.map((child) {
        if (child is Expanded) return child.child;
        if (child is Flexible) return child.child;
        return child;
      }).toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: mobileChildren);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }

  Widget _labelWidget(
    String label,
    Color textSub, {
    String? helpTitle,
    String? helpDescription,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            label.toUpperCase(),
            style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: textSub, letterSpacing: 1.0),
          ),
        ),
        if (helpDescription != null) ...[
          const SizedBox(width: 4),
          _buildHelpIconButton(
            title: helpTitle ?? label,
            description: helpDescription,
          ),
        ],
      ],
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    String? hint,
    bool isNumeric = false,
    String? suffixText,
    required Color textSub,
    required Color inputBg,
    String? helpDescription,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                label,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.2),
              ),
            ),
            if (helpDescription != null) ...[
              const SizedBox(width: 4),
              _buildHelpIconButton(
                title: label,
                description: helpDescription,
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 45,
          child: TextFormField(
            controller: controller,
            keyboardType: isNumeric ? TextInputType.number : TextInputType.text,
            style: AppDecoration.inputTextStyle(context),
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: hint ?? AppHelper.translate("enter_field_hint", args: [label]),
              borderRadius: 8,
              bgColor: inputBg,
              suffixIcon: suffixText != null
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      child: Text(
                        suffixText,
                        style: TextStyle(color: textSub, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTokenField({
    required TextEditingController controller,
    required String label,
    required Color primaryColor,
    required Color textSub,
    required Color inputBg,
    String? helpDescription,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                label,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.2),
              ),
            ),
            if (helpDescription != null) ...[
              const SizedBox(width: 4),
              _buildHelpIconButton(
                title: label,
                description: helpDescription,
                icon: Remix.key_2_line,
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 45,
                child: TextFormField(
                  controller: controller,
                  style: TextStyle(
                    letterSpacing: 1.5,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    hintText: AppHelper.translate("empty_to_autogen"),
                    borderRadius: 8,
                    bgColor: inputBg,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: () => this.controller.generateToken(controller),
              icon: Icon(Remix.refresh_line, size: 18, color: primaryColor),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDatePicker({
    required Rx<DateTime?> obsDate,
    required String label,
    required Color textSub,
    required Color textMain,
    required Color inputBg,
    String? helpDescription,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                label,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.2),
              ),
            ),
            if (helpDescription != null) ...[
              const SizedBox(width: 4),
              _buildHelpIconButton(
                title: label,
                description: helpDescription,
                icon: Remix.calendar_event_line,
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () async {
            final date = await _pickDateTime(context, obsDate.value ?? DateTime.now());
            if (date != null) {
              obsDate.value = date;
              controller.onGlobalScheduleChanged();
            }
          },
          borderRadius: BorderRadius.circular(8),
          child: Obx(
            () => Container(
              height: 45,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: inputBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF35384B) : Colors.grey.shade200,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      obsDate.value != null ? DateFormat("dd MMM yyyy HH:mm").format(obsDate.value!) : AppHelper.translate("pick_date"),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: obsDate.value != null ? textMain : textSub,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  Icon(Remix.calendar_event_line, size: 16, color: textSub),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownWrapper({
    required String label,
    required Widget child,
    required Color textSub,
    String? helpDescription,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: Text(
                label,
                style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.2),
              ),
            ),
            if (helpDescription != null) ...[
              const SizedBox(width: 4),
              _buildHelpIconButton(
                title: label,
                description: helpDescription,
              ),
            ],
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(height: 45, child: child),
      ],
    );
  }

  Widget _buildFuturisticToggle({
    required String title,
    required String subtitle,
    required RxBool obsValue,
    TextEditingController? expandedInputCtrl,
    String? expandedInputHint,
    required Color primaryColor,
    required Color textMain,
    required Color textSub,
    required Color inputBg,
    String? helpDescription,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: textMain),
                      ),
                    ),
                    if (helpDescription != null) ...[
                      const SizedBox(width: 4),
                      _buildHelpIconButton(
                        title: title,
                        description: helpDescription,
                        icon: Remix.shield_check_line,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(fontSize: 11, color: textSub)),
              ],
            ),
          ),
          if (expandedInputCtrl != null)
            Obx(
              () => AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                width: obsValue.value ? 105 : 0,
                curve: Curves.easeInOut,
                margin: EdgeInsets.only(right: obsValue.value ? 12 : 0),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  child: SizedBox(
                    width: 105,
                    height: 36,
                    child: TextFormField(
                      controller: expandedInputCtrl,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      decoration: AppDecoration.customInputDecoration(
                        context,
                        hintText: expandedInputHint,
                        borderRadius: 8,
                        bgColor: inputBg,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          Obx(
            () => Switch(
              value: obsValue.value,
              activeColor: Colors.white,
              activeTrackColor: primaryColor.withOpacity(0.85),
              inactiveThumbColor: textSub.withOpacity(0.5),
              inactiveTrackColor: textSub.withOpacity(0.15),
              onChanged: (val) => obsValue.value = val,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlatformChips(Color primaryColor, Color inputBg) {
    final platforms = [
      {'key': 'web', 'label': AppHelper.translate("web_browser")},
      {'key': 'android', 'label': AppHelper.translate("android_app")},
      {'key': 'ios', 'label': AppHelper.translate("ios_app")},
      {'key': 'windows', 'label': AppHelper.translate("windows_app")},
    ];

    return Obx(
      () => Wrap(
        spacing: 10,
        runSpacing: 10,
        children: platforms.map((p) {
          final String key = p['key'] as String;
          final String label = p['label'] as String;

          final isSelected = controller.selectedPlatforms.map((e) => e.toLowerCase()).contains(key);

          return InkWell(
            onTap: () => controller.togglePlatform(key),
            borderRadius: BorderRadius.circular(30),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: isSelected ? primaryColor : inputBg,
                borderRadius: BorderRadius.circular(30),
                border: Border.all(
                  color: isSelected ? primaryColor : Theme.of(context).dividerColor.withOpacity(0.5),
                ),
                boxShadow: isSelected ? [BoxShadow(color: primaryColor.withOpacity(0.25), blurRadius: 8, offset: const Offset(0, 3))] : [],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSelected ? Remix.check_line : Remix.checkbox_blank_circle_line,
                    size: 14,
                    color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildClassChips(Color primaryColor, bool isDark, Color inputBg, Color borderColor, Color textSub) {
    return Obx(
      () => controller.availableClasses.isEmpty
          ? Text(AppHelper.translate("no_classes_select_subject"), style: TextStyle(color: textSub, fontSize: 12))
          : Wrap(
              spacing: 10,
              runSpacing: 10,
              children: controller.availableClasses.map((c) {
                final classId = c['id'] as String;
                final isSelected = controller.selectedClassIds.contains(classId);
                return InkWell(
                  onTap: () => controller.toggleClassSelection(classId),
                  borderRadius: BorderRadius.circular(30),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: isSelected ? primaryColor : (isDark ? inputBg : Colors.white),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: isSelected ? primaryColor : borderColor, width: 1.5),
                      boxShadow: isSelected ? [BoxShadow(color: primaryColor.withOpacity(0.25), blurRadius: 8, offset: const Offset(0, 3))] : [],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isSelected ? Remix.check_line : Remix.add_line,
                          color: isSelected ? Colors.white : textSub,
                          size: 14,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          c['name'].toString(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                            color: isSelected ? Colors.white : textSub,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildClassConfigList(Color primaryColor, bool isDark, Color inputBg, Color textMain, Color textSub) {
    return Obx(() {
      if (controller.selectedClassIds.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(20),
          width: double.infinity,
          decoration: BoxDecoration(
            color: isDark ? inputBg : const Color(0xFFFAFAFA),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(
              AppHelper.translate("select_classes_configure"),
              style: TextStyle(fontSize: 12, color: textSub),
            ),
          ),
        );
      }

      return Column(
        children: controller.sortedSelectedClassIds.map((classId) {
          final className = controller.availableClasses.firstWhereOrNull((c) => c['id'] == classId)?['name']?.toString() ?? AppHelper.translate("unknown_class");

          final customSchedule = controller.customClassSchedules[classId];
          final effectiveTeachers = controller.getClassTeachers(classId);
          final effectiveProctors = controller.getClassProctors(classId);
          final effectivePengawas = controller.getClassPengawas(classId);

          final bool isCustom = customSchedule != null || effectiveTeachers.isNotEmpty || effectiveProctors.isNotEmpty || effectivePengawas.isNotEmpty;

          final defaultStart = controller.startDate.value ?? DateTime.now();
          final defaultEnd = controller.endDate.value ?? DateTime.now();

          final String subtitleText = customSchedule != null
              ? "${AppHelper.formatDate(customSchedule.start, format: 'dd MMM HH:mm')} - ${AppHelper.formatDate(customSchedule.end, format: 'dd MMM HH:mm')}"
              : AppHelper.translate(
                  "using_default_schedule",
                  args: [
                    AppHelper.formatDate(defaultStart, format: 'dd MMM HH:mm'),
                    AppHelper.formatDate(defaultEnd, format: 'dd MMM HH:mm'),
                  ],
                );

          List<String> roleTexts = [];
          if (effectiveTeachers.isNotEmpty) {
            roleTexts.add("${AppHelper.translate("teacher_role_short")}: ${effectiveTeachers.length}");
          }
          if (effectiveProctors.isNotEmpty) {
            roleTexts.add("${AppHelper.translate("proctor_role_short")}: ${effectiveProctors.length}");
          }
          if (effectivePengawas.isNotEmpty) {
            roleTexts.add("${AppHelper.translate("pengawas_role_short")}: ${effectivePengawas.length}");
          }

          final String assignedText = roleTexts.isNotEmpty ? roleTexts.join(" • ") : AppHelper.translate("no_roles_assigned");

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: isCustom ? primaryColor.withOpacity(0.04) : (isDark ? inputBg : const Color(0xFFFAFAFA)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isCustom ? primaryColor.withOpacity(0.22) : Theme.of(context).dividerColor.withOpacity(0.5),
              ),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              onTap: () => _showRolesBottomSheet(
                context,
                classId,
                className,
                effectiveTeachers,
                effectiveProctors,
                effectivePengawas,
              ),
              leading: CircleAvatar(
                radius: 18,
                backgroundColor: isCustom ? primaryColor.withOpacity(0.12) : textSub.withOpacity(0.1),
                child: Icon(Remix.book_read_line, size: 16, color: isCustom ? primaryColor : textSub),
              ),
              title: Text(
                className,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5, color: textMain),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Remix.time_line, size: 12, color: textSub),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(subtitleText, style: TextStyle(fontSize: 11, color: textSub)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Remix.group_line, size: 12, color: textSub),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          assignedText,
                          style: TextStyle(fontSize: 11, color: textSub, fontWeight: FontWeight.w500),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              trailing: InkWell(
                onTap: () => _showConfigDialog(context, classId, className),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(Remix.settings_4_line, size: 16, color: textSub),
                ),
              ),
            ),
          );
        }).toList(),
      );
    });
  }

  void _showRolesBottomSheet(
    BuildContext context,
    String classId,
    String className,
    List<String>? teachers,
    List<String>? proctors,
    List<String>? pengawas,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate("assigned_staff"),
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(className, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  IconButton(
                    icon: Icon(
                      Remix.close_circle_fill,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if ((teachers?.isEmpty ?? true) && (proctors?.isEmpty ?? true) && (pengawas?.isEmpty ?? true))
                Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      AppHelper.translate("no_roles_assigned"),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ),
                )
              else ...[
                if (teachers != null && teachers.isNotEmpty)
                  _buildRoleGroupList(
                    AppHelper.translate("teacher_role_short"),
                    teachers,
                    Remix.user_star_line,
                    Colors.blue,
                  ),
                if (proctors != null && proctors.isNotEmpty)
                  _buildRoleGroupList(
                    AppHelper.translate("proctor_role_short"),
                    proctors,
                    Remix.macbook_line,
                    Colors.orange,
                  ),
                if (pengawas != null && pengawas.isNotEmpty)
                  _buildRoleGroupList(
                    AppHelper.translate("pengawas_role_short"),
                    pengawas,
                    Remix.eye_line,
                    Colors.purple,
                  ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildRoleGroupList(String title, List<String> ids, IconData icon, Color color) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 8),
              Text(
                title,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: color),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...ids.map(
            (id) => Padding(
              padding: const EdgeInsets.only(bottom: 6, left: 22),
              child: Text(
                AppHelper.translate("teacher_name_bullet", args: [controller.getTeacherName(id).toString()]),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // =======================================================================
  // --- DIALOG OVERRIDE PER KELAS (ZERO SETSTATE - VALUE NOTIFIER) ---
  // =======================================================================
  void _showConfigDialog(BuildContext context, String classId, String className) {
    final ExamTimeWindow schedule = controller.getClassScheduleOrGlobal(classId);
    final ValueNotifier<DateTime> tempStartNotifier = ValueNotifier<DateTime>(schedule.start);
    final ValueNotifier<DateTime> tempEndNotifier = ValueNotifier<DateTime>(schedule.end);

    final ValueNotifier<List<String>> tempTeachersNotifier = ValueNotifier<List<String>>(List<String>.from(controller.getClassTeachers(classId)));
    final ValueNotifier<List<String>> tempProctorsNotifier = ValueNotifier<List<String>>(List<String>.from(controller.getClassProctors(classId)));
    final ValueNotifier<List<String>> tempPengawasNotifier = ValueNotifier<List<String>>(List<String>.from(controller.getClassPengawas(classId)));

    final ValueNotifier<int> activeRoleTabNotifier = ValueNotifier<int>(0);
    final ValueNotifier<String> searchQueryNotifier = ValueNotifier<String>('');

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: Theme.of(dialogCtx).cardColor,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          titlePadding: const EdgeInsets.only(left: 24, top: 24, right: 24, bottom: 8),
          contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate("configure_class_roles"),
                style: Theme.of(dialogCtx).textTheme.titleSmall?.copyWith(
                  color: Theme.of(dialogCtx).colorScheme.onSurface.withOpacity(0.5),
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                className,
                style: Theme.of(dialogCtx).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 450,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 12),
                  Text(
                    AppHelper.translate("schedule_override"),
                    style: TextStyle(
                      fontSize: 10,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w700,
                      color: Theme.of(dialogCtx).colorScheme.onSurface.withOpacity(0.4),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: ValueListenableBuilder<DateTime>(
                          valueListenable: tempStartNotifier,
                          builder: (ctx, tempStart, _) {
                            return _buildTimeTile(
                              AppHelper.translate("start_time_label"),
                              tempStart,
                              () async {
                                final picked = await _pickDateTime(dialogCtx, tempStart);
                                if (picked != null) tempStartNotifier.value = picked;
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ValueListenableBuilder<DateTime>(
                          valueListenable: tempEndNotifier,
                          builder: (ctx, tempEnd, _) {
                            return _buildTimeTile(
                              AppHelper.translate("end_time_label"),
                              tempEnd,
                              () async {
                                final picked = await _pickDateTime(dialogCtx, tempEnd);
                                if (picked != null) tempEndNotifier.value = picked;
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  ValueListenableBuilder<int>(
                    valueListenable: activeRoleTabNotifier,
                    builder: (ctx, activeRoleTab, _) {
                      return ValueListenableBuilder<List<String>>(
                        valueListenable: tempTeachersNotifier,
                        builder: (ctx, tempTeachers, _) {
                          return ValueListenableBuilder<List<String>>(
                            valueListenable: tempProctorsNotifier,
                            builder: (ctx, tempProctors, _) {
                              return ValueListenableBuilder<List<String>>(
                                valueListenable: tempPengawasNotifier,
                                builder: (ctx, tempPengawas, _) {
                                  final ValueNotifier<List<String>> activeListNotifier = activeRoleTab == 0 ? tempTeachersNotifier : (activeRoleTab == 1 ? tempProctorsNotifier : tempPengawasNotifier);
                                  final List<String> activeList = activeListNotifier.value;

                                  return Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(4),
                                        decoration: BoxDecoration(
                                          color: Theme.of(ctx).scaffoldBackgroundColor.withOpacity(0.5),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: _buildRoleTab(
                                                AppHelper.translate("teacher_role_short"),
                                                0,
                                                activeRoleTab,
                                                tempTeachers.length,
                                                () => activeRoleTabNotifier.value = 0,
                                              ),
                                            ),
                                            Expanded(
                                              child: _buildRoleTab(
                                                AppHelper.translate("proctor_role_short"),
                                                1,
                                                activeRoleTab,
                                                tempProctors.length,
                                                () => activeRoleTabNotifier.value = 1,
                                              ),
                                            ),
                                            Expanded(
                                              child: _buildRoleTab(
                                                AppHelper.translate("pengawas_role_short"),
                                                2,
                                                activeRoleTab,
                                                tempPengawas.length,
                                                () => activeRoleTabNotifier.value = 2,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      SizedBox(
                                        height: 45,
                                        child: TextField(
                                          textAlignVertical: TextAlignVertical.center,
                                          decoration: InputDecoration(
                                            hintText: AppHelper.translate("search_staff_hint"),
                                            hintStyle: TextStyle(
                                              fontSize: 12,
                                              color: Theme.of(ctx).colorScheme.onSurface.withOpacity(0.4),
                                            ),
                                            prefixIcon: Icon(
                                              Remix.search_line,
                                              size: 16,
                                              color: Theme.of(ctx).colorScheme.onSurface.withOpacity(0.4),
                                            ),
                                            contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                                            filled: true,
                                            fillColor: Theme.of(ctx).scaffoldBackgroundColor,
                                            border: OutlineInputBorder(
                                              borderRadius: BorderRadius.circular(10),
                                              borderSide: BorderSide.none,
                                            ),
                                          ),
                                          style: const TextStyle(fontSize: 13),
                                          onChanged: (val) => searchQueryNotifier.value = val,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      ValueListenableBuilder<String>(
                                        valueListenable: searchQueryNotifier,
                                        builder: (ctx, searchQuery, _) {
                                          final filteredTeachers = controller.teachers.where((t) {
                                            final name = (t['name'] as String).toLowerCase();
                                            return name.contains(searchQuery.toLowerCase());
                                          }).toList();

                                          return Container(
                                            constraints: const BoxConstraints(maxHeight: 180),
                                            decoration: BoxDecoration(
                                              color: Theme.of(ctx).scaffoldBackgroundColor.withOpacity(0.5),
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                            child: filteredTeachers.isEmpty
                                                ? Padding(
                                                    padding: const EdgeInsets.all(16),
                                                    child: Text(
                                                      controller.teachers.isEmpty ? AppHelper.translate("no_staff_found") : AppHelper.translate("no_staff_match_search"),
                                                      style: TextStyle(
                                                        fontSize: 12,
                                                        color: Theme.of(ctx).colorScheme.onSurface.withOpacity(0.5),
                                                      ),
                                                    ),
                                                  )
                                                : ListView.builder(
                                                    shrinkWrap: true,
                                                    itemCount: filteredTeachers.length,
                                                    itemBuilder: (itemCtx, index) {
                                                      final teacher = filteredTeachers[index];
                                                      final String teacherId = teacher['id'].toString();
                                                      final bool isSelected = activeList.contains(teacherId);

                                                      return CheckboxListTile(
                                                        value: isSelected,
                                                        activeColor: Theme.of(ctx).primaryColor.withOpacity(0.85),
                                                        checkColor: Colors.white,
                                                        visualDensity: VisualDensity.compact,
                                                        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                                                        title: Text(
                                                          teacher['name'].toString(),
                                                          style: TextStyle(
                                                            fontSize: 13,
                                                            color: Theme.of(ctx).colorScheme.onSurface,
                                                            fontWeight: FontWeight.w500,
                                                          ),
                                                        ),
                                                        onChanged: (val) {
                                                          final updated = List<String>.from(activeList);
                                                          if (val == true) {
                                                            if (!updated.contains(teacherId)) {
                                                              updated.add(teacherId);
                                                            }
                                                          } else {
                                                            updated.remove(teacherId);
                                                          }
                                                          activeListNotifier.value = updated;
                                                        },
                                                      );
                                                    },
                                                  ),
                                          );
                                        },
                                      ),
                                    ],
                                  );
                                },
                              );
                            },
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          actionsPadding: const EdgeInsets.all(16),
          actions: [
            TextButton(
              onPressed: () {
                controller.removeClassConfig(classId);
                Navigator.pop(dialogCtx);
              },
              child: Text(
                AppHelper.translate("reset_label"),
                style: TextStyle(
                  color: Theme.of(dialogCtx).colorScheme.error,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                backgroundColor: Theme.of(dialogCtx).primaryColor,
                elevation: 0,
                minimumSize: const Size(100, 40),
              ),
              onPressed: () {
                controller.updateClassConfig(
                  classId,
                  ExamTimeWindow(start: tempStartNotifier.value, end: tempEndNotifier.value),
                  tempTeachersNotifier.value,
                  tempProctorsNotifier.value,
                  tempPengawasNotifier.value,
                );
                Navigator.pop(dialogCtx);
              },
              child: Text(
                AppHelper.translate("save_config"),
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: Colors.white),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildRoleTab(String label, int tabIndex, int activeTab, int count, VoidCallback onTap) {
    bool isActive = tabIndex == activeTab;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 38,
        decoration: BoxDecoration(
          color: isActive ? Theme.of(context).cardColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          boxShadow: isActive ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2))] : [],
        ),
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                  color: isActive ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                ),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    count.toString(),
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: Theme.of(context).primaryColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimeTile(String label, DateTime time, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 60,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              AppHelper.formatDate(time, format: 'dd MMM HH:mm'),
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<DateTime?> _pickDateTime(BuildContext context, DateTime initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2010),
      lastDate: DateTime(2100),
      builder: (context, child) => Theme(data: Theme.of(context), child: child!),
    );
    if (date == null) return null;
    if (!context.mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      builder: (context, child) => Theme(data: Theme.of(context), child: child!),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }
}
