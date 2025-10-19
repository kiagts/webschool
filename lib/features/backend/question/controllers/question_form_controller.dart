import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/api_helper.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class QuestionFormController extends GetxController {
  final QuestionModel? question;
  final BuildContext context;
  QuestionFormController({this.question, required this.context});

  UserModel? get user => Get.find<UserController>().userData.value;
  UserController userController = Get.find();
  final dbRefs = Get.find<FirestoreReferences>();
  final QuillController quillController = QuillController.basic();
  final questionType = Rxn<QuestionType>();
  final questionGroup = Rxn<QuestionGroupModel>();

  final mcqOptions = RxList<McqOptionModel>([]);
  final mcqOptionsText = RxMap<String, TextEditingController>();
  final TextEditingController mark = TextEditingController();
  final TextEditingController timer = TextEditingController();
  final TextEditingController explanation = TextEditingController();
  TextEditingController crossWordAnswerController = TextEditingController();
  TextEditingController subjectiveAnswerController = TextEditingController();
  final crossWordGrid = RxDouble(5);
  final crossWordAnswer = RxList<String>([]);
  final mcqBestAnswer = RxList<String>([]);

  final subjectiveAutoValidate = RxBool(false);
  final subjectiveAnswer = RxList<String>([]);
  final subjectiveAllowFileUpload = RxBool(false);

  final fileImage = Rxn<XFile>();
  final isLoading = RxBool(false);
  final pickedFile = Rxn<PlatformFile>();
  final questionContent = RxList<dynamic>([]);
  final entryType = RxnString();
  final savingContent = RxBool(false);

  TextEditingController videoUrlText = TextEditingController();
  final validVideoUrl = RxnString();
  final validatingVideo = RxBool(false);
  final isVideoValid = RxnBool();
  final videoDuration = RxnString();
  final selectedTeacher = Rxn<UserModel>();

  @override
  void onReady() {
    initValueEditForm();
    super.onReady();
  }

  Future<void> saveContent() async {
    if (savingContent.value) return;

    savingContent.value = true;

    if (entryType.value == 'text') {
      if (quillController.document.toPlainText().isEmpty) {
        AppSnackbar.error(context, AppHelper.translate('text_must_not_empty'));
        savingContent.value = false;
        return;
      }
      questionContent.add({'type': 'text', 'data': AppHelper.jsonEncodeHelper(quillController.document.toDelta().toJson())});
      quillController.document = Document();
      entryType.value = null;
    } else if (entryType.value == 'image') {
      if (fileImage.value == null) {
        AppSnackbar.error(context, AppHelper.translate('image_not_selected'));
        savingContent.value = false;
        return;
      }
      String imageUrl = await uploadImage();
      if (imageUrl.isNotEmpty) {
        questionContent.add({'type': 'image', 'data': imageUrl});
        fileImage.value = null;
        entryType.value = null;
      }
    } else if (entryType.value == 'audio') {
      if (pickedFile.value == null) {
        AppSnackbar.error(context, AppHelper.translate('audio_not_selected'));
        savingContent.value = false;
        return;
      }
      String audioUrl = await uploadAudio();
      if (audioUrl.isNotEmpty) {
        String audioName = pickedFile.value?.name ?? '';
        int audioSize = pickedFile.value?.size ?? 0;
        questionContent.add({'type': 'audio', 'data': audioUrl, 'name': audioName, 'size': audioSize});
        pickedFile.value = null;
        entryType.value = null;
      }
    } else if (entryType.value == 'youtube') {
      if ((isVideoValid.value ?? false) == false) {
        AppSnackbar.error(context, AppHelper.translate('please_validate_video_link'));
        savingContent.value = false;
        return;
      }
      questionContent.add({'type': 'youtube', 'data': validVideoUrl.value, 'duration': videoDuration.value});
      isVideoValid.value = null;
      videoDuration.value = null;
      videoUrlText.text = '';
      entryType.value = null;
    }

    savingContent.value = false;
  }

  Future<void> validateVideoUrl() async {
    validatingVideo.value = true;
    String? duration = await ApiHelper.getVideoDuration(videoUrl: videoUrlText.text.trim());
    validatingVideo.value = false;

    if (duration == null) {
      isVideoValid.value = false;
      return;
    }

    validVideoUrl.value = videoUrlText.text.trim();
    videoDuration.value = duration;
    isVideoValid.value = true;
  }

  Future<void> saveData(BuildContext context) async {
    if (isLoading.value) return;

    if (questionContent.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('question_content_must_not_empty'));
      return;
    }

    if (questionType.value == null || double.tryParse(mark.text) == null || (user?.role == 'admin' && selectedTeacher.value == null)) {
      AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return;
    }

    isLoading.value = true;

    if (questionType.value == QuestionType.mcqSingleAnswer || questionType.value == QuestionType.mcqMultipleAnswer) {
      mcqOptions.assignAll(
        mcqOptions.map((element) {
          element.text = mcqOptionsText[element.id]?.text ?? element.text;
          return element;
        }).toList(),
      );
      if (mcqOptions.where((p0) => p0.text?.isNotEmpty ?? false).isEmpty) {
        AppSnackbar.error(context, AppHelper.translate('option_is_empty'));
        isLoading.value = false;
        return;
      }
      if (mcqBestAnswer.isEmpty) {
        AppSnackbar.error(context, AppHelper.translate('answer_is_empty'));
        isLoading.value = false;
        return;
      }
    }

    if (questionType.value == QuestionType.crossWord && crossWordAnswer.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('answer_is_empty'));
      isLoading.value = false;
      return;
    }

    if (question == null) {
      await addData(context);
    } else {
      await updateData(context);
    }
  }

  Future<void> addData(BuildContext context) async {
    DocumentReference ref = dbRefs.questionRef.doc();
    QuestionModel data = QuestionModel(
      id: ref.id,
      questionContent: questionContent,
      questionType: questionType.value,
      authorId: selectedTeacher.value?.id ?? user?.id,
      authorisedUsers: [selectedTeacher.value?.id ?? user?.id],
      groupId: questionGroup.value?.id ?? '',
      mark: double.tryParse(mark.text) ?? 0,
      mcqAnswers: mcqBestAnswer,
      crosswordGrid: crossWordGrid.value.toInt(),
      crosswordAnswers: crossWordAnswer,
      subjectivePossibleAnswers: subjectiveAnswer,
      subjectiveAutoValidate: subjectiveAutoValidate.value,
      subjectiveAllowFileUpload: subjectiveAllowFileUpload.value,
      mcqOptions: mcqOptions,
      timer: int.tryParse(timer.text),
      explanation: explanation.text,
    );
    await ref.set(data.toFirestore(), SetOptions(merge: true));
    isLoading.value = false;
    if (context.mounted) Navigator.pop(context, data);
  }

  Future<void> updateData(BuildContext context) async {
    DocumentReference ref = dbRefs.questionRef.doc(question!.id);
    QuestionModel data = QuestionModel(
      id: ref.id,
      questionContent: questionContent,
      questionType: questionType.value,
      authorId: selectedTeacher.value?.id ?? user?.id,
      authorisedUsers: {...(question?.authorisedUsers ?? []), selectedTeacher.value?.id ?? user?.id}.toList().cast<String?>(),
      groupId: questionGroup.value?.id ?? '',
      mark: double.tryParse(mark.text) ?? 0,
      mcqAnswers: mcqBestAnswer,
      crosswordGrid: crossWordGrid.value.toInt(),
      crosswordAnswers: crossWordAnswer,
      subjectivePossibleAnswers: subjectiveAnswer,
      subjectiveAutoValidate: subjectiveAutoValidate.value,
      subjectiveAllowFileUpload: subjectiveAllowFileUpload.value,
      mcqOptions: mcqOptions,
      createdAt: question!.createdAt,
      timer: int.tryParse(timer.text),
      explanation: explanation.text,
    );

    await ref.set(data.toFirestore(), SetOptions(merge: true));
    isLoading.value = false;
    if (context.mounted) Navigator.pop(context, data);
  }

  Future<void> initValueEditForm() async {
    if (question == null) return;
    questionType.value = question!.questionType;
    mark.text = '${question!.mark}';
    timer.text = '${question!.timer ?? ''}';
    mcqBestAnswer.value = question!.mcqAnswers ?? [];
    crossWordGrid.value = (question!.crosswordGrid ?? 5).toDouble();
    crossWordAnswer.value = question!.crosswordAnswers ?? [];
    subjectiveAnswer.value = question!.subjectivePossibleAnswers ?? [];
    subjectiveAutoValidate.value = question!.subjectiveAutoValidate ?? false;
    subjectiveAllowFileUpload.value = question!.subjectiveAllowFileUpload ?? false;
    explanation.text = question!.explanation ?? '';

    selectedTeacher.value = await UserService.getUserById(question!.authorId ?? 'xxx');

    // Load existing questionContent
    if (question!.questionContent != null && question!.questionContent!.isNotEmpty) {
      questionContent.value = question!.questionContent!;
    }

    // Load MCQ options
    if (question!.mcqOptions != null && question!.mcqOptions!.isNotEmpty) {
      mcqOptions.value = question!.mcqOptions!.map((e) {
        McqOptionModel option = e;
        mcqOptionsText[option.id!] = TextEditingController(text: option.text ?? '');
        return option;
      }).toList();
    }

    if (question!.groupId != null && question!.groupId!.isNotEmpty) {
      DocumentSnapshot doc = await dbRefs.questionGroupRef.doc(question!.groupId!).get();
      if (doc.exists) {
        questionGroup.value = QuestionGroupModel.fromFirestore(doc);
      }
    }
  }

  Future<String> uploadImage() async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = '.jpg';
    String uploadPath = 'question/$fileName$extension';
    TaskSnapshot? uploadTask = await StorageService.uploadFile(file: fileImage.value!, path: uploadPath, contentType: 'image/jpeg');
    if (uploadTask != null) {
      return await uploadTask.ref.getDownloadURL();
    }
    return '';
  }

  Future<String> uploadAudio() async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = pickedFile.value?.extension ?? '.mp3';
    String uploadPath = '${dbRefs.schoolId.value}/question/$fileName$extension';
    TaskSnapshot? uploadTask = await StorageService.uploadDocumentFile(file: pickedFile.value!, path: uploadPath, contentType: 'audio/mpeg');
    if (uploadTask != null) {
      return await uploadTask.ref.getDownloadURL();
    }
    return '';
  }
}
