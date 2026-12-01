// study_program_form_screen.dart
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/features/backend/study_program/controllers/study_program_form_controller.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/subject_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/teacher_select_bottom_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

class StudyProgramFormScreen extends StatefulWidget {
  final String? studyProgramId;
  const StudyProgramFormScreen({super.key, this.studyProgramId});

  @override
  State<StudyProgramFormScreen> createState() => _StudyProgramFormScreenState();
}

class _StudyProgramFormScreenState extends State<StudyProgramFormScreen> with SingleTickerProviderStateMixin {
  StudyProgramFormController get controller => Get.put(StudyProgramFormController(spId: widget.studyProgramId));

  late Worker _aiWorker;
  late AnimationController _holoAnimController;
  bool _isDialogShowing = false;

  // Interactive 3D Holo-Preview Card rotation
  double _cardRotX = 0.08;
  double _cardRotY = -0.12;

  @override
  void initState() {
    super.initState();
    _holoAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();

    _aiWorker = ever(controller.isGeneratingAi, (bool isGenerating) {
      if (isGenerating) {
        _isDialogShowing = true;
        showDialog(
          context: context,
          barrierDismissible: false,
          useRootNavigator: true,
          useSafeArea: false,
          barrierColor: Colors.transparent,
          builder: (context) => WillPopScope(
            onWillPop: () async => false,
            child: Material(
              type: MaterialType.transparency,
              child: _AiThinkingOverlay(
                language: controller.selectedAiLanguage.value,
              ),
            ),
          ),
        ).then((_) {
          _isDialogShowing = false;
        });
      } else {
        if (_isDialogShowing && mounted) {
          Navigator.of(context, rootNavigator: true).pop();
          _isDialogShowing = false;
        }
      }
    });
  }

  @override
  void dispose() {
    _aiWorker.dispose();
    _holoAnimController.dispose();
    Get.delete<StudyProgramFormController>();
    super.dispose();
  }

