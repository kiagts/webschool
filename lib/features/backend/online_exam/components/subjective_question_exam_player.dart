import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/online_exam/exam_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart' show ViewQuestionContent;
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/exam_player_controller.dart';

class SubjectiveQuestionExamPlayer extends StatefulWidget {
  final ExamPlayerController controller;
  final QuestionModel question;

  const SubjectiveQuestionExamPlayer({
    super.key,
    required this.question,
    required this.controller,
  });

  @override
  State<SubjectiveQuestionExamPlayer> createState() => _SubjectiveQuestionExamPlayerState();
}

class _SubjectiveQuestionExamPlayerState extends State<SubjectiveQuestionExamPlayer> {
  final TextEditingController answerController = TextEditingController();
  final FocusNode _editorFocusNode = FocusNode();

  /// Isolates character count updates so typing never triggers full widget rebuilds.
  late final ValueNotifier<int> _charCountNotifier;
  final ValueNotifier<bool> _isFocusedNotifier = ValueNotifier<bool>(false);

  Timer? _debounce;
  bool isUploading = false;

  XFile? fileImage;
  String fileUrl = '';

  @override
  void initState() {
    super.initState();
    _charCountNotifier = ValueNotifier<int>(0);
    _editorFocusNode.addListener(_onFocusChange);
    initData();
  }

  void _onFocusChange() {
    if (_isFocusedNotifier.value != _editorFocusNode.hasFocus) {
      _isFocusedNotifier.value = _editorFocusNode.hasFocus;
    }
  }

