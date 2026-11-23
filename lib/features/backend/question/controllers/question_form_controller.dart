import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';

// --- TAMBAHAN IMPORT MARKDOWN ---
import 'package:markdown_quill/markdown_quill.dart';
import 'package:markdown/markdown.dart' as md;
// --------------------------------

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
import 'package:word_search_safety/word_search_safety.dart';

// Class untuk menampung data kedalaman/hierarki folder
class QuestionFormFolderNode {
  final QuestionGroupModel group;
  final int depth;
  QuestionFormFolderNode(this.group, this.depth);
}

class QuestionFormController extends GetxController {
  final QuestionModel? question;
  final BuildContext context;
  final QuestionGroupModel? initialGroup;
  QuestionFormController({this.question, this.initialGroup, required this.context});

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

  // Inputs that invalidate ALL grids if changed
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

  // --- CROSSWORD PREVIEW VARIABLES ---
  final previewGrids = RxList<List<List<String>>>([]);
  final solvedLocationsList = RxList<List<WSLocation>>([]);
  final notFoundWordsList = RxList<List<String>>([]);

  final numVariations = RxInt(1);
  final currentVariationIndex = RxInt(0);
  final isGenerating = RxBool(false);

  bool _isLoadingData = false;

  final WordSearchSafety wordSearch = WordSearchSafety();
  // ------------------------------------------------------------

  // --- INLINE EDITING STATE FOR MCQ & EXPLANATION ---
  final RxString editingOptionId = ''.obs;
  final RxBool isEditingExplanation = false.obs;

  void toggleEditOption(String id) {
    if (editingOptionId.value == id) {
      editingOptionId.value = ''; // Close edit mode
    } else {
      editingOptionId.value = id; // Open edit mode
    }
  }

  void toggleEditExplanation() {
    isEditingExplanation.value = !isEditingExplanation.value;
  }
  // ------------------------------------------------------------

  // --- CONVERTER MARKDOWN ---
  late MarkdownToDelta _mdToDelta;
  late DeltaToMarkdown _deltaToMd;

  @override
  void onInit() {
    super.onInit();
    final mdDocument = md.Document(
      encodeHtml: false,
      extensionSet: md.ExtensionSet.gitHubFlavored,
    );
    _mdToDelta = MarkdownToDelta(markdownDocument: mdDocument);
    _deltaToMd = DeltaToMarkdown();
    ever<QuestionGroupModel?>(questionGroup, (group) {
      if (!_isLoadingData) {
        _syncTeacherFromGroup(group);
      }
    });
  }

  Future<void> _syncTeacherFromGroup(QuestionGroupModel? group) async {
    final String? folderAuthorId = group?.authorId;
    if (folderAuthorId == null || folderAuthorId.isEmpty) return;
    if (selectedTeacher.value?.id == folderAuthorId) return;

    final folderOwner = await UserService.getUserById(folderAuthorId);
    if (folderOwner != null && questionGroup.value?.id == group?.id) {
      selectedTeacher.value = folderOwner;
    }
  }

  @override
  void onReady() {
    initValueEditForm();
    ever(crossWordGrid, (_) => resetAndRegenerate());
    ever(crossWordAnswer, (_) => resetAndRegenerate());
    ever(numVariations, (_) => ensureVariationCount());
    super.onReady();
  }

  // ---> FUNGSI BARU: Ambil Hirarki Folder untuk Dropdown <---
  Future<List<QuestionFormFolderNode>> getAllPotentialParents() async {
    try {
      Query query = dbRefs.questionGroupRef;

      // Ambil folder milik author/teacher yang terpilih, atau milik user yang sedang login
      String targetAuthorId = selectedTeacher.value?.id ?? user?.id ?? 'xxx';
      if (user?.role == 'teacher' || targetAuthorId != 'xxx') {
        query = query.where('author_id', isEqualTo: targetAuthorId);
      }

      final snap = await query.get();
      List<QuestionGroupModel> allGroups = snap.docs.map((doc) => QuestionGroupModel.fromFirestore(doc)).toList();

      Map<String?, List<QuestionGroupModel>> childrenMap = {};
      for (var g in allGroups) {
        childrenMap.putIfAbsent(g.parentId, () => []).add(g);
      }

      List<QuestionFormFolderNode> result = [];
      void traverse(String? parentId, int depth) {
        final children = childrenMap[parentId] ?? [];
        children.sort((a, b) => (a.title ?? '').toLowerCase().compareTo((b.title ?? '').toLowerCase()));
        for (var child in children) {
          result.add(QuestionFormFolderNode(child, depth));
          traverse(child.id, depth + 1); // Rekursi untuk mencari child
        }
      }

      traverse(null, 0);
      return result;
    } catch (e) {
      debugPrint("Error fetching potential parents: $e");
      return [];
    }
  }

