// study_program_form_screen.dart
import 'package:flutter/material.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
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

class _StudyProgramFormScreenState extends State<StudyProgramFormScreen> {
  StudyProgramFormController get controller => Get.put(StudyProgramFormController(spId: widget.studyProgramId));

  late Worker _aiWorker;
  bool _isDialogShowing = false;

  @override
  void initState() {
    super.initState();

    // Memicu Full Screen Dialog untuk Overlay AI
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
              child: _AiThinkingOverlay(language: controller.selectedAiLanguage.value),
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
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: maxLines == 1 ? 45 : null,
          child: TextFormField(
            controller: ctrl,
            keyboardType: type,
            maxLines: maxLines,
            style: AppDecoration.inputTextStyle(context),
            validator: validator ?? (value) => (value == null || value.trim().isEmpty) ? AppHelper.translate('required') : null,
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: hint ?? '${AppHelper.translate('enter')} $title...',
              borderRadius: 8,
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
    final Color accentGlow = primaryColor.withOpacity(isDark ? 0.05 : 0.15);

    Widget bodyContent() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: Icon(Remix.book_open_line, color: primaryColor, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('study_program_details'),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textMain),
                    ),
                    Text(
                      AppHelper.translate('study_program_desc'),
                      style: TextStyle(fontSize: 12, color: textSub),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // === FULL WIDTH UPLOAD SYLLABUS (DIPINDAHKAN KE ATAS) ===
          _buildSyllabusUploadField(textMain, textSub, borderColor, inputBg, primaryColor),
          const SizedBox(height: 16),

          // === AI GENERATION SECTION ===
          _buildAiGenerationSection(isDark, primaryColor, cardBg, textMain, textSub, borderColor, inputBg),
          const SizedBox(height: 24),

          // === IMAGE PICKER FIELD ===
          Center(child: _buildImageField(controller)),
          const SizedBox(height: 24),

          // === GENERAL INFO ===
          _futuristicInputField(AppHelper.translate('title'), controller.titleController, isDark: isDark, textSub: textSub, inputBg: inputBg),
          const SizedBox(height: 16),
          _futuristicInputField(AppHelper.translate('brief_description'), controller.briefDescriptionController, maxLines: 3, isDark: isDark, textSub: textSub, inputBg: inputBg),
          const SizedBox(height: 24),

          // === RESPONSIVE TEACHER & RUNNING YEAR ===
          _buildResponsiveTeacherAndYear(isDark, primaryColor, textMain, textSub, borderColor, inputBg),
          const SizedBox(height: 16),

          // === MODULAR SELECTORS ===
          _buildModularSubjectSelector(isDark, primaryColor, textMain, textSub, borderColor, inputBg),
          const SizedBox(height: 16),
          _buildClassesSelector(isDark, primaryColor, textMain, textSub, borderColor, inputBg),

          const SizedBox(height: 32),
          Divider(color: isDark ? Colors.white10 : Colors.grey.shade100, height: 1),
          const SizedBox(height: 32),

          // === OBJECTIVES SECTION ===
          Text(
            AppHelper.translate('objectives').toUpperCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.2),
          ),
          const SizedBox(height: 16),

          Obx(
            () => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < controller.objectives.length; i++) ...[
                  _ObjectiveField(
                    key: ValueKey(i),
                    index: i,
                    initialValue: controller.objectives[i],
                    onChanged: (val) => controller.objectives[i] = val,
                    onRemove: () => controller.removeObjective(i),
                    textSub: textSub,
                    inputBg: inputBg,
                  ),
                  const SizedBox(height: 12),
                ],
                const SizedBox(height: 8),
                DynamicButton(
                  isLoading: false,
                  onTap: controller.addObjective,
                  backgroundColor: isDark ? inputBg : Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Remix.add_line, color: textSub, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate('add_objective').toTitleCase(),
                        style: TextStyle(color: textSub, fontSize: 11, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 40),

          // === ACTION BUTTON ===
          SizedBox(
            width: double.infinity,
            height: 45,
            child: Obx(
              () => DynamicButton(
                onTap: () => controller.saveData(context),
                backgroundColor: primaryColor,
                hoverColor: primaryColor.withOpacity(0.85),
                borderRadius: BorderRadius.circular(8),
                isLoading: controller.isLoading.value,
                builder: (isHovered) {
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        AppHelper.translate(widget.studyProgramId == null ? 'add_study_program' : 'update_study_program').toUpperCase(),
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
          AppHelper.translate(widget.studyProgramId == null ? 'add_study_program' : 'edit_study_program').toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.5),
        ),
      ),
      body: Form(
        key: controller.formKey,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 800),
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

  Widget _buildSyllabusUploadField(Color textMain, Color textSub, Color borderColor, Color inputBg, Color primaryColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("upload_syllabus_file_optional_pdf_recommended"),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
        ),
        const SizedBox(height: 6),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => controller.pickSyllabusAndExtractText(context),
          child: Container(
            height: 45,
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Obx(
                    () => Text(
                      controller.syllabusFileName.value.isNotEmpty ? controller.syllabusFileName.value : 'Pilih File Silabus...',
                      style: TextStyle(fontSize: 13, color: controller.syllabusFileName.value.isNotEmpty ? textMain : textSub),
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
                      child: CircularProgressIndicator(strokeWidth: 2, color: primaryColor),
                    );
                  }
                  return Icon(Remix.upload_cloud_2_line, color: textSub, size: 18);
                }),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAiGenerationSection(bool isDark, Color primaryColor, Color cardBg, Color textMain, Color textSub, Color borderColor, Color inputBg) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? inputBg : const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.magic_line, color: primaryColor, size: 18),
              const SizedBox(width: 8),
              Text(
                AppHelper.translate("generate_with_ai"),
                style: TextStyle(color: primaryColor, fontWeight: FontWeight.bold, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: controller.aiPromptController,
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: 'Ketik instruksi tambahan jika perlu (kosongkan jika sudah unggah silabus)',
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
                    icon: Icon(Remix.arrow_down_s_line, size: 16, color: textSub),
                    dropdownColor: cardBg,
                    items: ['Indonesian', 'English']
                        .map(
                          (lang) => DropdownMenuItem(
                            value: lang,
                            child: Text(lang, style: TextStyle(fontSize: 12, color: textMain)),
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
                  borderRadius: BorderRadius.circular(8),
                  builder: (isHovered) => Row(
                    children: [
                      const Icon(Remix.sparkling_line, color: Colors.white, size: 14),
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate("generate_label"),
                        style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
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

  Widget _buildResponsiveTeacherAndYear(bool isDark, Color primaryColor, Color textMain, Color textSub, Color borderColor, Color inputBg) {
    final bool isAdmin = controller.userController.userData.value?.role == 'admin';

    if (ResponsiveBuilder.isDesktop(context)) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isAdmin) ...[
            Expanded(child: _buildModularTeacherSelector(isDark, primaryColor, textMain, textSub, borderColor, inputBg)),
            const SizedBox(width: 16),
          ],
          Expanded(child: _buildRunningYearField(primaryColor, textMain, textSub, borderColor, inputBg)),
        ],
      );
    } else {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isAdmin) ...[
            _buildModularTeacherSelector(isDark, primaryColor, textMain, textSub, borderColor, inputBg),
            const SizedBox(height: 16),
          ],
          _buildRunningYearField(primaryColor, textMain, textSub, borderColor, inputBg),
        ],
      );
    }
  }

