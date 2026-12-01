import 'dart:async';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/public_question/public_question_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_public_question_content.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/competition_player_controller.dart';

class SubjectiveQuestionCompetitionPlayer extends StatefulWidget {
  final CompetitionPlayerController controller;
  final PublicQuestionModel question;

  const SubjectiveQuestionCompetitionPlayer({
    super.key,
    required this.question,
    required this.controller,
  });

  @override
  State<SubjectiveQuestionCompetitionPlayer> createState() => _SubjectiveQuestionCompetitionPlayerState();
}

class _SubjectiveQuestionCompetitionPlayerState extends State<SubjectiveQuestionCompetitionPlayer> {
  final TextEditingController answerController = TextEditingController();
  Timer? _debounce;
  bool isUploading = false;
  XFile? fileImage;
  String fileUrl = '';

  final Color _primarySoft = const Color(0xFF6A82FB);

  @override
  void initState() {
    super.initState();
    initData();
  }

  @override
  void dispose() {
    if (_debounce?.isActive ?? false) {
      _debounce?.cancel();
      widget.controller.answerSubjective(
        widget.question.id,
        answerController.text,
        fileUrl: fileUrl,
      );
    }
    answerController.dispose();
    super.dispose();
  }

  void initData() {
    final answerModel = widget.controller.getAnswerForQuestion(widget.question.id);
    if (answerModel != null) {
      answerController.text = answerModel.subjectiveAnswer;
      fileUrl = answerModel.answerFile;
    }
  }

  void _onTextChanged() {
    if (_debounce?.isActive ?? false) _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      if (!mounted) return;
      widget.controller.answerSubjective(
        widget.question.id,
        answerController.text,
        fileUrl: fileUrl,
      );
    });
  }

  Future<void> uploadImage() async {
    if (isUploading || fileImage == null) return;
    setState(() => isUploading = true);

    try {
      final TaskSnapshot? uploadTask = await StorageService.uploadFile(
        file: fileImage!,
        path: 'competition_answers',
        contentType: 'image/jpeg',
      );
      if (uploadTask != null) {
        fileUrl = await uploadTask.ref.getDownloadURL();

        widget.controller.answerSubjective(
          widget.question.id,
          answerController.text,
          fileUrl: fileUrl,
        );

        if (mounted) {
          setState(() {
            fileImage = null;
          });
          AppSnackbar.success(context, AppHelper.translate("data_fragment_uploaded_securely"));
        }
      }
    } catch (e) {
      if (mounted) AppSnackbar.error(context, 'Upload sequence failed.');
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
                AppHelper.translate("upload_image_fragment"),
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildPickerOption(
                    icon: Remix.camera_line,
                    label: 'Camera',
                    onTap: () async {
                      Navigator.of(pickerContext).pop();
                      final getImage = await StorageService.getImage(
                        source: ImageSource.camera,
                        context: context,
                      );
                      if (getImage != null && mounted) setState(() => fileImage = getImage);
                    },
                  ),
                  _buildPickerOption(
                    icon: Remix.gallery_line,
                    label: 'Gallery',
                    onTap: () async {
                      Navigator.of(pickerContext).pop();
                      final getImage = await StorageService.getImage(
                        source: ImageSource.gallery,
                        context: context,
                      );
                      if (getImage != null && mounted) setState(() => fileImage = getImage);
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
        width: 100,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 28, color: _primarySoft),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(ResponsiveBuilder.isMobile(context) ? 16 : 24),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: _primarySoft.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    PublicQuestionModel.questionTypeText(widget.question.questionType) ?? 'Subjective',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: _primarySoft,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                Text(
                  '${widget.question.mark?.toInt() ?? 10}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).disabledColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            RepaintBoundary(
              child: ViewPublicQuestionContent(question: widget.question),
            ),
            const SizedBox(height: 24),
            Divider(height: 1, color: Theme.of(context).dividerColor.withOpacity(0.5)),
            const SizedBox(height: 24),
            Text(
              AppHelper.translate("input_data_parameters"),
              style: TextStyle(
                color: Theme.of(context).disabledColor,
                fontSize: 11,
                fontStyle: FontStyle.italic,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: answerController,
              maxLines: 8,
              minLines: 4,
              onChanged: (value) => _onTextChanged(),
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: AppHelper.translate("enter_tactical_findings_hint"),
                hintStyle: TextStyle(color: Theme.of(context).disabledColor, fontSize: 13),
                filled: true,
                fillColor: isDark ? Colors.black.withOpacity(0.2) : _primarySoft.withOpacity(0.03),
                contentPadding: const EdgeInsets.all(16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.5)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.5)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: _primarySoft.withOpacity(0.5)),
                ),
              ),
            ),
            if (widget.question.subjectiveAllowFileUpload ?? false) ...[
              const SizedBox(height: 32),
              Text(
                AppHelper.translate("evidence_attachment_optional"),
                style: TextStyle(
                  color: Theme.of(context).disabledColor,
                  fontSize: 11,
                  fontStyle: FontStyle.italic,
                ),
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
            height: 180,
            decoration: BoxDecoration(
              color: isDark ? Colors.black.withOpacity(0.2) : _primarySoft.withOpacity(0.03),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: (hasFile || hasUrl) ? _primarySoft.withOpacity(0.5) : Theme.of(context).dividerColor.withOpacity(0.5),
                width: 1.5,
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
                            borderRadius: 15,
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
                              color: Colors.black.withOpacity(0.7),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Remix.camera_switch_line, color: Colors.white, size: 12),
                                const SizedBox(width: 6),
                                Text(
                                  AppHelper.translate("replace_caps"),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (isUploading)
                          Container(
                            color: Colors.black.withOpacity(0.6),
                            child: const Center(child: LoadingAnimationWidget()),
                          ),
                      ],
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Remix.upload_cloud_2_line,
                        size: 40,
                        color: Theme.of(context).disabledColor,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        AppHelper.translate("tap_to_transmit_visual_data"),
                        style: TextStyle(
                          color: Theme.of(context).disabledColor,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
        if (showUploadButton) ...[
          const SizedBox(height: 16),
          SizedBox(
            height: 40,
            child: ElevatedButton.icon(
              onPressed: uploadImage,
              icon: const Icon(Remix.upload_2_line, size: 16),
              label: Text(
                AppHelper.translate("encrypt_upload"),
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.5,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primarySoft,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
