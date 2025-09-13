import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/learning_center/learning_center_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/learning_center_settings_controller.dart';

class LearningCenterSettingsScreen extends StatefulWidget {
  final LearningCenter learningCenter;

  const LearningCenterSettingsScreen({super.key, required this.learningCenter});

  @override
  State<LearningCenterSettingsScreen> createState() => _LearningCenterSettingsScreenState();
}

class _LearningCenterSettingsScreenState extends State<LearningCenterSettingsScreen> {
  LearningCenterSettingsController get _controller => Get.put(LearningCenterSettingsController(learningCenter: widget.learningCenter), tag: widget.learningCenter.id);
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _inviteEmailController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _descriptionController.text = widget.learningCenter.description ?? '';
    _controller.initData();
  }

  @override
  void dispose() {
    super.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _descriptionController.dispose();
      _inviteEmailController.dispose();
      Get.delete<LearningCenterSettingsController>(tag: widget.learningCenter.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => AppRoutes.goBack(context: context),
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(
          AppHelper.translate('settings').toSentenceCase(),
          style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? 250 : kSpacing, vertical: kSpacing),
        child: Container(
          padding: EdgeInsets.all(ResponsiveBuilder.isDesktop(context) ? kSpacing * 2 : kSpacing),
          decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(kBorderRadius)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('description').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: kSpacing / 2),
              FormBuilderTextField(
                name: 'description',
                controller: _descriptionController,
                maxLines: 4,
                style: AppDecoration.inputTextStyle(context),
                decoration: AppDecoration.customInputDecoration(
                  context,
                  hintText: AppHelper.translate('enter_description').toSentenceCase(),
                ),
              ),
              SizedBox(height: kSpacing),
              // Edit Visibility
              Text(
                AppHelper.translate('visibility').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13),
              ),
              SizedBox(height: kSpacing / 2),
              Obx(
                () => DropdownButtonFormField<String>(
                  value: _controller.selectedVisibility.value,
                  items: ['public', 'private'].map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(value.capitalizeFirst!),
                    );
                  }).toList(),
                  onChanged: (value) {
                    _controller.selectedVisibility.value = value;
                  },
                  style: AppDecoration.inputTextStyle(context),
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    hintText: AppHelper.translate('enter_description').toSentenceCase(),
                  ),
                ),
              ),
              SizedBox(height: kSpacing),
              // Save Button
              DynamicButton(
                backgroundColor: Theme.of(context).colorScheme.primary,
                hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                onTap: () async {
                  await _controller.updateLearningCenter(
                    context,
                    description: _descriptionController.text,
                  );
                },
                builder: (isHovered) => Text(
                  AppHelper.translate('save_changes').toTitleCase(),
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: Colors.white, fontSize: 13),
                ),
              ),
              SizedBox(height: kSpacing * 3),
              // Students Section
              Text(
                AppHelper.translate('students').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: kSpacing / 2),
              Obx(
                () => _controller.isLoading.value
                    ? LoadingAnimationWidget()
                    : _controller.members.isEmpty
                    ? Text(
                        AppHelper.translate('no_students').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                        ),
                      )
                    : ListView.builder(
                        shrinkWrap: true,
                        physics: NeverScrollableScrollPhysics(),
                        itemCount: _controller.members.length,
                        itemBuilder: (context, index) {
                          final member = _controller.members[index];
                          return ListTile(
                            title: Text(
                              member.name ?? AppHelper.translate('unknown').toSentenceCase(),
                              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                                fontSize: 13,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            subtitle: Text(
                              member.email ?? '',
                              style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                                fontSize: 12,
                                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                              ),
                            ),
                            trailing: IconButton(
                              icon: Icon(Icons.delete, color: Colors.red),
                              onPressed: () async {
                                await _controller.removeMember(context, member.id!);
                              },
                            ),
                          );
                        },
                      ),
              ),
              SizedBox(height: kSpacing * 2),
              // Invite Students
              Text(
                AppHelper.translate('invite_students').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium!.copyWith(fontSize: 13, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: kSpacing / 2),
              FormBuilderTextField(
                name: 'invite_email',
                controller: _inviteEmailController,
                style: AppDecoration.inputTextStyle(context),
                decoration: AppDecoration.customInputDecoration(context, hintText: AppHelper.translate('enter_email').toSentenceCase()),
              ),
              SizedBox(height: kSpacing),
              DynamicButton(
                backgroundColor: Theme.of(context).colorScheme.primary,
                hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                onTap: () async {
                  if (_inviteEmailController.text.isNotEmpty) {
                    await _controller.inviteStudent(context, _inviteEmailController.text);
                    _inviteEmailController.clear();
                  }
                },
                builder: (isHovered) => Text(
                  AppHelper.translate('send_invite').toTitleCase(),
                  style: Theme.of(context).textTheme.bodyMedium!.copyWith(color: Colors.white, fontSize: 13),
                ),
              ),
              SizedBox(height: kSpacing),
            ],
          ),
        ),
      ),
    );
  }
}
