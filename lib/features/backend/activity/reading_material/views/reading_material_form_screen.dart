import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import '../controllers/reading_material_form_controller.dart';

class ReadingMaterialFormScreen extends StatefulWidget {
  final String studyProgramId;
  final Activity? activity;

  const ReadingMaterialFormScreen({super.key, required this.studyProgramId, this.activity});

  @override
  State<ReadingMaterialFormScreen> createState() => _ReadingMaterialFormScreenState();
}

class _ReadingMaterialFormScreenState extends State<ReadingMaterialFormScreen> {
  late ReadingMaterialFormController controller;
  final GlobalKey<FormBuilderState> _formKey = GlobalKey<FormBuilderState>();

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      ReadingMaterialFormController(
        studyProgramId: widget.studyProgramId,
        activity: widget.activity,
        context: context,
      ),
      tag: 'form_${widget.activity?.id ?? widget.studyProgramId}',
    );
  }

  @override
  void dispose() {
    Get.delete<ReadingMaterialFormController>(tag: 'form_${widget.activity?.id ?? widget.studyProgramId}');
    super.dispose();
  }

  Widget _futuristicFormBuilderField(
    String name,
    String title,
    TextEditingController ctrl, {
    TextInputType? type,
    int maxLines = 1,
    String? Function(String?)? validator,
    String? hint,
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
          child: FormBuilderTextField(
            name: name,
            controller: ctrl,
            keyboardType: type,
            maxLines: maxLines,
            style: AppDecoration.inputTextStyle(context),
            validator: validator,
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: hint ?? '${AppHelper.translate('enter')} ${title.toLowerCase()}...',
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

    Widget bodyContent() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.blueAccent.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: const Icon(Remix.book_read_line, color: Colors.blueAccent, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('reading_material_details').toTitleCase(),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textMain),
                    ),
                    Text(AppHelper.translate('enter_reading_material_info'), style: TextStyle(fontSize: 12, color: textSub)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          _futuristicFormBuilderField(
            'title',
            AppHelper.translate('title'),
            controller.titleController,
            textSub: textSub,
            inputBg: inputBg,
            validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
          ),
          const SizedBox(height: 16),

          isDesktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${AppHelper.translate('module')}*",
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                          ),
                          const SizedBox(height: 6),
                          Obx(
                            () => DropdownSearchFieldWidget<Module>(
                              labelText: '',
                              hintText: AppHelper.translate('select_module'),
                              selectedValue: controller.selectedModule.value,
                              asyncItems: (filter) async => controller.modules,
                              itemAsString: (item) => item.title ?? 'Unknown Module',
                              dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_module'), style: AppDecoration.inputTextStyle(context)),
                              onChanged: (item) async {
                                controller.selectedModule.value = item;
                                await controller.loadLearningUnits();
                                controller.selectedLearningUnit.value = null;
                                controller.classes.clear();
                                controller.selectedClassIds.clear();
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            "${AppHelper.translate('learning_unit')}*",
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                          ),
                          const SizedBox(height: 6),
                          Obx(
                            () => DropdownSearchFieldWidget<LearningUnit>(
                              labelText: '',
                              hintText: AppHelper.translate('select_learning_unit'),
                              selectedValue: controller.selectedLearningUnit.value,
                              asyncItems: (filter) async => controller.learningUnits,
                              itemAsString: (item) => item.title ?? 'Unknown Unit',
                              dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_learning_unit'), style: AppDecoration.inputTextStyle(context)),
                              onChanged: (item) async {
                                controller.selectedLearningUnit.value = item;
                                await controller.loadClasses();
                              },
                              compareFn: (i, s) => i.id == s.id,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "${AppHelper.translate('module')}*",
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                        ),
                        const SizedBox(height: 6),
                        Obx(
                          () => DropdownSearchFieldWidget<Module>(
                            labelText: '',
                            hintText: AppHelper.translate('select_module'),
                            selectedValue: controller.selectedModule.value,
                            asyncItems: (filter) async => controller.modules,
                            itemAsString: (item) => item.title ?? 'Unknown Module',
                            dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_module'), style: AppDecoration.inputTextStyle(context)),
                            onChanged: (item) async {
                              controller.selectedModule.value = item;
                              await controller.loadLearningUnits();
                              controller.selectedLearningUnit.value = null;
                              controller.classes.clear();
                              controller.selectedClassIds.clear();
                            },
                            compareFn: (i, s) => i.id == s.id,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "${AppHelper.translate('learning_unit')}*",
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub),
                        ),
                        const SizedBox(height: 6),
                        Obx(
                          () => DropdownSearchFieldWidget<LearningUnit>(
                            labelText: '',
                            hintText: AppHelper.translate('select_learning_unit'),
                            selectedValue: controller.selectedLearningUnit.value,
                            asyncItems: (filter) async => controller.learningUnits,
                            itemAsString: (item) => item.title ?? 'Unknown Unit',
                            dropdownBuilder: (context, selectedItem) => Text(selectedItem?.title ?? AppHelper.translate('select_learning_unit'), style: AppDecoration.inputTextStyle(context)),
                            onChanged: (item) async {
                              controller.selectedLearningUnit.value = item;
                              await controller.loadClasses();
                            },
                            compareFn: (i, s) => i.id == s.id,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
          const SizedBox(height: 16),

          _buildFileUploadField(primaryColor, textMain, textSub, inputBg, borderColor),
          const SizedBox(height: 16),
          _buildPdfPreview(borderColor),
          const SizedBox(height: 16),

          _futuristicFormBuilderField('lessonNote', AppHelper.translate('lesson_note'), controller.lessonNoteController, maxLines: 4, textSub: textSub, inputBg: inputBg),
          const SizedBox(height: 24),

          Text(
            AppHelper.translate('assigned_classes').toUpperCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.2),
          ),
          const SizedBox(height: 12),
          Obx(
            () => controller.classLoading.value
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
                            controller.classSchedules.remove(c.id);
                          } else {
                            controller.selectedClassIds.add(c.id ?? '');
                            controller.setClassSchedule(c.id ?? '', startTime: Timestamp.now(), endTime: Timestamp.now());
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
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(isSelected ? Remix.check_line : Remix.add_line, color: isSelected ? Colors.white : textSub, size: 14),
                              const SizedBox(width: 6),
                              Text(
                                c.name ?? '',
                                style: TextStyle(fontSize: 11, fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, color: isSelected ? Colors.white : textSub),
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  ),
          ),
          const SizedBox(height: 40),

          SizedBox(
            width: double.infinity,
            height: 45,
            child: Obx(
              () => DynamicButton(
                onTap: () {
                  if (_formKey.currentState!.validate()) controller.saveData(context);
                },
                backgroundColor: primaryColor,
                borderRadius: BorderRadius.circular(8),
                isLoading: controller.isSaving.value,
                builder: (isHovered) => Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      AppHelper.translate('save').toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.2),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Remix.arrow_right_up_line, color: Colors.white, size: 16),
                  ],
                ),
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
          AppHelper.translate(widget.activity == null ? 'add_reading_material' : 'edit_reading_material').toUpperCase(),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.5),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Stack(
                children: [
                  SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.all(isDesktop ? 32 : 16).copyWith(bottom: MediaQuery.of(context).padding.bottom + 60),
                    child: FormBuilder(key: _formKey, child: bodyContent()),
                  ),
                  Obx(() {
                    if (controller.firstLoading.value) {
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
    );
  }

  Widget _buildFileUploadField(Color primaryColor, Color textMain, Color textSub, Color inputBg, Color borderColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${AppHelper.translate('pdf_file').toTitleCase()}*',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
        ),
        const SizedBox(height: 6),
        Obx(
          () => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: controller.upLoading.value ? null : controller.pickAndUploadFile,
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
                        child: Text(
                          controller.lessonDocumentName.value ?? AppHelper.translate('upload_pdf'),
                          style: TextStyle(fontSize: 13, color: controller.lessonDocumentName.value != null ? textMain : textSub),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      controller.upLoading.value ? const SizedBox(width: 16, height: 16, child: LoadingAnimationWidget()) : Icon(Remix.upload_cloud_2_line, color: textSub, size: 18),
                    ],
                  ),
                ),
              ),
              if (controller.uploadProgress.value > 0 && controller.uploadProgress.value < 100)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    children: [
                      LinearProgressIndicator(value: controller.uploadProgress.value / 100, backgroundColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.2), valueColor: AlwaysStoppedAnimation<Color>(primaryColor)),
                      const SizedBox(height: 4),
                      Text('${controller.uploadProgress.value.toStringAsFixed(1)}% Uploading', style: TextStyle(fontSize: 10, color: textSub)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPdfPreview(Color borderColor) => Obx(
    () => controller.lessonDocumentUrl.value != null
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('pdf_preview').toTitleCase(),
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: ResponsiveBuilder.isMobile(context) ? double.infinity : 500),
                child: AspectRatio(
                  aspectRatio: 3 / 4,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: borderColor),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: PdfViewer.uri(
                        Uri.parse(controller.lessonDocumentUrl.value!),
                        params: const PdfViewerParams(textSelectionParams: PdfTextSelectionParams(enabled: false)),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          )
        : const SizedBox.shrink(),
  );

  Widget _buildShimmerPlaceholder(bool isDark) => Shimmer.fromColors(
    baseColor: isDark ? const Color(0xFF262837) : Colors.grey.shade100,
    highlightColor: isDark ? const Color(0xFF35384B) : Colors.grey.shade200,
    child: Wrap(
      spacing: 10,
      runSpacing: 10,
      children: List.generate(
        3,
        (index) => Container(
          width: 100,
          height: 36,
          decoration: BoxDecoration(color: isDark ? const Color(0xFF262837) : Colors.white, borderRadius: BorderRadius.circular(30)),
        ),
      ),
    ),
  );
}