  @override
  void didUpdateWidget(covariant SubjectiveQuestionExamPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.id != widget.question.id) {
      if (_debounce?.isActive ?? false) {
        _debounce?.cancel();
        widget.controller.selectSubjectiveAnswer(
          subjectiveAnswer: answerController.text,
          subjectiveFile: fileUrl,
          question: oldWidget.question,
        );
      }
      initData();
    }
  }

  @override
  void dispose() {
    if (_debounce?.isActive ?? false) {
      _debounce?.cancel();
      final pendingText = answerController.text;
      final pendingUrl = fileUrl;
      final targetQuestion = widget.question;
      widget.controller.selectSubjectiveAnswer(
        subjectiveAnswer: pendingText,
        subjectiveFile: pendingUrl,
        question: targetQuestion,
      );
    }
    _editorFocusNode.removeListener(_onFocusChange);
    _editorFocusNode.dispose();
    _charCountNotifier.dispose();
    _isFocusedNotifier.dispose();
    answerController.dispose();
    super.dispose();
  }

  void initData() {
    final ExamResultAnswerModel? answer = widget.controller.getAnswerForQuestion(widget.question.id);
    answerController.text = answer?.subjectiveAnswer ?? '';
    _charCountNotifier.value = answerController.text.trim().length;
    fileUrl = answer?.answerFile ?? '';
    fileImage = null;
  }

  void _onTextChanged(String value) {
    final int trimmedLen = value.trim().length;
    if (_charCountNotifier.value != trimmedLen) {
      _charCountNotifier.value = trimmedLen;
    }
    if (_debounce?.isActive ?? false) _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      widget.controller.selectSubjectiveAnswer(
        subjectiveAnswer: answerController.text,
        subjectiveFile: fileUrl,
        question: widget.question,
      );
    });
  }

  Future<void> uploadImage() async {
    if (isUploading || fileImage == null) return;

    setState(() => isUploading = true);

    try {
      final TaskSnapshot? uploadTask = await StorageService.uploadFile(
        file: fileImage!,
        path: 'exam_answer',
        contentType: 'image/jpeg',
      );
      if (uploadTask != null) {
        fileUrl = await uploadTask.ref.getDownloadURL();

        widget.controller.selectSubjectiveAnswer(
          subjectiveAnswer: answerController.text,
          subjectiveFile: fileUrl,
          question: widget.question,
        );

        if (mounted) {
          setState(() {
            fileImage = null;
          });
          AppSnackbar.success(context, AppHelper.translate("image_uploaded_successfully"));
        }
      }
    } catch (e) {
      if (mounted) AppSnackbar.error(context, AppHelper.translate("upload_failed"));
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
          width: 310,
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 20),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                AppHelper.translate("upload_image"),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildPickerOption(
                    icon: Remix.camera_line,
                    label: AppHelper.translate("camera"),
                    onTap: () async {
                      Navigator.of(pickerContext).pop();
                      final getImage = await StorageService.getImage(
                        source: ImageSource.camera,
                        context: context,
                      );
                      if (getImage == null || !mounted) return;
                      setState(() => fileImage = getImage);
                    },
                  ),
                  _buildPickerOption(
                    icon: Remix.gallery_line,
                    label: AppHelper.translate("gallery"),
                    onTap: () async {
                      Navigator.of(pickerContext).pop();
                      final getImage = await StorageService.getImage(
                        source: ImageSource.gallery,
                        context: context,
                      );
                      if (getImage == null || !mounted) return;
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

  Widget _buildPickerOption({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 110,
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.15)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 28, color: Theme.of(context).primaryColor),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = AppTheme.primaryGradient.colors.first;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RepaintBoundary(
              child: ViewQuestionContent(question: widget.question),
            ),
            const SizedBox(height: 24),
            Container(
              height: 1,
              color: isDark ? Colors.white.withOpacity(0.06) : Colors.black.withOpacity(0.06),
            ),
            const SizedBox(height: 20),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Icon(EvaIcons.edit2Outline, size: 16, color: primaryColor),
                    const SizedBox(width: 8),
                    Text(
                      AppHelper.translate("type_your_answer"),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.65),
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
                // Isolated character counter (0 full-screen rebuilds on keystrokes)
                ValueListenableBuilder<int>(
                  valueListenable: _charCountNotifier,
                  builder: (context, charCount, _) {
                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$charCount ${AppHelper.translate("characters_label")}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            ValueListenableBuilder<bool>(
              valueListenable: _isFocusedNotifier,
              builder: (context, isFocused, child) {
                return AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  transformAlignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.001)
                    ..translate(0.0, isFocused ? -1.5 : 0.0),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: isFocused
                        ? [
                            BoxShadow(
                              color: primaryColor.withOpacity(isDark ? 0.14 : 0.08),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ]
                        : null,
                  ),
                  child: child,
                );
              },
              child: TextField(
                controller: answerController,
                focusNode: _editorFocusNode,
                maxLines: 8,
                minLines: 5,
                decoration:
                    AppDecoration.customInputDecoration(
                      context,
                      hintText: AppHelper.translate("write_your_answer_here"),
                    ).copyWith(
                      filled: true,
                      fillColor: isDark ? const Color(0xFF1E222B) : const Color(0xFFF9FAFC),
                      contentPadding: const EdgeInsets.all(16),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.08),
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: primaryColor, width: 1.5),
                      ),
                    ),
                style: AppDecoration.inputTextStyle(context),
                onChanged: _onTextChanged,
              ),
            ),
            if (widget.question.subjectiveAllowFileUpload ?? false) ...[
              const SizedBox(height: 28),
              Row(
                children: [
                  Icon(EvaIcons.attach2Outline, size: 16, color: primaryColor),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate("attachment_optional"),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.65),
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildAttachmentZone(isDark),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAttachmentZone(bool isDark) {
    final bool hasFile = fileImage != null;
    final bool hasUrl = fileUrl.isNotEmpty;
    final bool showUploadButton = hasFile && !isUploading;

    return Column(
      children: [
        InkWell(
          onTap: _showImagePicker,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: double.infinity,
            height: 190,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E222B) : const Color(0xFFF9FAFC),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: (hasFile || hasUrl) ? Theme.of(context).primaryColor.withOpacity(0.5) : (isDark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.08)),
                width: (hasFile || hasUrl) ? 1.6 : 1,
              ),
            ),
            child: (hasFile || hasUrl)
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ImageFieldWidget(
                            width: double.infinity,
                            height: double.infinity,
                            borderRadius: 14,
                            imageUrl: fileUrl,
                            fileImage: fileImage,
                            onTap: _showImagePicker,
                          ),
                        ),
                        Positioned(
                          bottom: 12,
                          right: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.black.withOpacity(0.65),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Remix.camera_switch_line, color: Colors.white, size: 14),
                                const SizedBox(width: 6),
                                Text(
                                  AppHelper.translate("change_label"),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (isUploading)
                          Container(
                            color: Colors.black.withOpacity(0.45),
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
                      Icon(Remix.upload_cloud_2_line, size: 42, color: Colors.grey.shade400),
                      const SizedBox(height: 10),
                      Text(
                        AppHelper.translate("tap_to_upload_image"),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.55),
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        if (showUploadButton) ...[
          const SizedBox(height: 14),
          DynamicButton(
            onTap: uploadImage,
            backgroundColor: AppTheme.primaryGradient.colors.first,
            builder: (isHovered) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Remix.upload_2_line, color: Colors.white, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate("upload_image"),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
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