  void _clearPreviewData() {
    previewGrids.clear();
    solvedLocationsList.clear();
    notFoundWordsList.clear();
    currentVariationIndex.value = 0;
  }

  Future<void> resetAndRegenerate() async {
    if (_isLoadingData) return;
    _clearPreviewData();
    await ensureVariationCount();
  }

  Future<void> ensureVariationCount() async {
    if (_isLoadingData) return;
    if (crossWordAnswer.isEmpty) {
      _clearPreviewData();
      return;
    }

    int currentCount = previewGrids.length;
    int targetCount = numVariations.value;

    if (currentCount > targetCount) {
      previewGrids.removeRange(targetCount, currentCount);
      solvedLocationsList.removeRange(targetCount, currentCount);
      notFoundWordsList.removeRange(targetCount, currentCount);

      if (currentVariationIndex.value >= targetCount) {
        currentVariationIndex.value = targetCount > 0 ? targetCount - 1 : 0;
      }
      return;
    }

    if (currentCount == targetCount) return;

    isGenerating.value = true;
    await Future.delayed(const Duration(milliseconds: 50));

    int requestedSize = crossWordGrid.value.toInt();
    final WSSettings ws = WSSettings(
      width: requestedSize,
      height: requestedSize,
      orientations: List.from([
        WSOrientation.horizontal,
        WSOrientation.horizontalBack,
        WSOrientation.vertical,
        WSOrientation.verticalUp,
        WSOrientation.diagonal,
        WSOrientation.diagonalBack,
        WSOrientation.diagonalUp,
        WSOrientation.diagonalUpBack,
      ]),
    );

    for (int i = currentCount; i < targetCount; i++) {
      List<String> inputWords = List.from(crossWordAnswer)..shuffle();
      final WSNewPuzzle newPuzzle = wordSearch.newPuzzle(inputWords, ws);

      if (newPuzzle.puzzle != null) {
        int h = newPuzzle.puzzle!.length;
        int w = newPuzzle.puzzle!.isNotEmpty ? newPuzzle.puzzle![0].length : 0;

        if (h <= requestedSize && w <= requestedSize) {
          previewGrids.add(newPuzzle.puzzle!);
          final WSSolved solved = wordSearch.solvePuzzle(newPuzzle.puzzle!, crossWordAnswer.toList());
          solvedLocationsList.add(solved.found ?? []);
          notFoundWordsList.add(newPuzzle.errors ?? []);
        } else {
          _addEmptyFallback();
        }
      } else {
        _addEmptyFallback();
      }
    }

    if (previewGrids.isEmpty && targetCount > 0) {
      _addEmptyFallback();
    }

    isGenerating.value = false;
  }