  Widget _futuristicInputField(
    String title,
    TextEditingController ctrl, {
    TextInputType? type,
    int maxLines = 1,
    String? Function(String?)? validator,
    String? hint,
    required bool isDark,
    required Color textSub,
    required Color inputBg,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: textSub,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: maxLines == 1 ? 46 : null,
          child: TextFormField(
            controller: ctrl,
            keyboardType: type,
            maxLines: maxLines,
            style: AppDecoration.inputTextStyle(context),
            validator: validator ?? (value) => (value == null || value.trim().isEmpty) ? AppHelper.translate('required') : null,
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: hint ?? '${AppHelper.translate('enter')} $title...',
              borderRadius: 10,
              bgColor: inputBg,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;

    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;
    final Color borderColor = isDark ? const Color(0xFF35384B) : Colors.grey.shade200;
    final Color inputBg = isDark ? scaffoldBg : const Color(0xFFF9FAFB);
    final Color accentGlow = primaryColor.withOpacity(isDark ? 0.08 : 0.14);

    Widget bodyContent() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. LIVE INTERACTIVE 3D HOLO-PREVIEW CARD (CANVAS 3D + MATRIX4)
          _buildLive3DHoloPreviewCard(isDark, primaryColor, textMain, textSub),
          const SizedBox(height: 24),

          // 2. ONE-CLICK AI CO-PILOT & SYLLABUS SECTION
          _buildAiAndSyllabusCard(
            isDark,
            primaryColor,
            cardBg,
            textMain,
            textSub,
            borderColor,
            inputBg,
          ),
          const SizedBox(height: 20),

          // 3. PROGRAM IDENTITY & COVER CARD
          _buildSectionContainer(
            isDark: isDark,
            borderColor: borderColor,
            inputBg: inputBg,
            icon: Remix.book_read_line,
            title: AppHelper.translate('study_program_details'),
            subtitle: AppHelper.translate('study_program_desc'),
            primaryColor: primaryColor,
            textMain: textMain,
            textSub: textSub,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    _buildImageField(controller),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _futuristicInputField(
                        AppHelper.translate('title'),
                        controller.titleController,
                        isDark: isDark,
                        textSub: textSub,
                        inputBg: cardBg,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                _futuristicInputField(
                  AppHelper.translate('brief_description'),
                  controller.briefDescriptionController,
                  maxLines: 3,
                  isDark: isDark,
                  textSub: textSub,
                  inputBg: cardBg,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 4. ACADEMIC TARGET & 1-CLICK CLASS SELECTOR CARD
          _buildSectionContainer(
            isDark: isDark,
            borderColor: borderColor,
            inputBg: inputBg,
            icon: Remix.graduation_cap_line,
            title: AppHelper.translate('academic_setup'),
            subtitle: AppHelper.translate('please_complete_selection'),
            primaryColor: const Color(0xFF10B981),
            textMain: textMain,
            textSub: textSub,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildResponsiveTeacherAndYear(
                  isDark,
                  primaryColor,
                  textMain,
                  textSub,
                  borderColor,
                  cardBg,
                ),
                const SizedBox(height: 16),
                _buildModularSubjectSelector(
                  isDark,
                  primaryColor,
                  textMain,
                  textSub,
                  borderColor,
                  cardBg,
                ),
                const SizedBox(height: 16),
                _buildClassesSelector(
                  isDark,
                  primaryColor,
                  textMain,
                  textSub,
                  borderColor,
                  cardBg,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 5. LEARNING OBJECTIVES SECTION
          _buildSectionContainer(
            isDark: isDark,
            borderColor: borderColor,
            inputBg: inputBg,
            icon: Remix.focus_2_line,
            title: AppHelper.translate('objectives'),
            subtitle: AppHelper.translate('what_you_will_learn'),
            primaryColor: const Color(0xFFF59E0B),
            textMain: textMain,
            textSub: textSub,
            trailing: InkWell(
              onTap: controller.addObjective,
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: primaryColor.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Remix.add_line, color: primaryColor, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      AppHelper.translate('add_objective').toTitleCase(),
                      style: TextStyle(
                        color: primaryColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            child: Obx(
              () => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < controller.objectives.length; i++) ...[
                    _ObjectiveField(
                      key: ValueKey('obj_$i'),
                      index: i,
                      initialValue: controller.objectives[i],
                      onChanged: (val) => controller.objectives[i] = val,
                      onRemove: () => controller.removeObjective(i),
                      textSub: textSub,
                      inputBg: cardBg,
                    ),
                    if (i < controller.objectives.length - 1) const SizedBox(height: 10),
                  ],
                  if (controller.objectives.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          AppHelper.translate('no_objectives_added'),
                          style: TextStyle(color: textSub, fontSize: 12),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 28),

          // 6. ONE-CLICK PRIMARY SAVE BUTTON
          SizedBox(
            width: double.infinity,
            height: 50,
            child: Obx(
              () => DynamicButton(
                onTap: () => controller.saveData(context),
                backgroundColor: primaryColor,
                hoverColor: primaryColor.withOpacity(0.88),
                borderRadius: BorderRadius.circular(14),
                isLoading: controller.isLoading.value,
                builder: (isHovered) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Remix.check_double_line,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate(
                          widget.studyProgramId == null ? 'add_study_program' : 'update_study_program',
                        ).toUpperCase(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      );
    }

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
        title: Text(
          AppHelper.translate(
            widget.studyProgramId == null ? 'add_study_program' : 'edit_study_program',
          ).toUpperCase(),
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: textSub,
            letterSpacing: 1.5,
          ),
        ),
      ),
      body: Form(
        key: controller.formKey,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Container(
              height: double.infinity,
              margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                boxShadow: [
                  if (isDesktop && !isDark)
                    BoxShadow(
                      color: accentGlow,
                      blurRadius: 40,
                      spreadRadius: -5,
                      offset: const Offset(0, 10),
                    ),
                ],
                border: Border.all(
                  color: isDark ? Colors.white10 : borderColor,
                  width: 1,
                ),
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                child: Stack(
                  children: [
                    SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.all(isDesktop ? 32 : 20).copyWith(
                        bottom: MediaQuery.of(context).padding.bottom + 60,
                      ),
                      child: bodyContent(),
                    ),
                    Obx(() {
                      if (controller.firstLoading.value || !controller.firestoreRefs.isInitialized.value) {
                        return Container(
                          color: cardBg,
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
      ),
    );
  }

  // =========================================================================
  // INTERACTIVE 3D HOLO-PREVIEW CARD (CANVAS + MATRIX4 PERSPECTIVE)
  // =========================================================================
  Widget _buildLive3DHoloPreviewCard(
    bool isDark,
    Color primaryColor,
    Color textMain,
    Color textSub,
  ) {
    return GestureDetector(
      onPanUpdate: (details) {
        setState(() {
          _cardRotY = (_cardRotY + details.delta.dx * 0.006).clamp(-0.35, 0.35);
          _cardRotX = (_cardRotX - details.delta.dy * 0.006).clamp(-0.35, 0.35);
        });
      },
      onDoubleTap: () {
        setState(() {
          _cardRotX = 0.08;
          _cardRotY = -0.12;
        });
      },
      child: Obx(() {
        final progress = controller.formCompletionProgress;
        final title = controller.liveTitle.value.trim().isNotEmpty ? controller.liveTitle.value.trim() : AppHelper.translate('enter_study_program_title');
        final subject = controller.selectedSubject.value?.name ?? AppHelper.translate('choose_subject');
        final year = controller.selectedRunningYear.value ?? AppHelper.translate('academic_year');
        final classCount = controller.selectedClassIds.length;
        final objCount = controller.objectives.where((o) => o.trim().isNotEmpty).length;

        return Transform(
          alignment: Alignment.center,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateX(_cardRotX)
            ..rotateY(_cardRotY),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        const Color(0xFF0F172A),
                        const Color(0xFF1E1B4B),
                        const Color(0xFF111827),
                      ]
                    : [
                        primaryColor.withOpacity(0.12),
                        const Color(0xFFEEF2FF),
                        Colors.white,
                      ],
              ),
              border: Border.all(
                color: primaryColor.withOpacity(isDark ? 0.4 : 0.25),
                width: 1.2,
              ),
              boxShadow: [
                BoxShadow(
                  color: primaryColor.withOpacity(isDark ? 0.18 : 0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _holoAnimController,
                    builder: (context, _) => CustomPaint(
                      painter: _FormHoloCubePainter(
                        progress: _holoAnimController.value,
                        rotX: _cardRotX,
                        rotY: _cardRotY,
                        color: primaryColor,
                        isDark: isDark,
                      ),
                    ),
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: primaryColor.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Remix.box_2_line,
                                size: 12,
                                color: isDark ? Colors.cyanAccent : primaryColor,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                AppHelper.translate('live_3d_preview').toUpperCase(),
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                  color: isDark ? Colors.cyanAccent : primaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${(progress * 100).toInt()}% ${AppHelper.translate('completed')}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white70 : primaryColor,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _buildPreviewBadge(
                          Remix.book_2_line,
                          subject,
                          primaryColor,
                          isDark,
                        ),
                        _buildPreviewBadge(
                          Remix.calendar_line,
                          year,
                          const Color(0xFF0EA5E9),
                          isDark,
                        ),
                        _buildPreviewBadge(
                          Remix.group_line,
                          '$classCount ${AppHelper.translate('classes')}',
                          const Color(0xFF10B981),
                          isDark,
                        ),
                        _buildPreviewBadge(
                          Remix.focus_2_line,
                          '$objCount ${AppHelper.translate('objectives')}',
                          const Color(0xFFF59E0B),
                          isDark,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 5,
                        backgroundColor: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.06),
                        valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildPreviewBadge(
    IconData icon,
    String text,
    Color color,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.06) : Colors.white.withOpacity(0.85),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 5),
          Text(
            text,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionContainer({
    required bool isDark,
    required Color borderColor,
    required Color inputBg,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color primaryColor,
    required Color textMain,
    required Color textSub,
    required Widget child,
    Widget? trailing,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? inputBg : const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: primaryColor, size: 18),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: textMain,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 11, color: textSub),
                    ),
                  ],
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
          const SizedBox(height: 18),
          child,
        ],
      ),
    );
  }

  Widget _buildAiAndSyllabusCard(
    bool isDark,
    Color primaryColor,
    Color cardBg,
    Color textMain,
    Color textSub,
    Color borderColor,
    Color inputBg,
  ) {
    final presets = [
      {
        'key': 'semester',
        'label': AppHelper.translate('preset_16_weeks_semester'),
        'prompt': AppHelper.translate('preset_16_weeks_semester_prompt'),
      },
      {
        'key': 'project',
        'label': AppHelper.translate('preset_project_based'),
        'prompt': AppHelper.translate('preset_project_based_prompt'),
      },
      {
        'key': 'intensive',
        'label': AppHelper.translate('preset_exam_intensive'),
        'prompt': AppHelper.translate('preset_exam_intensive_prompt'),
      },
    ];

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: isDark ? inputBg : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: primaryColor.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Remix.sparkling_line, color: primaryColor, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('generate_with_ai'),
                      style: TextStyle(
                        color: textMain,
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                      ),
                    ),
                    Text(
                      AppHelper.translate(
                        'upload_syllabus_file_optional_pdf_recommended',
                      ),
                      style: TextStyle(color: textSub, fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 1-Click Syllabus Upload Button
          InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: () => controller.pickSyllabusAndExtractText(context),
            child: Container(
              height: 44,
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: isDark ? cardBg : Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  const Icon(
                    Remix.file_pdf_line,
                    color: Colors.redAccent,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Obx(
                      () => Text(
                        controller.syllabusFileName.value.isNotEmpty ? controller.syllabusFileName.value : AppHelper.translate('upload_syllabus'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: controller.syllabusFileName.value.isNotEmpty ? FontWeight.w600 : FontWeight.normal,
                          color: controller.syllabusFileName.value.isNotEmpty ? textMain : textSub,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  Obx(() {
                    if (controller.isExtractingPdf.value) {
                      return SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: primaryColor,
                        ),
                      );
                    }
                    return Icon(
                      Remix.upload_cloud_2_line,
                      color: primaryColor,
                      size: 18,
                    );
                  }),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // 1-Click Smart AI Template Pills
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Obx(
              () => Row(
                children: presets.map((p) {
                  final isSelected = controller.activeAiPreset.value == p['key'];
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: InkWell(
                      onTap: () => controller.applyAiPreset(
                        p['key']!,
                        p['prompt']!,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? primaryColor : (isDark ? cardBg : Colors.white),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected ? primaryColor : borderColor,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Remix.flashlight_line,
                              size: 11,
                              color: isSelected ? Colors.white : primaryColor,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              p['label']!,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: isSelected ? Colors.white : textMain,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          const SizedBox(height: 10),
          TextFormField(
            controller: controller.aiPromptController,
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: AppHelper.translate('enter_topic_prompt'),
              bgColor: isDark ? cardBg : Colors.white,
            ),
            style: AppDecoration.inputTextStyle(context),
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                height: 38,
                decoration: BoxDecoration(
                  color: isDark ? cardBg : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Obx(
                  () => DropdownButton<String>(
                    value: controller.selectedAiLanguage.value,
                    underline: const SizedBox(),
                    icon: Icon(
                      Remix.arrow_down_s_line,
                      size: 16,
                      color: textSub,
                    ),
                    dropdownColor: cardBg,
                    items: ['Indonesian', 'English']
                        .map(
                          (lang) => DropdownMenuItem(
                            value: lang,
                            child: Text(
                              lang,
                              style: TextStyle(fontSize: 12, color: textMain),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (val) {
                      if (val != null) controller.setAiLanguage(val);
                    },
                  ),
                ),
              ),
              SizedBox(
                height: 38,
                child: DynamicButton(
                  onTap: () => controller.generateAiContent(context),
                  backgroundColor: primaryColor,
                  borderRadius: BorderRadius.circular(10),
                  builder: (isHovered) => Row(
                    children: [
                      const Icon(
                        Remix.sparkling_line,
                        color: Colors.white,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate('generate_label'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildResponsiveTeacherAndYear(
    bool isDark,
    Color primaryColor,
    Color textMain,
    Color textSub,
    Color borderColor,
    Color inputBg,
  ) {
    final bool isAdmin = controller.userController.userData.value?.role == 'admin';

    if (ResponsiveBuilder.isDesktop(context)) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isAdmin) ...[
            Expanded(
              child: _buildModularTeacherSelector(
                isDark,
                primaryColor,
                textMain,
                textSub,
                borderColor,
                inputBg,
              ),
            ),
            const SizedBox(width: 16),
          ],
          Expanded(
            child: _buildRunningYearField(
              primaryColor,
              textMain,
              textSub,
              borderColor,
              inputBg,
            ),
          ),
        ],
      );
    } else {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isAdmin) ...[
            _buildModularTeacherSelector(
              isDark,
              primaryColor,
              textMain,
              textSub,
              borderColor,
              inputBg,
            ),
            const SizedBox(height: 16),
          ],
          _buildRunningYearField(
            primaryColor,
            textMain,
            textSub,
            borderColor,
            inputBg,
          ),
        ],
      );
    }
  }

  Widget _buildRunningYearField(
    Color primaryColor,
    Color textMain,
    Color textSub,
    Color borderColor,
    Color inputBg,
  ) {
    return FormField<String>(
      initialValue: controller.selectedRunningYear.value,
      validator: (value) => (controller.selectedRunningYear.value == null || controller.selectedRunningYear.value!.isEmpty) ? AppHelper.translate('required') : null,
      builder: (FormFieldState<String> field) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('running_year'),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: textSub,
              ),
            ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () async {
                final selected = await showModalBottomSheet<String>(
                  context: context,
                  backgroundColor: Theme.of(context).cardColor,
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                  ),
                  builder: (ctx) => SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: controller.runningYears
                          .map(
                            (year) => ListTile(
                              title: Text(
                                year,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: textMain,
                                ),
                              ),
                              trailing: controller.selectedRunningYear.value == year
                                  ? Icon(
                                      Remix.check_line,
                                      color: primaryColor,
                                    )
                                  : null,
                              onTap: () => Navigator.pop(ctx, year),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                );
                if (selected != null) {
                  field.didChange(selected);
                  controller.selectedRunningYear.value = selected;
                  controller.selectedSubject.value = null;
                  controller.selectedClassIds.clear();
                  controller.loadSubjects();
                }
              },
              child: Container(
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: inputBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: field.hasError ? Colors.red : borderColor,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Obx(
                      () => Text(
                        controller.selectedRunningYear.value ?? AppHelper.translate('select_year'),
                        style: TextStyle(
                          fontSize: 13,
                          color: controller.selectedRunningYear.value != null ? textMain : textSub,
                        ),
                      ),
                    ),
                    Icon(Remix.arrow_down_s_line, color: textSub, size: 16),
                  ],
                ),
              ),
            ),
            if (field.hasError)
              Padding(
                padding: const EdgeInsets.only(top: 4, left: 4),
                child: Text(
                  field.errorText ?? '',
                  style: const TextStyle(color: Colors.red, fontSize: 10),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildModularTeacherSelector(
    bool isDark,
    Color primaryColor,
    Color textMain,
    Color textSub,
    Color borderColor,
    Color inputBg,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${AppHelper.translate('teacher')}*',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: textSub,
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          onTap: () => TeacherSelectBottomSheet.show(
            context,
            selectedTeacher: controller.selectedTeacher.value,
            onTeacherSelected: (teacher) {
              controller.selectedTeacher.value = teacher;
              controller.selectedSubject.value = null;
              controller.selectedClassIds.clear();
              controller.classes.clear();
              controller.loadSubjects();
            },
          ),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Icon(Remix.user_3_line, color: primaryColor, size: 18),
                const SizedBox(width: 12),
                Expanded(
                  child: Obx(
                    () => Text(
                      controller.selectedTeacher.value?.name ?? AppHelper.translate('choose_teacher'),
                      style: TextStyle(
                        fontSize: 13,
                        color: controller.selectedTeacher.value != null ? textMain : textSub,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                Icon(Remix.arrow_right_s_line, color: textSub, size: 16),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildModularSubjectSelector(
    bool isDark,
    Color primaryColor,
    Color textMain,
    Color textSub,
    Color borderColor,
    Color inputBg,
  ) {
    return Obx(() {
      if (controller.selectedTeacher.value == null) {
        return const SizedBox.shrink();
      }

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${AppHelper.translate('subject')}*',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: textSub,
            ),
          ),
          const SizedBox(height: 6),
          controller.fetchingSubjects.value
              ? _buildShimmerPlaceholder(isDark)
              : InkWell(
                  onTap: () => SubjectSelectBottomSheet.show(
                    context,
                    subjects: controller.subjects,
                    selectedSubject: controller.selectedSubject.value,
                    onSubjectSelected: (subject) {
                      controller.selectedSubject.value = subject;
                      controller.selectedClassIds.clear();
                      controller.loadClasses();
                    },
                  ),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: inputBg,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Icon(Remix.book_3_line, color: primaryColor, size: 18),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            controller.selectedSubject.value?.name ?? AppHelper.translate('choose_subject'),
                            style: TextStyle(
                              fontSize: 13,
                              color: controller.selectedSubject.value != null ? textMain : textSub,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Icon(
                          Remix.arrow_right_s_line,
                          color: textSub,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
        ],
      );
    });
  }

  // --- ONE-CLICK ASSIGNED CLASSES SELECTOR ---
  Widget _buildClassesSelector(
    bool isDark,
    Color primaryColor,
    Color textMain,
    Color textSub,
    Color borderColor,
    Color inputBg,
  ) {
    return Obx(() {
      if (controller.selectedSubject.value == null) {
        return const SizedBox.shrink();
      }

      final allSelected = controller.areAllClassesSelected;

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${AppHelper.translate('assigned_classes')}*',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: textSub,
                ),
              ),
              if (controller.classes.isNotEmpty)
                InkWell(
                  onTap: controller.toggleSelectAllClasses,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Text(
                      allSelected ? AppHelper.translate('clear_all') : AppHelper.translate('select_all'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          controller.fetchingClasses.value
              ? _buildShimmerPlaceholder(isDark)
              : controller.classes.isEmpty
              ? Text(
                  AppHelper.translate('no_classes_associated'),
                  style: TextStyle(color: textSub, fontSize: 12),
                )
              : Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: controller.classes.map((c) {
                    final isSelected = controller.selectedClassIds.contains(c.id);
                    return InkWell(
                      onTap: () {
                        if (isSelected) {
                          controller.selectedClassIds.remove(c.id);
                        } else {
                          controller.selectedClassIds.add(c.id ?? '');
                        }
                      },
                      borderRadius: BorderRadius.circular(30),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? primaryColor : inputBg,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(
                            color: isSelected ? primaryColor : borderColor,
                            width: 1.4,
                          ),
                          boxShadow: isSelected
                              ? [
                                  BoxShadow(
                                    color: primaryColor.withOpacity(0.25),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : [],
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
                              c.name ?? '',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? Colors.white : textMain,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
        ],
      );
    });
  }

  Widget _buildImageField(StudyProgramFormController controller) => Obx(
    () => ImageFieldWidget(
      imageUrl: controller.imageUrl.value,
      fileImage: controller.imageFile.value,
      width: 72,
      height: 72,
      borderRadius: 18,
      onTap: () => AppModal.show(
        context: context,
        builder: (ctx) => ImagePickerSheet(
          cameraTap: () async {
            Navigator.pop(ctx);
            var getImage = await StorageService.getImage(
              source: ImageSource.camera,
              context: context,
            );
            if (getImage != null) controller.imageFile.value = getImage;
          },
          galleryTap: () async {
            Navigator.pop(ctx);
            var getImage = await StorageService.getImage(
              source: ImageSource.gallery,
              context: context,
            );
            if (getImage != null) controller.imageFile.value = getImage;
          },
        ),
        alignment: Alignment.bottomCenter,
      ),
    ),
  );

  Widget _buildShimmerPlaceholder(bool isDark) => Shimmer.fromColors(
    baseColor: isDark ? const Color(0xFF262837) : Colors.grey.shade100,
    highlightColor: isDark ? const Color(0xFF35384B) : Colors.grey.shade200,
    child: Container(
      width: double.infinity,
      height: 46,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF262837) : Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
    ),
  );
}

class _ObjectiveField extends StatefulWidget {
  final int index;
  final String initialValue;
  final ValueChanged<String> onChanged;
  final VoidCallback onRemove;
  final Color textSub;
  final Color inputBg;

  const _ObjectiveField({
    super.key,
    required this.index,
    required this.initialValue,
    required this.onChanged,
    required this.onRemove,
    required this.textSub,
    required this.inputBg,
  });

  @override
  State<_ObjectiveField> createState() => _ObjectiveFieldState();
}

class _ObjectiveFieldState extends State<_ObjectiveField> {
  late TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initialValue);
  }

  @override
  void didUpdateWidget(covariant _ObjectiveField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialValue != widget.initialValue && _ctrl.text != widget.initialValue) {
      _ctrl.text = widget.initialValue;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: Theme.of(context).primaryColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '${widget.index + 1}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).primaryColor,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: SizedBox(
            height: 44,
            child: TextFormField(
              controller: _ctrl,
              onChanged: widget.onChanged,
              style: AppDecoration.inputTextStyle(context),
              validator: (val) => (val == null || val.trim().isEmpty) ? AppHelper.translate('required') : null,
              decoration: AppDecoration.customInputDecoration(
                context,
                hintText: '${AppHelper.translate('enter')} ${AppHelper.translate('objective').toLowerCase()} ${widget.index + 1}...',
                borderRadius: 10,
                bgColor: widget.inputBg,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 44,
          width: 44,
          child: IconButton(
            style: IconButton.styleFrom(
              backgroundColor: Colors.red.withOpacity(0.08),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            onPressed: widget.onRemove,
            icon: const Icon(
              Remix.delete_bin_6_line,
              color: Colors.red,
              size: 16,
            ),
          ),
        ),
      ],
    );
  }
}

// =========================================================================
// CUSTOM PAINTER: 3D WIREFRAME TESSERACT / CUBE FOR FORM LIVE PREVIEW
// =========================================================================
class _FormHoloCubePainter extends CustomPainter {
  final double progress;
  final double rotX;
  final double rotY;
  final Color color;
  final bool isDark;

  _FormHoloCubePainter({
    required this.progress,
    required this.rotX,
    required this.rotY,
    required this.color,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.86, size.height * 0.5);
    const double s = 32.0;
    final angle = progress * 2 * math.pi;

    final vertices = <List<double>>[
      [-s, -s, -s],
      [s, -s, -s],
      [s, s, -s],
      [-s, s, -s],
      [-s, -s, s],
      [s, -s, s],
      [s, s, s],
      [-s, s, s],
    ];

    Offset project(List<double> v) {
      final x = v[0];
      final y = v[1];
      final z = v[2];

      final ry = angle + rotY * 2;
      final rx = angle * 0.6 + rotX * 2;

      final x1 = x * math.cos(ry) - z * math.sin(ry);
      final z1 = z * math.cos(ry) + x * math.sin(ry);

      final y2 = y * math.cos(rx) - z1 * math.sin(rx);
      final z2 = z1 * math.cos(rx) + y * math.sin(rx);

      final scale = 180.0 / (180.0 + z2 + 80.0);
      return Offset(center.dx + x1 * scale, center.dy + y2 * scale);
    }

    final pts = vertices.map(project).toList();
    final edges = [
      [0, 1],
      [1, 2],
      [2, 3],
      [3, 0],
      [4, 5],
      [5, 6],
      [6, 7],
      [7, 4],
      [0, 4],
      [1, 5],
      [2, 6],
      [3, 7],
    ];

    final paint = Paint()
      ..color = color.withOpacity(isDark ? 0.28 : 0.18)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;

    for (final e in edges) {
      canvas.drawLine(pts[e[0]], pts[e[1]], paint);
    }
    for (final p in pts) {
      canvas.drawCircle(p, 2.2, Paint()..color = color.withOpacity(0.45));
    }
  }

  @override
  bool shouldRepaint(covariant _FormHoloCubePainter oldDelegate) => true;
}

class _AiThinkingOverlay extends StatefulWidget {
  final String language;

  const _AiThinkingOverlay({required this.language});

  @override
  State<_AiThinkingOverlay> createState() => _AiThinkingOverlayState();
}

class _AiThinkingOverlayState extends State<_AiThinkingOverlay> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  int _textIndex = 0;

  List<String> get _thinkingMessages => [
    AppHelper.translate('analyzing_syllabus_file'),
    AppHelper.translate('drafting_curriculum_outline'),
    AppHelper.translate('formulating_program_description'),
    AppHelper.translate('extracting_learning_objectives'),
    AppHelper.translate('finalizing_data'),
  ];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat(reverse: true);
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeInOut),
    );
    _startTextRotation();
  }

  void _startTextRotation() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        setState(() => _textIndex = (_textIndex + 1) % _thinkingMessages.length);
      }
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentMsg = _thinkingMessages[_textIndex];

    return Container(
      width: double.infinity,
      height: double.infinity,
      color: Colors.black.withOpacity(0.45),
      child: Center(
        child: Container(
          height: 250,
          width: 260,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 20,
                spreadRadius: 5,
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: _scaleAnimation,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Remix.openai_fill,
                    size: 48,
                    color: Theme.of(context).primaryColor,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                child: Text(
                  currentMsg,
                  key: ValueKey<String>(currentMsg),
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
