import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:shimmer/shimmer.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/learning_unit_form_controller.dart';

class LearningUnitFormScreen extends StatefulWidget {
  final String studyProgramId;
  final String? learningUnitId;

  const LearningUnitFormScreen({super.key, required this.studyProgramId, this.learningUnitId});

  @override
  State<LearningUnitFormScreen> createState() => _LearningUnitFormScreenState();
}

class _LearningUnitFormScreenState extends State<LearningUnitFormScreen> {
  late LearningUnitFormController controller;

  // FIX: Tambahkan local formKey karena tidak ada di controller
  final GlobalKey<FormBuilderState> _formKey = GlobalKey<FormBuilderState>();

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      LearningUnitFormController(studyProgramId: widget.studyProgramId, learningUnitId: widget.learningUnitId),
      tag: 'form_${widget.learningUnitId}',
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<LearningUnitFormController>(tag: 'form_${widget.learningUnitId}');
    });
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
          child: FormBuilderTextField(
            name: name,
            controller: ctrl,
            keyboardType: type,
            maxLines: maxLines,
            style: AppDecoration.inputTextStyle(context),
            validator: validator,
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
    // === THEME ADAPTATION VARIABLES ===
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
          // === HEADER FORM ===
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: Colors.teal.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: const Icon(EvaIcons.bookOpenOutline, color: Colors.teal, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppHelper.translate('learning_unit_details'),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textMain),
                    ),
                    Text(
                      AppHelper.translate('enter_learning_unit_information'),
                      style: TextStyle(fontSize: 12, color: textSub),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // === MODULE SELECTOR ===
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "${AppHelper.translate('module').toTitleCase()}*",
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: textSub, letterSpacing: 0.3),
              ),
              const SizedBox(height: 6),
              Container(
                decoration: BoxDecoration(
                  color: inputBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor),
                ),
                child: DropdownSearchFieldWidget<Module>(
                  labelText: '', // Dihilangkan karena pakai label eksternal
                  hintText: AppHelper.translate('select_module').toSentenceCase(),
                  selectedValue: controller.selectedModule.value,
                  asyncItems: (filter) async => controller.modules,
                  itemAsString: (Module item) => item.title ?? 'Unknown Module',
                  dropdownBuilder: (context, selectedItem) => Text(
                    selectedItem != null ? selectedItem.title : AppHelper.translate('select_module').toSentenceCase(),
                    style: AppDecoration.inputTextStyle(context),
                  ),
                  onChanged: (module) async {
                    controller.selectedModule.value = module;
                    await controller.loadClasses();
                  },
                  compareFn: (i, s) => i.id == s.id,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // === FORM FIELDS ===
          _futuristicFormBuilderField(
            'title',
            AppHelper.translate('title'),
            controller.titleController,
            isDark: isDark,
            textSub: textSub,
            inputBg: inputBg,
            validator: FormBuilderValidators.compose([
              FormBuilderValidators.required(errorText: AppHelper.translate('required')),
            ]),
          ),
          const SizedBox(height: 16),
          _futuristicFormBuilderField(
            'brief_description',
            AppHelper.translate('brief_description'),
            controller.briefDescriptionController,
            maxLines: 3,
            isDark: isDark,
            textSub: textSub,
            inputBg: inputBg,
            validator: FormBuilderValidators.compose([
              FormBuilderValidators.required(errorText: AppHelper.translate('required')),
              FormBuilderValidators.minWordsCount(5, errorText: AppHelper.translate('minimum_5_words')),
              FormBuilderValidators.maxWordsCount(100, errorText: AppHelper.translate('maximum_100_words')),
            ]),
          ),
          const SizedBox(height: 16),
          _futuristicFormBuilderField(
            'order',
            AppHelper.translate('order'),
            controller.orderController,
            type: TextInputType.number,
            isDark: isDark,
            textSub: textSub,
            inputBg: inputBg,
            hint: 'e.g., 1',
            validator: FormBuilderValidators.compose([
              FormBuilderValidators.required(errorText: AppHelper.translate('required')),
              FormBuilderValidators.numeric(errorText: AppHelper.translate('numeric_required')),
            ]),
          ),
          const SizedBox(height: 24),

          // === CLASSES SELECTOR ===
          Text(
            AppHelper.translate('assigned_classes').toUpperCase(),
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.2),
          ),
          const SizedBox(height: 12),
          Obx(
            () => controller.isLoading.value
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
                        AppHelper.translate(widget.learningUnitId == null ? 'add_learning_unit' : 'update_learning_unit').toUpperCase(),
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
          AppHelper.translate(widget.learningUnitId == null ? 'add_learning_unit' : 'edit_learning_unit').toUpperCase(),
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
                    child: FormBuilder(
                      key: _formKey, // FIX: Menggunakan formKey lokal
                      child: bodyContent(),
                    ),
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
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF262837) : Colors.white,
            borderRadius: BorderRadius.circular(30),
          ),
        ),
      ),
    ),
  );
}