  void _addEmptyFallback() {
    previewGrids.add([]);
    solvedLocationsList.add([]);
    notFoundWordsList.add(crossWordAnswer.toList());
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

      final delta = quillController.document.toDelta();
      String newMarkdown = _deltaToMd.convert(delta);

      newMarkdown = newMarkdown
          .replaceAll(r'\\', r'\')
          .replaceAll(r'\{', r'{')
          .replaceAll(r'\}', r'}')
          .replaceAll(r'\-', r'-')
          .replaceAll(r'\<', r'<')
          .replaceAll(r'\>', r'>')
          .replaceAll(r'\.', r'.')
          .replaceAll(r'\_', r'_')
          .replaceAll(r'\*', r'*')
          .replaceAll(r'\+', r'+')
          .replaceAll(r'\=', r'=')
          .replaceAll(r'\!', r'!');

      newMarkdown = newMarkdown.replaceAllMapped(
        RegExp(r'^( +|\t+)(?=\S)', multiLine: true),
        (match) {
          int spaceCount = match.group(1)!.replaceAll('\t', '    ').length;
          return '&nbsp;' * spaceCount;
        },
      );
      newMarkdown = newMarkdown.replaceAllMapped(RegExp(r'(\S)[ \t]*$', multiLine: true), (match) => '${match.group(1)}  ');
      newMarkdown = newMarkdown.replaceAll(RegExp(r'\n{3,}'), '\n\n&nbsp;\n\n');

      questionContent.add({'type': 'text', 'data': newMarkdown});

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

    final bool hasResolvedAuthor = selectedTeacher.value != null || (questionGroup.value?.authorId?.isNotEmpty ?? false);
    if (questionType.value == null || double.tryParse(mark.text) == null || (user?.role == 'admin' && !hasResolvedAuthor)) {
      AppSnackbar.error(context, AppHelper.translate('fill_required_field'));
      return;
    }

    isLoading.value = true;

    editingOptionId.value = '';
    isEditingExplanation.value = false;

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

  List<String> _getGridVariationsAsList() {
    if (questionType.value == QuestionType.crossWord && previewGrids.isNotEmpty) {
      return previewGrids.map((grid) => jsonEncode(grid)).toList();
    }
    return [];
  }

  Future<void> addData(BuildContext context) async {
    DocumentReference ref = dbRefs.questionRef.doc();
    final String? targetGroupId = (questionGroup.value?.id != null && questionGroup.value!.id.isNotEmpty) ? questionGroup.value!.id : null;
    final String? resolvedAuthorId = selectedTeacher.value?.id ?? ((questionGroup.value?.authorId?.isNotEmpty ?? false) ? questionGroup.value!.authorId : null) ?? user?.id;
    QuestionModel data = QuestionModel(
      id: ref.id,
      questionContent: questionContent,
      questionType: questionType.value,
      authorId: resolvedAuthorId,
      authorisedUsers: [resolvedAuthorId],
      groupId: targetGroupId,
      mark: double.tryParse(mark.text) ?? 0,
      mcqAnswers: mcqBestAnswer,
      crosswordGrid: crossWordGrid.value.toInt(),
      crosswordAnswers: crossWordAnswer,
      crosswordLayouts: _getGridVariationsAsList(),
      subjectivePossibleAnswers: subjectiveAnswer,
      subjectiveAutoValidate: subjectiveAutoValidate.value,
      subjectiveAllowFileUpload: subjectiveAllowFileUpload.value,
      mcqOptions: mcqOptions,
      createdAt: Timestamp.now(),
      timer: int.tryParse(timer.text),
      explanation: explanation.text,
    );
    await ref.set(data.toFirestore(), SetOptions(merge: true));
    isLoading.value = false;
    if (context.mounted) Navigator.pop(context, data);
  }

  Future<void> updateData(BuildContext context) async {
    DocumentReference ref = dbRefs.questionRef.doc(question!.id);
    final String? targetGroupId = (questionGroup.value?.id != null && questionGroup.value!.id.isNotEmpty) ? questionGroup.value!.id : null;
    final String? resolvedAuthorId = selectedTeacher.value?.id ?? ((questionGroup.value?.authorId?.isNotEmpty ?? false) ? questionGroup.value!.authorId : null) ?? user?.id;
    QuestionModel data = QuestionModel(
      id: ref.id,
      questionContent: questionContent,
      questionType: questionType.value,
      authorId: resolvedAuthorId,
      authorisedUsers: {...(question?.authorisedUsers ?? []), resolvedAuthorId}.toList().cast<String?>(),
      groupId: targetGroupId,
      mark: double.tryParse(mark.text) ?? 0,
      mcqAnswers: mcqBestAnswer,
      crosswordGrid: crossWordGrid.value.toInt(),
      crosswordAnswers: crossWordAnswer,
      crosswordLayouts: _getGridVariationsAsList(),
      subjectivePossibleAnswers: subjectiveAnswer,
      subjectiveAutoValidate: subjectiveAutoValidate.value,
      subjectiveAllowFileUpload: subjectiveAllowFileUpload.value,
      mcqOptions: mcqOptions,
      createdAt: question!.createdAt ?? Timestamp.now(),
      timer: int.tryParse(timer.text),
      explanation: explanation.text,
    );

    await ref.set(data.toFirestore(), SetOptions(merge: true));
    isLoading.value = false;
    if (context.mounted) Navigator.pop(context, data);
  }

  Future<void> initValueEditForm() async {
    if (question == null) {
      if (initialGroup != null) {
        questionGroup.value = initialGroup;
        await _syncTeacherFromGroup(initialGroup);
      }
      return;
    }

    _isLoadingData = true;

    try {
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

      if (question!.questionContent != null && question!.questionContent!.isNotEmpty) {
        questionContent.value = question!.questionContent!;
      }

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

      bool layoutLoaded = false;
      if (question!.crosswordLayouts != null && question!.crosswordLayouts!.isNotEmpty) {
        try {
          previewGrids.clear();
          solvedLocationsList.clear();
          notFoundWordsList.clear();

          for (String encodedGrid in question!.crosswordLayouts!) {
            List<dynamic> decodedRows = jsonDecode(encodedGrid);
            List<List<String>> grid = decodedRows.map((row) => List<String>.from(row)).toList();
            _processLoadedGrid(grid);
          }

          numVariations.value = previewGrids.length > 0 ? previewGrids.length : 1;
          layoutLoaded = true;
        } catch (e) {
          print("Error decoding saved crossword layouts: $e");
        }
      }

      if (!layoutLoaded) {
        _isLoadingData = false;
        await resetAndRegenerate();
        _isLoadingData = true;
      }
    } finally {
      _isLoadingData = false;
    }
  }

  void _processLoadedGrid(List<List<String>> grid) {
    previewGrids.add(grid);
    final WSSolved solved = wordSearch.solvePuzzle(grid, crossWordAnswer);
    solvedLocationsList.add(solved.found ?? []);
    notFoundWordsList.add(solved.notFound ?? []);
  }

  Future<String> uploadImage() async {
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = '.jpg';
    String uploadPath = '${dbRefs.schoolId.value}/question/$fileName$extension';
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
