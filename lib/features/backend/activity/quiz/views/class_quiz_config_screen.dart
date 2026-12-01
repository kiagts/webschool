import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/constans/app_constants.dart';

import '../controllers/class_quiz_config_controller.dart';

class ClassQuizConfigScreen extends StatefulWidget {
  final void Function(
    String classId, {
    Timestamp? startTime,
    Timestamp? endTime,
  })
  onSave;
  final ClassroomModel classroom;
  final DateTime? initialStartTime;
  final DateTime? initialEndTime;

  const ClassQuizConfigScreen({
    super.key,
    required this.onSave,
    required this.classroom,
    this.initialStartTime,
    this.initialEndTime,
  });

  @override
  State<ClassQuizConfigScreen> createState() => _ClassQuizConfigScreenState();
}

class _ClassQuizConfigScreenState extends State<ClassQuizConfigScreen> {
  final formKey = GlobalKey<FormBuilderState>();
  late final ClassQuizConfigController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      ClassQuizConfigController(
        classId: widget.classroom.id!,
        context: context,
        initialStartTime: widget.initialStartTime,
        initialEndTime: widget.initialEndTime,
      ),
    );
  }

  @override
  void dispose() {
    Get.delete<ClassQuizConfigController>();
    super.dispose();
  }

  Widget _buildDateTimePickerField({
    required String name,
    required String title,
    required DateTime? initialValue,
    required String hintText,
    required Color textSub,
    required Color inputBg,
    required IconData prefixIcon,
    ValueChanged<DateTime?>? onChanged,
    String? Function(DateTime?)? validator,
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
          height: 45,
          child: FormBuilderDateTimePicker(
            name: name,
            initialValue: initialValue,
            inputType: InputType.both,
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: hintText,
              borderRadius: 8,
              bgColor: inputBg,
              prefixIcon: Icon(prefixIcon, color: textSub, size: 20),
            ),
            style: AppDecoration.inputTextStyle(context),
            onChanged: onChanged,
            validator: validator,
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

    // Warna Solid
    final Color iconBgColor = isDark ? const Color(0xFF1E3A5F) : const Color(0xFFE0F2FE);
    final Color iconColor = isDark ? const Color(0xFF60A5FA) : const Color(0xFF0284C7);

    Widget bodyContent() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: iconBgColor, borderRadius: BorderRadius.circular(12)),
                child: Icon(Remix.settings_3_line, color: iconColor, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${AppHelper.translate(widget.initialStartTime == null ? 'configure_class' : 'edit_class_config').toTitleCase()} ${widget.classroom.name ?? ''}',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: textMain),
                    ),
                    Text(AppHelper.translate('set_quiz_schedule_for_this_class'), style: TextStyle(fontSize: 12, color: textSub)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          FormBuilder(
            key: formKey,
            child: Column(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _buildDateTimePickerField(
                        name: 'start_time',
                        title: AppHelper.translate('start_time').toTitleCase(),
                        initialValue: widget.initialStartTime,
                        hintText: AppHelper.translate('select_start_time').toSentenceCase(),
                        textSub: textSub,
                        inputBg: inputBg,
                        prefixIcon: Remix.calendar_event_line,
                        onChanged: (value) => controller.startTime.value = value,
                        validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _buildDateTimePickerField(
                        name: 'end_time',
                        title: AppHelper.translate('end_time').toTitleCase(),
                        initialValue: widget.initialEndTime,
                        hintText: AppHelper.translate('select_end_time').toSentenceCase(),
                        textSub: textSub,
                        inputBg: inputBg,
                        prefixIcon: Remix.calendar_check_line,
                        onChanged: (value) => controller.endTime.value = value,
                        validator: FormBuilderValidators.compose([
                          FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                          (value) {
                            if (value != null && controller.startTime.value != null && value.isBefore(controller.startTime.value!)) {
                              return AppHelper.translate('end_time_must_be_after_start_time');
                            }
                            return null;
                          },
                        ]),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 40),

                SizedBox(
                  width: double.infinity,
                  height: 45,
                  child: DynamicButton(
                    onTap: () {
                      if (formKey.currentState!.saveAndValidate()) {
                        widget.onSave(
                          widget.classroom.id!,
                          startTime: controller.startTime.value != null ? Timestamp.fromDate(controller.startTime.value!) : null,
                          endTime: controller.endTime.value != null ? Timestamp.fromDate(controller.endTime.value!) : null,
                        );
                        Navigator.pop(context);
                      }
                    },
                    backgroundColor: primaryColor, // Solid Color
                    borderRadius: BorderRadius.circular(8),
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
              ],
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
          AppHelper.translate('quiz_configuration').toUpperCase(),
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
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.all(isDesktop ? 32 : 24).copyWith(bottom: MediaQuery.of(context).padding.bottom + 24),
                child: bodyContent(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
