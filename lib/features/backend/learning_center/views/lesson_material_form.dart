import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/learning_center/controllers/learning_center_detail_controller.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';

class LessonMaterialForm extends StatefulWidget {
  final LearningCenterDetailController controller;

  const LessonMaterialForm({super.key, required this.controller});

  @override
  State<LessonMaterialForm> createState() => _LessonMaterialFormState();
}

class _LessonMaterialFormState extends State<LessonMaterialForm> {
  final isLinkMode = ValueNotifier<bool>(true); // true: link mode, false: upload mode
  final uploadProgress = ValueNotifier<double?>(null); // null: not uploading, 0.0-1.0: upload progress

  @override
  void dispose() {
    isLinkMode.dispose();
    uploadProgress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 16,
        right: 16,
        top: 16,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(kBorderRadius)),
      ),
      child: SingleChildScrollView(
        child: ValueListenableBuilder<bool>(
          valueListenable: isLinkMode,
          builder: (context, linkMode, child) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('add_material').toSentenceCase(),
                  style: Theme.of(context).textTheme.bodySmall!.copyWith(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                SizedBox(height: kSpacing),
                FormBuilderTextField(
                  name: 'material_title',
                  controller: widget.controller.materialTitleController,
                  style: AppDecoration.inputTextStyle(context),
                  decoration: AppDecoration.customInputDecoration(context, hintText: AppHelper.translate('title').toSentenceCase()),
                ),
                SizedBox(height: kSpacing),
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(kBorderRadius),
                  ),
                  child: ToggleButtons(
                    isSelected: [linkMode, !linkMode],
                    onPressed: (index) {
                      isLinkMode.value = index == 0;
                    },
                    constraints: const BoxConstraints(minWidth: 100.0, minHeight: 40.0),
                    borderRadius: BorderRadius.circular(kBorderRadius),
                    renderBorder: false,
                    fillColor: Theme.of(context).colorScheme.primary,
                    selectedColor: Colors.white,
                    color: Theme.of(context).colorScheme.onSurface,
                    children: [
                      Text(AppHelper.translate('link').toSentenceCase()),
                      Text(AppHelper.translate('file').toSentenceCase()),
                    ],
                  ),
                ),
                SizedBox(height: kSpacing),
                if (linkMode) ...[
                  FormBuilderTextField(
                    name: 'material_url',
                    controller: widget.controller.materialUrlController,
                    style: AppDecoration.inputTextStyle(context),
                    decoration: AppDecoration.customInputDecoration(context, hintText: AppHelper.translate('material_url').toSentenceCase()),
                  ),
                  SizedBox(height: 16),
                  DynamicButton(
                    onTap: () => widget.controller.addMaterial(context, url: widget.controller.materialUrlController.text).then((_) => Navigator.pop(context)),
                    builder: (isHovered) => Text(
                      AppHelper.translate('add_link').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodySmall!.copyWith(fontWeight: FontWeight.w600, color: Colors.white, fontSize: 13),
                    ),
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                  ),
                ],
                if (!linkMode) ...[
                  ValueListenableBuilder<double?>(
                    valueListenable: uploadProgress,
                    builder: (context, progress, child) {
                      return Column(
                        children: [
                          if (progress == null) ...[
                            DynamicButton(
                              onTap: () async {
                                final PlatformFile? file = await StorageService.pickFile(
                                  allowedType: ['pdf'],
                                );
                                if (file != null && context.mounted) {
                                  uploadProgress.value = 0.0; // Start upload
                                  // Simulate progress (replace with actual progress if available)
                                  for (double i = 0.1; i <= 1.0; i += 0.1) {
                                    await Future.delayed(const Duration(milliseconds: 300));
                                    if (!context.mounted) return;
                                    uploadProgress.value = i;
                                  }
                                  await widget.controller.addMaterial(context, file: file);
                                  uploadProgress.value = null;
                                  if (context.mounted) Navigator.pop(context);
                                }
                              },
                              builder: (isHovered) => Text(
                                AppHelper.translate('upload_file').toSentenceCase(),
                                style: Theme.of(context).textTheme.bodySmall!.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: Colors.white,
                                ),
                              ),
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              hoverColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
                            ),
                          ],
                          if (progress != null) ...[
                            SizedBox(height: 16),
                            LinearProgressIndicator(value: progress),
                            SizedBox(height: 8),
                            Text(
                              AppHelper.translate('uploading').toSentenceCase() + ': ${(progress * 100).toStringAsFixed(0)}%',
                              style: Theme.of(context).textTheme.bodySmall!.copyWith(fontSize: 13),
                            ),
                          ],
                        ],
                      );
                    },
                  ),
                ],
                SizedBox(height: kSpacing),
              ],
            );
          },
        ),
      ),
    );
  }
}