  Widget _buildRunningYearField(Color primaryColor, Color textMain, Color textSub, Color borderColor, Color inputBg) {
    return FormField<String>(
      initialValue: controller.selectedRunningYear.value,
      validator: (value) => (controller.selectedRunningYear.value == null || controller.selectedRunningYear.value!.isEmpty) ? AppHelper.translate('required') : null,
      builder: (FormFieldState<String> field) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppHelper.translate('running_year'),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
            ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () async {
                final selected = await showModalBottomSheet<String>(
                  context: context,
                  backgroundColor: Theme.of(context).cardColor,
                  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
                  builder: (ctx) => SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: controller.runningYears
                          .map(
                            (year) => ListTile(
                              title: Text(
                                year,
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: textMain),
                              ),
                              trailing: controller.selectedRunningYear.value == year ? Icon(Remix.check_line, color: primaryColor) : null,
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
                height: 45,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: inputBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: field.hasError ? Colors.red : borderColor),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Obx(
                      () => Text(
                        controller.selectedRunningYear.value ?? AppHelper.translate('select_year'),
                        style: TextStyle(fontSize: 13, color: controller.selectedRunningYear.value != null ? textMain : textSub),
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
                child: Text(field.errorText ?? '', style: const TextStyle(color: Colors.red, fontSize: 10)),
              ),
          ],
        );
      },
    );
  }

  Widget _buildModularTeacherSelector(bool isDark, Color primaryColor, Color textMain, Color textSub, Color borderColor, Color inputBg) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "${AppHelper.translate('teacher')}*",
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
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
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 45,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: isDark ? inputBg : const Color(0xFFFAFAFA),
              borderRadius: BorderRadius.circular(8),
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
                      style: TextStyle(fontSize: 13, color: controller.selectedTeacher.value != null ? textMain : textSub),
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

