import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/co_curriculum_settings_controller.dart';

class CoCurriculumSettingsScreen extends StatefulWidget {
  final CoCurriculumModel coCurriculum;

  const CoCurriculumSettingsScreen({super.key, required this.coCurriculum});

  @override
  State<CoCurriculumSettingsScreen> createState() => _CoCurriculumSettingsScreenState();
}

class _CoCurriculumSettingsScreenState extends State<CoCurriculumSettingsScreen> {
  CoCurriculumSettingsController get _controller => Get.put(
    CoCurriculumSettingsController(coCurriculum: widget.coCurriculum),
    tag: widget.coCurriculum.id,
  );

  final TextEditingController _scheduleController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();
  final TextEditingController _inviteEmailController = TextEditingController();
  late RxBool _isActive;

  @override
  void initState() {
    super.initState();
    _scheduleController.text = widget.coCurriculum.schedule ?? '';
    _locationController.text = widget.coCurriculum.location ?? '';
    _isActive = RxBool(widget.coCurriculum.isActive);
  }

  @override
  void dispose() {
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduleController.dispose();
      _locationController.dispose();
      _inviteEmailController.dispose();
      Get.delete<CoCurriculumSettingsController>(tag: widget.coCurriculum.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: const Icon(Remix.arrow_left_s_line),
        ),
        title: Text(
          "${widget.coCurriculum.name} ${AppHelper.translate('settings').toSentenceCase()}",
          style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? 250 : kSpacing, vertical: kSpacing),
        child: Container(
          padding: EdgeInsets.all(ResponsiveBuilder.isDesktop(context) ? kSpacing * 2 : kSpacing),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(kBorderRadius),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('operational_details').toTitleCase(),
                style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),

              // Schedule
              Text(AppHelper.translate('schedule').toSentenceCase(), style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              FormBuilderTextField(
                name: 'schedule',
                controller: _scheduleController,
                style: AppDecoration.inputTextStyle(context),
                decoration: AppDecoration.muiCustomInputDecoration(
                  context,
                  hintText: AppHelper.translate('schedule_hint').toSentenceCase(),
                  prefixIcon: Icon(Remix.calendar_event_line, size: 18, color: Theme.of(context).disabledColor),
                ),
              ),
              const SizedBox(height: 16),

              // Location
              Text(AppHelper.translate('location').toSentenceCase(), style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 12, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              FormBuilderTextField(
                name: 'location',
                controller: _locationController,
                style: AppDecoration.inputTextStyle(context),
                decoration: AppDecoration.muiCustomInputDecoration(
                  context,
                  hintText: AppHelper.translate('location_hint').toSentenceCase(),
                  prefixIcon: Icon(Remix.map_pin_line, size: 18, color: Theme.of(context).disabledColor),
                ),
              ),
              const SizedBox(height: 16),

              // Active Status
              Obx(
                () => SwitchListTile(
                  title: Text(AppHelper.translate('active_status').toTitleCase(), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  subtitle: Text(AppHelper.translate('active_status_description').toSentenceCase(), style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor)),
                  value: _isActive.value,
                  activeColor: Theme.of(context).primaryColor,
                  contentPadding: EdgeInsets.zero,
                  onChanged: (value) => _isActive.value = value,
                ),
              ),

              const SizedBox(height: 16),
              DynamicButton(
                backgroundColor: Theme.of(context).colorScheme.primary,
                hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                onTap: () async {
                  await _controller.updateSettings(
                    context,
                    schedule: _scheduleController.text,
                    location: _locationController.text,
                    isActive: _isActive.value,
                  );
                },
                builder: (isHovered) => Text(
                  AppHelper.translate('save_changes').toTitleCase(),
                  style: Theme.of(context).textTheme.bodySmall!.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),

              const SizedBox(height: 32),
              Divider(color: Theme.of(context).dividerColor.withOpacity(0.1)),
              const SizedBox(height: 24),

              // Invite Students Section
              Text(
                AppHelper.translate('invite_students').toSentenceCase(),
                style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FormBuilderTextField(
                      name: 'invite_email',
                      controller: _inviteEmailController,
                      style: AppDecoration.inputTextStyle(context),
                      decoration: AppDecoration.muiCustomInputDecoration(
                        context,
                        hintText: "Student Email...",
                        prefixIcon: Icon(Remix.mail_line, size: 18, color: Theme.of(context).disabledColor),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  DynamicButton(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                    onTap: () async {
                      if (_inviteEmailController.text.isNotEmpty) {
                        await _controller.inviteStudent(context, _inviteEmailController.text);
                        _inviteEmailController.clear();
                      }
                    },
                    builder: (isHovered) => Row(
                      children: [
                        const Icon(Remix.user_add_line, color: Colors.white, size: 16),
                        const SizedBox(width: 8),
                        Text(
                          AppHelper.translate('invite').toTitleCase(),
                          style: Theme.of(context).textTheme.bodySmall!.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 32),

              // Member List
              Text(
                AppHelper.translate('registered_students').toTitleCase(),
                style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Obx(
                () => _controller.isLoading.value
                    ? const LoadingAnimationWidget()
                    : _controller.members.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 20),
                        child: Text(
                          AppHelper.translate('no_students').toSentenceCase(),
                          style: Theme.of(context).textTheme.bodySmall!.copyWith(
                            fontSize: 13,
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: _controller.members.length,
                        separatorBuilder: (_, __) => Divider(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                        itemBuilder: (context, index) {
                          final member = _controller.members[index];
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                              backgroundImage: member['user_image'] != null && member['user_image'].toString().isNotEmpty ? NetworkImage(member['user_image']) : null,
                              child: member['user_image'] == null || member['user_image'].toString().isEmpty
                                  ? Text(
                                      AppHelper.getInitials(member['user_name'] ?? 'Unknown'),
                                      style: TextStyle(color: Theme.of(context).primaryColor, fontSize: 12, fontWeight: FontWeight.bold),
                                    )
                                  : null,
                            ),
                            title: Text(
                              member['user_name'] ?? AppHelper.translate('unknown').toSentenceCase(),
                              style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                            ),
                            subtitle: Text(
                              'Class: ${member['user_class'] ?? '-'}',
                              style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 11, color: Theme.of(context).disabledColor),
                            ),
                            trailing: IconButton(
                              icon: const Icon(Remix.delete_bin_line, color: Colors.redAccent, size: 18),
                              onPressed: () async {
                                await _controller.removeMember(context, member['doc_id']);
                              },
                            ),
                          );
                        },
                      ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}
