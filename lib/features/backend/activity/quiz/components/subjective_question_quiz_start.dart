import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/quiz_result_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/view_question_content.dart' show ViewQuestionContent;
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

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
    // TODO: implement dispose
    _debounce?.cancel();
    super.dispose();
  }

  void initData() async {
    ExamResultAnswerModel? answer = widget.controller.listAnswer.firstWhereOrNull((element) => element.questionId == widget.question.id);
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
    TaskSnapshot? uploadTask = await StorageService.uploadFile(file: fileImage!, path: 'quiz_answer', contentType: 'image/jpeg');
    if (uploadTask != null) {
      fileUrl = await uploadTask.ref.getDownloadURL();
    }

    widget.controller.selectSubjectiveAnswer(subjectiveAnswer: answerController.text, subjectiveFile: fileUrl, question: widget.question);
    setState(() {
      isUploading = false;
      fileUrl;
      fileImage = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        ViewQuestionContent(question: widget.question),
        Divider(height: kSpacing * 3, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
        TextField(
          controller: answerController,
          maxLines: 4,
          decoration: AppDecoration.customInputDecoration(
            context,
            //labelText: AppHelper.translate('answer').toTitleCase(),
            hintText: AppHelper.translate('type_your_answer').toTitleCase(),
          ),
          style: AppDecoration.inputTextStyle(context),
          onChanged: (value) => _onTextChanged(),
        ),
        if (widget.question.subjectiveAllowFileUpload ?? false) _buildImageField(),
      ],
    );
  }

  Widget _buildImageField() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Column(
      children: [
        ImageFieldWidget(
          imageUrl: fileUrl,
          fileImage: fileImage,
          onTap: () {
            AppModal.show(
              context: context,
              barrierDismissible: true,
              builder: (context) {
                return Container(
                  padding: const EdgeInsets.all(15),
                  width: 110,
                  height: 110,
                  color: Theme.of(context).cardColor,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Column(
                        children: [
                          IconButton(
                            onPressed: () async {
                              Navigator.pop(context);
                              var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
                              if (getImage == null) return;
                              setState(() => fileImage = getImage);
                            },
                            icon: const Icon(Remix.camera_line),
                            iconSize: 28,
                          ),
                          Text(AppHelper.translate('camera').toTitleCase()),
                        ],
                      ),
                      Column(
                        children: [
                          IconButton(
                            onPressed: () async {
                              Navigator.pop(context);
                              var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
                              if (getImage == null) return;
                              setState(() => fileImage = getImage);
                            },
                            icon: const Icon(Remix.gallery_line),
                            iconSize: 28,
                          ),
                          Text(AppHelper.translate('gallery').toTitleCase()),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        ),
        const SizedBox(height: 10),
        if (fileImage != null)
          DynamicButton(
            onTap: uploadImage,
            builder: (isHovered) {
              return Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(AppHelper.translate('upload').toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white)),
                  const Icon(Remix.upload_cloud_2_fill, color: Colors.white),
                ],
              );
            },
            backgroundColor: Theme.of(context).primaryColor,
            hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
          ),
      ],
    ),
  );
}