  Widget _buildModularSubjectSelector(bool isDark, Color primaryColor, Color textMain, Color textSub, Color borderColor, Color inputBg) {
    return Obx(() {
      if (controller.selectedTeacher.value == null) return const SizedBox.shrink();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "${AppHelper.translate('subject')}*",
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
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
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 45,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: isDark ? inputBg : const Color(0xFFFAFAFA),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Icon(Remix.book_3_line, color: primaryColor, size: 18),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            controller.selectedSubject.value?.name ?? AppHelper.translate('choose_subject'),
                            style: TextStyle(fontSize: 13, color: controller.selectedSubject.value != null ? textMain : textSub),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Icon(Remix.arrow_right_s_line, color: textSub, size: 16),
                      ],
                    ),
                  ),
                ),
        ],
      );
    });
  }

  Widget _buildClassesSelector(bool isDark, Color primaryColor, Color textMain, Color textSub, Color borderColor, Color inputBg) {
    return Obx(() {
      if (controller.selectedSubject.value == null) return const SizedBox.shrink();

      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "${AppHelper.translate('assigned_classes')}*",
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.2),
          ),
          const SizedBox(height: 12),
          controller.fetchingClasses.value
              ? _buildShimmerPlaceholder(isDark)
              : controller.classes.isEmpty
              ? Text(AppHelper.translate('no_classes_associated'), style: TextStyle(color: textSub, fontSize: 12))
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
                              c.name ?? '',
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
        ],
      );
    });
  }

  Widget _buildImageField(StudyProgramFormController controller) => Obx(
    () => ImageFieldWidget(
      imageUrl: controller.imageUrl.value,
      fileImage: controller.imageFile.value,
      width: 80,
      height: 80,
      borderRadius: 80,
      onTap: () => AppModal.show(
        context: context,
        builder: (ctx) => ImagePickerSheet(
          cameraTap: () async {
            Navigator.pop(ctx);
            var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
            if (getImage != null) controller.imageFile.value = getImage;
          },
          galleryTap: () async {
            Navigator.pop(ctx);
            var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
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
      height: 45,
      decoration: BoxDecoration(color: isDark ? const Color(0xFF262837) : Colors.white, borderRadius: BorderRadius.circular(8)),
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
    Key? key,
    required this.index,
    required this.initialValue,
    required this.onChanged,
    required this.onRemove,
    required this.textSub,
    required this.inputBg,
  }) : super(key: key);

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
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${AppHelper.translate('objective').toSentenceCase()} ${widget.index + 1}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: widget.textSub, letterSpacing: 0.3),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 45,
                child: TextFormField(
                  controller: _ctrl,
                  onChanged: widget.onChanged,
                  style: AppDecoration.inputTextStyle(context),
                  validator: (val) => (val == null || val.trim().isEmpty) ? AppHelper.translate('required') : null,
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    hintText: '${AppHelper.translate('enter')} ${AppHelper.translate('objective').toLowerCase()} ${widget.index + 1}...',
                    borderRadius: 8,
                    bgColor: widget.inputBg,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        SizedBox(
          height: 45,
          width: 45,
          child: IconButton(
            style: IconButton.styleFrom(
              backgroundColor: Colors.red.withOpacity(0.08),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: widget.onRemove,
            icon: const Icon(Remix.delete_bin_6_line, color: Colors.red, size: 16),
          ),
        ),
      ],
    );
  }
}

// === KOMPONEN OVERLAY UNTUK ANIMASI AI ===
class _AiThinkingOverlay extends StatefulWidget {
  final String language;

  const _AiThinkingOverlay({super.key, required this.language});

  @override
  State<_AiThinkingOverlay> createState() => _AiThinkingOverlayState();
}

class _AiThinkingOverlayState extends State<_AiThinkingOverlay> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  int _textIndex = 0;
  final List<String> _thinkingMessages = ["Menganalisis file silabus...", "Menyusun kerangka kurikulum...", "Merumuskan deskripsi program...", "Mengekstrak tujuan pembelajaran...", "Menyelesaikan data..."];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat(reverse: true);
    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.2).animate(CurvedAnimation(parent: _animController, curve: Curves.easeInOut));
    _startTextRotation();
  }

  void _startTextRotation() async {
    while (mounted) {
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) setState(() => _textIndex = (_textIndex + 1) % _thinkingMessages.length);
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String currentMsg = _thinkingMessages[_textIndex];
    if (widget.language == 'English') {
      currentMsg = ["Analyzing syllabus file...", "Structuring curriculum framework...", "Formulating program description...", "Extracting learning objectives...", "Finalizing data..."][_textIndex];
    }

    return Container(
      width: double.infinity,
      height: double.infinity,
      color: Colors.black.withOpacity(0.4),
      child: Center(
        child: Container(
          height: 250,
          width: 250,
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 20, spreadRadius: 5)],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ScaleTransition(
                scale: _scaleAnimation,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(Remix.openai_fill, size: 48, color: Theme.of(context).primaryColor),
                ),
              ),
              const SizedBox(height: 24),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 500),
                child: Text(
                  currentMsg,
                  key: ValueKey<String>(currentMsg),
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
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
