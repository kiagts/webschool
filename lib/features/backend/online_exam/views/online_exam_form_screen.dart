import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/material.dart';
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
    // 🔹 Simpan tag agar konsisten saat di-dispose
    _tag = 'exam_form_${widget.examId ?? 'new'}';
    controller = Get.put(
      OnlineExamFormController(context: context, eventId: widget.eventId, examId: widget.examId),
      tag: _tag,
    );
  }

  @override
  void dispose() {
    // 🔹 WAJIB: Hapus instance dari memori saat layar ditutup (Fix Memory Leak)
    Get.delete<OnlineExamFormController>(tag: _tag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // === THEME ADAPTATION VARIABLES ===
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final bool isMobile = !isDesktop;
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;

    // Adaptive colors based on theme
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
          constraints: const BoxConstraints(maxWidth: 1000), // Max Width Wrapper 1000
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
                    padding: EdgeInsets.all(isDesktop ? 32 : 24).copyWith(bottom: MediaQuery.of(context).padding.bottom + 60),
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

                  // Loading Overlay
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
        // 1. BASIC INFO SECTION
        _buildSectionHeader(AppHelper.translate("basic_information"), AppHelper.translate("general_details_online_exam"), Remix.file_text_line, primaryColor, textMain, textSub),
        const SizedBox(height: 24),
        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              flex: 2,
              child: _buildTextField(controller: controller.titleCtrl, label: AppHelper.translate("exam_title"), textSub: textSub, inputBg: inputBg),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              flex: 1,
              child: _buildTextField(controller: controller.codeCtrl, label: AppHelper.translate("exam_code"), hint: 'Optional', textSub: textSub, inputBg: inputBg),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              child: _buildDropdownWrapper(
                label: 'Subject',
                textSub: textSub,
                child: Obx(
                  () => DropdownSearchFieldWidget<String>(
                    hintText: 'Select Subject',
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
                label: 'Category',
                textSub: textSub,
                // 🔹 WAJIB DIBUNGKUS OBX AGAR RELOAD SAAT EDIT EXAM
                child: Obx(
                  () => DropdownSearchFieldWidget<String>(
                    hintText: 'Select Category',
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
        _labelWidget('Supported Platforms', textSub),
        const SizedBox(height: 12),
        _buildPlatformChips(primaryColor, inputBg),

        const SizedBox(height: 32),
        Divider(color: isDark ? Colors.white10 : Colors.grey.shade100, height: 1),
        const SizedBox(height: 32),

        // 2. QUESTIONS CONFIGURATION
        _buildSectionHeader('Questions Configuration', 'Manage and randomize exam questions', Remix.question_answer_line, primaryColor, textMain, textSub),
        const SizedBox(height: 24),
        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              child: _buildTextField(
                controller: controller.numberOfQuestionsController,
                label: 'Questions to Show',
                hint: 'e.g. 10 (Leave empty to show all)',
                isNumeric: true,
                textSub: textSub,
                inputBg: inputBg,
              ),
            ),
            const SizedBox(width: 16, height: 16),
            // 🔹 TAMBAHAN PASSING GRADE INPUT
            Expanded(
              child: _buildTextField(
                controller: controller.passingGradeCtrl,
                label: AppHelper.translate("passing_grade") ?? 'Passing Grade',
                hint: 'e.g. 75',
                isNumeric: true,
                suffixText: "%",
                textSub: textSub,
                inputBg: inputBg,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _labelWidget('Question Pool', textSub),
        const SizedBox(height: 6),
        Container(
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
                        "${controller.examQuestions.length} Questions Added",
                        style: TextStyle(fontSize: 11, color: controller.examQuestions.isEmpty ? Colors.red.shade400 : textSub),
                      ),
                    ],
                  ),
                ),
              ),
              IconButton(
                onPressed: () async {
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
                icon: Icon(Remix.edit_2_line, color: primaryColor, size: 16),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _buildFuturisticToggle(
          title: 'Randomize Questions',
          subtitle: 'Shuffle question order for each student',
          obsValue: controller.isRandomQuestion,
          primaryColor: primaryColor,
          textMain: textMain,
          textSub: textSub,
          inputBg: inputBg,
        ),

        // 🔹 TAMBAHAN TOGGLE STATISTIK & KUNCI JAWABAN
        Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey.shade100, indent: 16, endIndent: 16),
        _buildFuturisticToggle(
          title: 'Tampilkan Statistik & Kunci',
          subtitle: 'Siswa dapat melihat nilai dan kunci jawaban setelah jadwal ujian kelas berakhir',
          obsValue: controller.viewStatisticAfterExamFinish,
          primaryColor: primaryColor,
          textMain: textMain,
          textSub: textSub,
          inputBg: inputBg,
        ),

        const SizedBox(height: 32),
        Divider(color: isDark ? Colors.white10 : Colors.grey.shade100, height: 1),
        const SizedBox(height: 32),

        // 3. SECURITY & TOKENS
        _buildSectionHeader('Security & Tokens', 'Proctoring, cheating prevention, and access', Remix.shield_check_line, primaryColor, textMain, textSub),
        const SizedBox(height: 24),
        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              child: _buildTokenField(controller: controller.startTokenCtrl, label: 'Start Token', primaryColor: primaryColor, textSub: textSub, inputBg: inputBg),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildTokenField(controller: controller.endTokenCtrl, label: AppHelper.translate("end_token"), primaryColor: primaryColor, textSub: textSub, inputBg: inputBg),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildTextField(
                controller: controller.allowedTimeCtrl,
                label: AppHelper.translate("allowed_submit_time"),
                hint: '0 for anytime',
                isNumeric: true,
                suffixText: "Mins",
                textSub: textSub,
                inputBg: inputBg,
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
        _labelWidget('Proctoring & Rules', textSub),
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
                title: 'Kiosk Mode',
                subtitle: 'Lock device to prevent switching apps',
                obsValue: controller.kioskMode,
                primaryColor: primaryColor,
                textMain: textMain,
                textSub: textSub,
                inputBg: inputBg,
              ),
              Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey.shade200, indent: 16, endIndent: 16),
              _buildFuturisticToggle(
                title: 'Anti-Cheating',
                subtitle: AppHelper.translate("detect_suspicious_activities"),
                obsValue: controller.isSuspicionProtectionEnabled,
                expandedInputCtrl: controller.suspiciousTolCtrl,
                expandedInputHint: 'Tolerance (e.g. 5)',
                primaryColor: primaryColor,
                textMain: textMain,
                textSub: textSub,
                inputBg: inputBg,
              ),
              Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey.shade200, indent: 16, endIndent: 16),
              _buildFuturisticToggle(
                title: AppHelper.translate("ai_proctoring"),
                subtitle: AppHelper.translate("face_activity_tracking_camera"),
                obsValue: controller.isAiProctoringEnabled,
                expandedInputCtrl: controller.aiProctoringTolCtrl,
                expandedInputHint: 'Tolerance (e.g. 2)',
                primaryColor: primaryColor,
                textMain: textMain,
                textSub: textSub,
                inputBg: inputBg,
              ),
            ],
          ),
        ),

        const SizedBox(height: 32),
        Divider(color: isDark ? Colors.white10 : Colors.grey.shade100, height: 1),
        const SizedBox(height: 32),

        // 4. SCHEDULING
        _buildSectionHeader('Scheduling & Assignments', AppHelper.translate("dates_durations_targeted_classes"), Remix.calendar_event_line, primaryColor, textMain, textSub),
        const SizedBox(height: 24),
        _buildResponsiveRow(
          isMobile: isMobile,
          children: [
            Expanded(
              child: _buildDatePicker(obsDate: controller.startDate, label: AppHelper.translate("default_start_date"), textSub: textSub, textMain: textMain, inputBg: inputBg),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildDatePicker(obsDate: controller.endDate, label: AppHelper.translate("default_end_date"), textSub: textSub, textMain: textMain, inputBg: inputBg),
            ),
            const SizedBox(width: 16, height: 16),
            Expanded(
              child: _buildTextField(
                controller: controller.durationCtrl,
                label: 'Duration',
                isNumeric: true,
                suffixText: "Mins",
                textSub: textSub,
                inputBg: inputBg,
              ),
            ),
          ],
        ),
        const SizedBox(height: 32),

        _labelWidget(AppHelper.translate("assigned_classes"), textSub),
        const SizedBox(height: 12),
        _buildClassChips(primaryColor, isDark, inputBg, borderColor, textSub),
        const SizedBox(height: 32),

        _labelWidget(AppHelper.translate("class_configuration_overrides"), textSub),
        const SizedBox(height: 12),
        _buildClassConfigList(primaryColor, isDark, inputBg, textMain, textSub),

        const SizedBox(height: 40),

        // --- TOMBOL AKSI BAWAH ---
        Row(
          children: [
            Expanded(
              flex: 1,
              child: SizedBox(
                height: 45,
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    side: BorderSide(color: borderColor),
                  ),
                  child: Text(
                    AppHelper.translate("cancel"),
                    style: TextStyle(color: textSub, fontWeight: FontWeight.w600, fontSize: 12),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              flex: 2,
              child: SizedBox(
                height: 45,
                child: Obx(
                  () => DynamicButton(
                    onTap: () => controller.saveData(),
                    backgroundColor: primaryColor,
                    hoverColor: primaryColor.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(8),
                    isLoading: controller.isSaving.value,
                    builder: (isHovered) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            (widget.examId == null ? 'Save Exam' : 'Update Exam').toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2),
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

  // --- WIDGET HELPER: SECTION HEADER ---
  Widget _buildSectionHeader(String title, String subtitle, IconData icon, Color primaryColor, Color textMain, Color textSub) {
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
              Text(
                title,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: textMain),
              ),
              const SizedBox(height: 2),
              Text(subtitle, style: TextStyle(fontSize: 11, color: textSub)),
            ],
          ),
        ),
      ],
    );
  }

  // --- WIDGET HELPER: Responsive Row ---
  Widget _buildResponsiveRow({required bool isMobile, required List<Widget> children}) {
    if (isMobile) {
      final mobileChildren = children.map((child) {
        if (child is Expanded) return child.child;
        if (child is Flexible) return child.child;
        return child;
      }).toList();
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: mobileChildren);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }

  // --- REUSABLE WIDGETS ---
  Widget _labelWidget(String label, Color textSub) {
    return Text(
      label.toUpperCase(),
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.2),
    );
  }

  Widget _buildTextField({required TextEditingController controller, required String label, String? hint, bool isNumeric = false, String? suffixText, required Color textSub, required Color inputBg}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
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
              hintText: hint ?? 'Enter $label...',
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

  Widget _buildTokenField({required TextEditingController controller, required String label, required Color primaryColor, required Color textSub, required Color inputBg}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 45,
                child: TextFormField(
                  controller: controller,
                  style: TextStyle(letterSpacing: 1.5, fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    hintText: AppHelper.translate("empty_to_autogen"),
                    borderRadius: 8,
                    bgColor: inputBg,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            IconButton(
              onPressed: () => this.controller.generateToken(controller),
              icon: Icon(Remix.refresh_line, size: 18, color: primaryColor),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDatePicker({required Rx<DateTime?> obsDate, required String label, required Color textSub, required Color textMain, required Color inputBg}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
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
                border: Border.all(color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF35384B) : Colors.grey.shade200),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    obsDate.value != null ? DateFormat("dd MMM yyyy HH:mm").format(obsDate.value!) : 'Pick Date',
                    style: TextStyle(fontSize: 13, color: obsDate.value != null ? textMain : textSub, fontWeight: FontWeight.w500),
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

  Widget _buildDropdownWrapper({required String label, required Widget child, required Color textSub}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
        ),
        const SizedBox(height: 6),
        SizedBox(height: 45, child: child),
      ],
    );
  }

  // --- FUTURISTIC TOGGLE WITH INLINE INPUT ---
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
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: textMain),
                ),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(fontSize: 11, color: textSub)),
              ],
            ),
          ),
          if (expandedInputCtrl != null)
            Obx(
              () => AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: obsValue.value ? 100 : 0,
                curve: Curves.easeInOut,
                margin: EdgeInsets.only(right: obsValue.value ? 16 : 0),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  child: SizedBox(
                    width: 100,
                    height: 35,
                    child: TextFormField(
                      controller: expandedInputCtrl,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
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
              activeTrackColor: primaryColor.withOpacity(0.8),
              inactiveThumbColor: textSub.withOpacity(0.5),
              inactiveTrackColor: textSub.withOpacity(0.15),
              onChanged: (val) => obsValue.value = val,
            ),
          ),
        ],
      ),
    );
  }

  // --- MODERN PLATFORM CHIPS ---
  Widget _buildPlatformChips(Color primaryColor, Color inputBg) {
    // 🔹 MENGGUNAKAN KEY LOWERCASE STANDAR
    final platforms = [
      {'key': 'web', 'label': 'Web Browser'},
      {'key': 'android', 'label': AppHelper.translate("android_app") ?? 'Android App'},
      {'key': 'ios', 'label': 'iOS App'},
      {'key': 'windows', 'label': 'Windows App'},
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
                border: Border.all(color: isSelected ? primaryColor : Theme.of(context).dividerColor.withOpacity(0.5)),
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

  // --- MODERN CLASS CHIPS ---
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
                  onTap: () {
                    if (isSelected) {
                      controller.selectedClassIds.remove(classId);
                    } else {
                      controller.selectedClassIds.add(classId);
                    }
                  },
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
                          c['name'],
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

  // --- CLASS CONFIGURATION LIST ---
  Widget _buildClassConfigList(Color primaryColor, bool isDark, Color inputBg, Color textMain, Color textSub) {
    return Obx(() {
      if (controller.selectedClassIds.isEmpty) {
        return Container(
          padding: const EdgeInsets.all(20),
          width: double.infinity,
          decoration: BoxDecoration(color: isDark ? inputBg : const Color(0xFFFAFAFA), borderRadius: BorderRadius.circular(12)),
          child: Center(
            child: Text(AppHelper.translate("select_classes_configure"), style: TextStyle(fontSize: 12, color: textSub)),
          ),
        );
      }

      return Column(
        children: controller.sortedSelectedClassIds.map((classId) {
          final className = controller.availableClasses.firstWhereOrNull((c) => c['id'] == classId)?['name'] ?? 'Class';

          final customSchedule = controller.customClassSchedules[classId];
          final customTeachers = controller.customClassTeachers[classId];
          final customProctors = controller.customClassProctors[classId];
          final customPengawas = controller.customClassPengawas[classId];

          final isCustom = customSchedule != null || (customTeachers != null && customTeachers.isNotEmpty) || (customProctors != null && customProctors.isNotEmpty) || (customPengawas != null && customPengawas.isNotEmpty);

          String subtitleText = customSchedule != null ? "${AppHelper.formatDate(customSchedule.start, format: 'dd MMM HH:mm')} - ${AppHelper.formatDate(customSchedule.end, format: 'dd MMM HH:mm')}" : "Using default schedule";

          List<String> roleTexts = [];
          if (customTeachers != null && customTeachers.isNotEmpty) roleTexts.add("Teacher: ${customTeachers.length}");
          if (customProctors != null && customProctors.isNotEmpty) roleTexts.add("Proctor: ${customProctors.length}");
          if (customPengawas != null && customPengawas.isNotEmpty) roleTexts.add("Pengawas: ${customPengawas.length}");

          String assignedText = roleTexts.isNotEmpty ? roleTexts.join(", ") : "No roles assigned";

          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: isCustom ? primaryColor.withOpacity(0.04) : (isDark ? inputBg : const Color(0xFFFAFAFA)),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: isCustom ? primaryColor.withOpacity(0.2) : Theme.of(context).dividerColor.withOpacity(0.5)),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              onTap: () => _showRolesBottomSheet(context, classId, className, customTeachers, customProctors, customPengawas),
              leading: CircleAvatar(
                radius: 18,
                backgroundColor: isCustom ? primaryColor.withOpacity(0.1) : textSub.withOpacity(0.1),
                child: Icon(Remix.book_read_line, size: 16, color: isCustom ? primaryColor : textSub),
              ),
              title: Text(
                className,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: textMain),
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
                          style: TextStyle(fontSize: 11, color: textSub),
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
                  decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(8)),
                  child: Icon(Remix.settings_4_line, size: 16, color: textSub),
                ),
              ),
            ),
          );
        }).toList(),
      );
    });
  }

  // --- BOTTOM SHEET UNTUK MENAMPILKAN DAFTAR ROLE ---
  void _showRolesBottomSheet(BuildContext context, String classId, String className, List<String>? teachers, List<String>? proctors, List<String>? pengawas) {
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
                        style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w600, letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 4),
                      Text(className, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  IconButton(
                    icon: Icon(Remix.close_circle_fill, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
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
                      style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontStyle: FontStyle.italic),
                    ),
                  ),
                )
              else ...[
                if (teachers != null && teachers.isNotEmpty) _buildRoleGroupList("Teacher", teachers, Remix.user_4_line, Colors.blue),
                if (proctors != null && proctors.isNotEmpty) _buildRoleGroupList("Proctor", proctors, Remix.macbook_line, Colors.orange),
                if (pengawas != null && pengawas.isNotEmpty) _buildRoleGroupList("Pengawas", pengawas, Remix.eye_line, Colors.purple),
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

  // --- DIALOG CONFIG KELAS DENGAN 3 TAB ROLE ---
  void _showConfigDialog(BuildContext context, String classId, String className) {
    ExamTimeWindow schedule = controller.getClassScheduleOrGlobal(classId);
    DateTime tempStart = schedule.start;
    DateTime tempEnd = schedule.end;

    List<String> tempTeachers = List.from(controller.getClassTeachers(classId));
    List<String> tempProctors = List.from(controller.getClassProctors(classId));
    List<String> tempPengawas = List.from(controller.getClassPengawas(classId));

    int activeRoleTab = 0;
    String searchQuery = '';

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final filteredTeachers = controller.teachers.where((t) {
            final name = (t['name'] as String).toLowerCase();
            return name.contains(searchQuery.toLowerCase());
          }).toList();

          return AlertDialog(
            backgroundColor: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            titlePadding: const EdgeInsets.only(left: 24, top: 24, right: 24, bottom: 8),
            contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("configure_class_roles"),
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 4),
                Text(className, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 16)),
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
                      style: TextStyle(fontSize: 10, letterSpacing: 0.8, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildTimeTile("Start", tempStart, () async {
                            final picked = await _pickDateTime(context, tempStart);
                            if (picked != null) setState(() => tempStart = picked);
                          }),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildTimeTile("End", tempEnd, () async {
                            final picked = await _pickDateTime(context, tempEnd);
                            if (picked != null) setState(() => tempEnd = picked);
                          }),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // --- FUTURISTIC TAB SELECTOR ---
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: _buildRoleTab("Guru", 0, activeRoleTab, tempTeachers.length, () => setState(() => activeRoleTab = 0))),
                          Expanded(child: _buildRoleTab("Proktor", 1, activeRoleTab, tempProctors.length, () => setState(() => activeRoleTab = 1))),
                          Expanded(child: _buildRoleTab("Pengawas", 2, activeRoleTab, tempPengawas.length, () => setState(() => activeRoleTab = 2))),
                        ],
                      ),
                    ),

                    const SizedBox(height: 12),
                    SizedBox(
                      height: 45,
                      child: TextField(
                        textAlignVertical: TextAlignVertical.center,
                        decoration: InputDecoration(
                          hintText: 'Search staff...',
                          hintStyle: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                          prefixIcon: Icon(Remix.search_line, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
                          filled: true,
                          fillColor: Theme.of(context).scaffoldBackgroundColor,
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.2)),
                          ),
                        ),
                        style: const TextStyle(fontSize: 13),
                        onChanged: (val) {
                          setState(() {
                            searchQuery = val;
                          });
                        },
                      ),
                    ),
                    const SizedBox(height: 10),

                    // --- LIST PEGAWAI BERDASARKAN TAB ---
                    Container(
                      constraints: const BoxConstraints(maxHeight: 180),
                      decoration: BoxDecoration(
                        color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: filteredTeachers.isEmpty
                          ? Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(controller.teachers.isEmpty ? "No staff found." : "No staff match your search.", style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                            )
                          : ListView.builder(
                              shrinkWrap: true,
                              itemCount: filteredTeachers.length,
                              itemBuilder: (ctx, index) {
                                final teacher = filteredTeachers[index];
                                final teacherId = teacher['id'];

                                List<String> activeList;
                                if (activeRoleTab == 0) {
                                  activeList = tempTeachers;
                                } else if (activeRoleTab == 1) {
                                  activeList = tempProctors;
                                } else {
                                  activeList = tempPengawas;
                                }

                                final isSelected = activeList.contains(teacherId);

                                return CheckboxListTile(
                                  value: isSelected,
                                  activeColor: Theme.of(context).primaryColor.withOpacity(0.8),
                                  checkColor: Colors.white,
                                  visualDensity: VisualDensity.compact,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                                  title: Text(
                                    teacher['name'],
                                    style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w500),
                                  ),
                                  onChanged: (val) {
                                    setState(() {
                                      if (val == true) {
                                        activeList.add(teacherId);
                                      } else {
                                        activeList.remove(teacherId);
                                      }
                                    });
                                  },
                                );
                              },
                            ),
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
                  Navigator.pop(context);
                },
                child: Text(
                  AppHelper.translate("reset_label"),
                  style: TextStyle(color: Theme.of(context).colorScheme.error, fontWeight: FontWeight.w600, fontSize: 13),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  backgroundColor: Theme.of(context).primaryColor,
                  elevation: 0,
                  minimumSize: const Size(100, 40),
                ),
                onPressed: () {
                  controller.updateClassConfig(classId, ExamTimeWindow(start: tempStart, end: tempEnd), tempTeachers, tempProctors, tempPengawas);
                  Navigator.pop(context);
                },
                child: Text(AppHelper.translate("save_config"), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
              ),
            ],
          );
        },
      ),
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
                style: TextStyle(fontSize: 12, fontWeight: isActive ? FontWeight.w700 : FontWeight.w500, color: isActive ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
                  child: Text(
                    count.toString(),
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Theme.of(context).primaryColor),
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
            Text(label, style: TextStyle(fontSize: 10, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
            const SizedBox(height: 2),
            Text(
              AppHelper.formatDate(time, format: 'dd MMM HH:mm'),
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: Theme.of(context).colorScheme.onSurface),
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
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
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
