import 'dart:async';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart' show ViewQuestionContent;
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/quiz_taking_controller.dart';

class SubjectiveQuestionQuizStart extends StatefulWidget {
  final QuizTakingController controller;
  final QuestionModel question;
  const SubjectiveQuestionQuizStart({super.key, required this.question, required this.controller});

  @override
  State<SubjectiveQuestionQuizStart> createState() => _SubjectiveQuestionQuizStartState();
}

class _SubjectiveQuestionQuizStartState extends State<SubjectiveQuestionQuizStart> {
  TextEditingController answerController = TextEditingController();
  Timer? _debounce;
  bool isUploading = false;

  XFile? fileImage;
  String fileUrl = '';

  @override
  void initState() {
    super.initState();
    initData();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void initData() async {
    QuizResultAnswerModel? answer = widget.controller.listAnswer.firstWhereOrNull((element) => element.questionId == widget.question.id);
    if (answer == null) return;

    setState(() {
      answerController.text = answer.subjectiveAnswer ?? '';
      fileUrl = answer.answerFile ?? '';
    });
  }

  void _onTextChanged() {
    if (_debounce?.isActive ?? false) _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      widget.controller.selectSubjectiveAnswer(subjectiveAnswer: answerController.text, subjectiveFile: fileUrl, question: widget.question);
    });
  }

  Future<void> uploadImage() async {
    if (isUploading) return;

    setState(() => isUploading = true);
    if (fileImage == null) return;

    try {
      TaskSnapshot? uploadTask = await StorageService.uploadFile(file: fileImage!, path: 'quiz_answer', contentType: 'image/jpeg');
      if (uploadTask != null) {
        fileUrl = await uploadTask.ref.getDownloadURL();

        // Save to controller immediately after upload
        widget.controller.selectSubjectiveAnswer(subjectiveAnswer: answerController.text, subjectiveFile: fileUrl, question: widget.question);

        setState(() {
          fileUrl;
          fileImage = null; // Clear local file to show URL version
        });

        if (mounted) AppSnackbar.success(context, 'Image uploaded successfully');
      }
    } catch (e) {
      if (mounted) AppSnackbar.error(context, 'Upload failed');
    } finally {
      if (mounted) setState(() => isUploading = false);
    }
  }

  void _showImagePicker() {
    AppModal.show(
      context: context,
      barrierDismissible: true,
      builder: (pickerContext) {
        return Container(
          width: 300,
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppHelper.translate("upload_image"),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildPickerOption(
                    icon: Remix.camera_line,
                    label: 'Camera',
                    onTap: () async {
                      Navigator.pop(pickerContext);
                      var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);

                      print('get image $getImage');
                      if (getImage == null) return;
                      setState(() => fileImage = getImage);
                    },
                  ),
                  _buildPickerOption(
                    icon: Remix.gallery_line,
                    label: 'Gallery',
                    onTap: () async {
                      Navigator.pop(pickerContext);
                      var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
                      if (getImage == null) return;
                      setState(() => fileImage = getImage);
                    },
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPickerOption({required IconData icon, required String label, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 100,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          children: [
            Icon(icon, size: 32, color: Theme.of(context).primaryColor),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(), // <-- ADD TAP DETECTOR
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag, // <-- ADD SCROLL TO DISMISS
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- Question Content ---
            ViewQuestionContent(question: widget.question),

            const SizedBox(height: 24),
            Divider(height: 1, color: Theme.of(context).dividerColor),
            const SizedBox(height: 24),

            // --- Answer Input ---
            Text(
              AppHelper.translate("type_your_answer"),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Colors.grey,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: answerController,
              maxLines: 8,
              minLines: 4,
              decoration:
                  AppDecoration.customInputDecoration(
                    context,
                    hintText: "Write your answer here...",
                  ).copyWith(
                    filled: true,
                    fillColor: Theme.of(context).cardColor,
                    contentPadding: const EdgeInsets.all(16),
                  ),
              style: AppDecoration.inputTextStyle(context),
              onChanged: (value) => _onTextChanged(),
            ),

            // --- Attachment Section ---
            if (widget.question.subjectiveAllowFileUpload ?? false) ...[
              const SizedBox(height: 32),
              Text(
                AppHelper.translate("attachment_optional"),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.grey,
                  fontStyle: FontStyle.italic,
                ),
              ),
              const SizedBox(height: 12),
              _buildAttachmentZone(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAttachmentZone() {
    bool hasFile = fileImage != null;
    bool hasUrl = fileUrl.isNotEmpty;
    bool showUploadButton = hasFile && !isUploading;

    return Column(
      children: [
        // 1. Image Preview Area
        InkWell(
          onTap: _showImagePicker,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: double.infinity,
            height: 200,
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: (hasFile || hasUrl) ? Theme.of(context).primaryColor.withOpacity(0.5) : Theme.of(context).dividerColor,
                width: (hasFile || hasUrl) ? 2 : 1,
                style: (hasFile || hasUrl) ? BorderStyle.solid : BorderStyle.solid,
              ),
            ),
            child: (hasFile || hasUrl)
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(14), // slightly less than container
                    child: Stack(
                      children: [
                        // The Image
                        Positioned.fill(
                          child: ImageFieldWidget(
                            width: double.infinity,
                            height: double.infinity,
                            borderRadius: 15,
                            imageUrl: fileUrl,
                            fileImage: fileImage,
                            onTap: _showImagePicker, // Allow re-tapping to change
                          ),
                        ),
                        // Change Button Overlay
                        Positioned(
                          bottom: 12,
                          right: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.6),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Remix.camera_switch_line, color: Colors.white, size: 14),
                                SizedBox(width: 6),
                                Text(
                                  AppHelper.translate("change_label"),
                                  style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        ),
                        // Uploading Indicator Overlay
                        if (isUploading)
                          Container(
                            color: Colors.black.withOpacity(0.4),
                            child: const Center(
                              child: LoadingAnimationWidget(),
                            ),
                          ),
                      ],
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Remix.upload_cloud_2_line, size: 48, color: Colors.grey.shade400),
                      const SizedBox(height: 12),
                      Text(
                        AppHelper.translate("tap_to_upload_image"),
                        style: TextStyle(color: Colors.grey.shade600, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
          ),
        ),

        // 2. Upload Action Button (Only visible when file selected but not uploaded)
        if (showUploadButton) ...[
          const SizedBox(height: 16),
          DynamicButton(
            onTap: uploadImage,

            backgroundColor: AppTheme.primaryGradient.colors.first,
            builder: (isHovered) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Remix.upload_2_line, color: Colors.white, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate("upload_image"),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }
}
