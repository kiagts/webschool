import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:markdown_quill/markdown_quill.dart';
import 'package:openai_dart/openai_dart.dart' hide Container;
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/quill_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class AiQuestionCreationFolderNode {
  final QuestionGroupModel group;
  final int depth;
  AiQuestionCreationFolderNode(this.group, this.depth);
}

class AiQuestionCreationController extends GetxController {
  final QuestionGroupModel? initialGroup;
  AiQuestionCreationController({this.initialGroup});

  // ============================================================================
  // PRE-COMPILED STATIC REGEXPS (Zero Re-Allocation Overhead in Loops)
  // ============================================================================
  static final RegExp _oMathRegex = RegExp(r'<m:oMath[^>]*>([\s\S]*?)</m:oMath>');
  static final RegExp _wBrRegex = RegExp(r'<w:br[^>]*/?>');
  static final RegExp _wCrRegex = RegExp(r'<w:cr[^>]*/?>');
  static final RegExp _wTabRegex = RegExp(r'<w:tab[^>]*/?>');
  static final RegExp _wBodyBlockRegex = RegExp(
    r'<w:tbl(?:\s[^>]*)?>[\s\S]*?</w:tbl>|<w:p(?:\s[^>]*)?>[\s\S]*?</w:p>',
  );
  static final RegExp _wTrRegex = RegExp(r'<w:tr(?:\s[^>]*)?>([\s\S]*?)</w:tr>');
  static final RegExp _wTcRegex = RegExp(r'<w:tc(?:\s[^>]*)?>([\s\S]*?)</w:tc>');
  static final RegExp _wPRegex = RegExp(r'<w:p(?:\s[^>]*)?>([\s\S]*?)</w:p>');
  static final RegExp _wRRegex = RegExp(r'<w:r(?:\s[^>]*)?>([\s\S]*?)</w:r>|(<w:t[^>]*>[\s\S]*?</w:t>)');
  static final RegExp _wTRegex = RegExp(r'<w:t[^>]*>([\s\S]*?)</w:t>');
  static final RegExp _wIlvlRegex = RegExp(r'<w:ilvl[^>]*w:val="(\d+)"');
  static final RegExp _wNumIdRegex = RegExp(r'<w:numId[^>]*w:val="(\d+)"');
  static final RegExp _optLinePrefixRegex = RegExp(r'^[A-Fa-f][\.\)\-\s]');
  static final RegExp _listPrefixRegex = RegExp(r'^(\d+[\.\)]|[A-Fa-f][\.\)]|[\-\•])');

  static final RegExp _mFracRegex = RegExp(
    r'<m:f(?:\s[^>]*)?>[\s\S]*?<m:num[^>]*>([\s\S]*?)</m:num>[\s\S]*?<m:den[^>]*>([\s\S]*?)</m:den>[\s\S]*?</m:f>',
  );
  static final RegExp _mRadRegex = RegExp(
    r'<m:rad(?:\s[^>]*)?>[\s\S]*?<m:deg[^>]*>([\s\S]*?)</m:deg>[\s\S]*?<m:e[^>]*>([\s\S]*?)</m:e>[\s\S]*?</m:rad>',
  );
  static final RegExp _mSubSupRegex = RegExp(
    r'<m:sSubSup(?:\s[^>]*)?>[\s\S]*?<m:e[^>]*>([\s\S]*?)</m:e>[\s\S]*?<m:sub[^>]*>([\s\S]*?)</m:sub>[\s\S]*?<m:sup[^>]*>([\s\S]*?)</m:sup>[\s\S]*?</m:sSubSup>',
  );
  static final RegExp _mSupRegex = RegExp(
    r'<m:sSup(?:\s[^>]*)?>[\s\S]*?<m:e[^>]*>([\s\S]*?)</m:e>[\s\S]*?<m:sup[^>]*>([\s\S]*?)</m:sup>[\s\S]*?</m:sSup>',
  );
  static final RegExp _mSubRegex = RegExp(
    r'<m:sSub(?:\s[^>]*)?>[\s\S]*?<m:e[^>]*>([\s\S]*?)</m:e>[\s\S]*?<m:sub[^>]*>([\s\S]*?)</m:sub>[\s\S]*?</m:sSub>',
  );
  static final RegExp _mAccRegex = RegExp(
    r'<m:acc(?:\s[^>]*)?>([\s\S]*?)<m:e[^>]*>([\s\S]*?)</m:e>[\s\S]*?</m:acc>',
  );
  static final RegExp _mMatrixRegex = RegExp(r'<m:m(?:\s[^>]*)?>([\s\S]*?)</m:m>');
  static final RegExp _mMrRegex = RegExp(r'<m:mr(?:\s[^>]*)?>([\s\S]*?)</m:mr>');
  static final RegExp _mERegex = RegExp(r'<m:e(?:\s[^>]*)?>([\s\S]*?)</m:e>');
  static final RegExp _mTRegex = RegExp(r'<m:t[^>]*>([\s\S]*?)</m:t>');
  static final RegExp _anyXmlTagRegex = RegExp(r'<[^>]+>');

  static final RegExp _pdfStreamRegex = RegExp(r'stream[\r\n]+');
  static final RegExp _bfCharRegex = RegExp(r'beginbfchar([\s\S]*?)endbfchar');
  static final RegExp _hexPairRegex = RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>');
  static final RegExp _bfRangeRegex = RegExp(r'beginbfrange([\s\S]*?)endbfrange');
  static final RegExp _hexTripleRegex = RegExp(r'<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>\s*<([0-9A-Fa-f]+)>');
  static final RegExp _whitespaceRegex = RegExp(r'\s+');
  static final RegExp _btEtRegex = RegExp(r'BT([\s\S]*?)ET');
  static final RegExp _pdfTokenRegex = RegExp(
    r'''(\[(?:[^\[\]]|\((?:\\.|[^\\)])*\))*\])\s*TJ|(\((?:\\.|[^\\)])*\)|<[0-9A-Fa-f\s]+>)\s*(Tj|'|")|(Td|TD|T\*|ET)''',
  );
  static final RegExp _pdfSubTokenRegex = RegExp(
    r'\((?:\\.|[^\\)])*\)|<[0-9A-Fa-f\s]+>|-?\d+(?:\.\d+)?',
  );
  static final RegExp _octalDigitRegex = RegExp(r'[0-7]');
  static final RegExp _multiSpaceRegex = RegExp(r'[ \t]{2,}');
  static final RegExp _multiNewlineRegex = RegExp(r'\n{3,}');

  static final RegExp _csvFormatMultiRegex = RegExp(
    r'^"?(?:MCQ\s*Single|MCQ\s*Multiple|Subjective)"?\s*,',
    multiLine: true,
    caseSensitive: false,
  );
  static final RegExp _optionMultiRegex = RegExp(r'^\s*[A-Fa-f][\.\)]\s+\S+', multiLine: true);
  static final RegExp _statementMultiRegex = RegExp(r'^\s*\d\)\s+\S+', multiLine: true);
  static final RegExp _answerKeyMultiRegex = RegExp(
    r'(?:Kunci(?:\s*Jawaban)?|Jawaban|Answer(?:\s*Key)?|Ans)\s*[:=]\s*[A-Fa-f1-6]|\[KEY\]|\[KUNCI\]',
    caseSensitive: false,
  );
  static final RegExp _mathDetectRegex = RegExp(
    r'(\$[^\$]+\$|\\[a-zA-Z]+|[=^_±×÷√∑∫≠≤≥≈]|\b[xy]\s*=\s*[-+]?\d)',
  );
  static final RegExp _questionStartLineRegex = RegExp(
    r'^(?:(?:Soal|Nomor|No\.?|Question|Pertanyaan|Q)\s*(?:No\.?\s*)?)?[\(\[]?(\d{1,3})[\)\]\.\-:]\s+(.+)$',
    caseSensitive: false,
  );
  static final RegExp _statementLineRegex = RegExp(r'^\s*\d\)\s+');
  static final RegExp _optionLineRegex = RegExp(r'^([A-Fa-f])[\.\)]\s+(.+)$');
  static final RegExp _answerLineRegex = RegExp(
    r'^(?:Kunci(?:\s*Jawaban)?|Jawaban|Answer(?:\s*Key)?|Ans)\s*[:=]\s*([A-Fa-f1-6,\s|&]+)(?:\s*[-–—:]\s*(.*))?$',
    caseSensitive: false,
  );
  static final RegExp _explanationLineRegex = RegExp(
    r'^(?:Pembahasan|Penjelasan|Explanation)\s*[:=]\s*(.+)$',
    caseSensitive: false,
  );
  static final RegExp _answerSplitRegex = RegExp(r'[,|&\s]+');
  static final RegExp _singleLetterKeyRegex = RegExp(r'^[A-Fa-f]$');
  static final RegExp _singleDigitKeyRegex = RegExp(r'^[1-6]$');
  static final RegExp _blockHasOptionsRegex = RegExp(r'^\s*[A-Da-d][\.\)]\s+', multiLine: true);
  static final RegExp _inlineEquationRegex = RegExp(
    r'(?<![a-zA-Z0-9])([xyab]\s*=\s*[-+]?[0-9a-zA-Z\^\_\+\-\s\/]+)(?=[,\.\?\s]|$)',
  );
  static final RegExp _mathCharCheckRegex = RegExp(r'[=^_]');
  static final RegExp _questionBoundaryRegex = RegExp(
    r'^\s*(?:(?:Soal|Nomor|No\.?|Question|Pertanyaan|Q)\s*(?:No\.?\s*)?)?[\(\[]?\d{1,3}[\)\]\.\-:]\s+\S',
    caseSensitive: false,
  );

  final UserController userController = Get.find<UserController>();
  final FirestoreReferences _firestoreRef = Get.find<FirestoreReferences>();
  final TextEditingController topicController = TextEditingController();

  final RxInt numQuestions = 5.obs;
  final Rxn<QuestionGroupModel> selectedQuestionGroup = Rxn<QuestionGroupModel>();
  final RxList<QuestionType> selectedQuestionTypes = RxList<QuestionType>([
    QuestionType.mcqSingleAnswer,
  ]);
  final RxList<QuestionModel> generatedQuestions = RxList<QuestionModel>([]);

  // Creation mode: 'topic' or 'document'
  final RxString creationMode = 'topic'.obs;

  // Document processing sub-mode: 'extract' or 'generate_from_material'
  final RxString documentProcessMode = 'extract'.obs;

  // Uploaded document state (.docx, .pdf, .txt)
  final Rxn<PlatformFile> uploadedDocument = Rxn<PlatformFile>();
  final RxBool isParsingDocument = false.obs;
  final RxString extractedDocumentText = ''.obs;
  final RxBool showExtractedPreview = false.obs;

  // Document format flags (No guessed question count!)
  final RxString detectedFormatSummary = ''.obs;
  final RxInt detectedQuestionCount = 0.obs;
  final RxBool detectedHasOptions = false.obs;
  final RxBool detectedHasAnswerKey = false.obs;
  final RxBool detectedHasMath = false.obs;
  final RxBool detectedHasStatements = false.obs;
  final RxBool autoCompleteMissingAnswersWithAi = true.obs;

  // Controllers for Inline Editing
  final Map<String, TextEditingController> markControllers = <String, TextEditingController>{};
  final Map<String, TextEditingController> timerControllers = <String, TextEditingController>{};
  final Map<String, TextEditingController> explanationControllers = <String, TextEditingController>{};
  final Map<String, TextEditingController> contentControllers = <String, TextEditingController>{};
  final Map<String, List<TextEditingController>> optionControllers = <String, List<TextEditingController>>{};
  final Map<String, RxList<String>> mcqBestAnswers = <String, RxList<String>>{};

  final RxSet<String> editingQuestionIds = <String>{}.obs;

  final RxBool isGenerating = false.obs;
  final RxBool isSaving = false.obs;
  final RxString errorMessage = ''.obs;
  final RxBool isLoading = false.obs;
  final RxString generationStatus = ''.obs;

  final Rxn<UserModel> selectedTeacher = Rxn<UserModel>();
  final RxInt progress = 0.obs;
  final RxInt totalTargetQuestions = 5.obs;
  final Map<String, RxBool> questionGeneratingStatus = <String, RxBool>{};
  OpenAIClient? openAIClient;
  StreamSubscription? _streamSubscription;
  late MarkdownToDelta _mdToDelta;

  final RxList<UserModel> teachers = RxList<UserModel>([]);
  final RxList<QuestionGroupModel> questionGroups = RxList<QuestionGroupModel>([]);

  @override
  void onInit() {
    super.onInit();
    _initializeOpenAI();
    _initializeMarkdownConverter();
    ever<QuestionGroupModel?>(selectedQuestionGroup, _syncTeacherFromGroup);
    if (initialGroup != null) {
      selectedQuestionGroup.value = initialGroup;
      _syncTeacherFromGroup(initialGroup);
    }
    if (userController.userData.value?.role == 'admin') {
      fetchTeachers();
    }
  }

  Future<void> _syncTeacherFromGroup(QuestionGroupModel? group) async {
    final String? folderAuthorId = group?.authorId;
    if (folderAuthorId == null || folderAuthorId.isEmpty) return;
    if (selectedTeacher.value?.id == folderAuthorId) return;

    final cachedTeacher = teachers.firstWhereOrNull((t) => t.id == folderAuthorId);
    if (cachedTeacher != null) {
      selectedTeacher.value = cachedTeacher;
      return;
    }

    final folderOwner = await UserService.getUserById(folderAuthorId);
    if (folderOwner != null && selectedQuestionGroup.value?.id == group?.id) {
      selectedTeacher.value = folderOwner;
    }
  }

  void _initializeMarkdownConverter() {
    final mdDocument = md.Document(
      encodeHtml: false,
      extensionSet: md.ExtensionSet.gitHubFlavored,
    );
    _mdToDelta = MarkdownToDelta(markdownDocument: mdDocument);
  }

  @override
  void onClose() {
    topicController.dispose();
    _disposeQuestionControllers();
    _streamSubscription?.cancel();
    super.onClose();
  }

  void _disposeQuestionControllers() {
    for (final c in markControllers.values) {
      c.dispose();
    }
    for (final c in timerControllers.values) {
      c.dispose();
    }
    for (final c in explanationControllers.values) {
      c.dispose();
    }
    for (final c in contentControllers.values) {
      c.dispose();
    }
    for (final list in optionControllers.values) {
      for (final c in list) {
        c.dispose();
      }
    }
  }

  Future<void> _initializeOpenAI() async {
    final apiKey = Get.find<InstitutionSettingController>().schoolSetting.value?.gptApiKey ?? '';

    if (apiKey.isNotEmpty) {
      openAIClient = OpenAIClient.withApiKey(apiKey);
    } else {
      errorMessage.value = AppHelper.translate('openai_api_key_not_configured');
      debugPrint('Error: OpenAI API key not configured');
    }
  }

  Future<void> fetchTeachers() async {
    isLoading.value = true;
    try {
      final teacherSnapshot = await _firestoreRef.userRef.where('schoolId', isEqualTo: _firestoreRef.schoolId.value).where('role', isEqualTo: 'teacher').get();
      teachers.assignAll(teacherSnapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList());
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('error_fetching_teachers')}: $e';
      debugPrint('Error fetching teachers: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<List<AiQuestionCreationFolderNode>> getAllPotentialParents() async {
    try {
      Query query = _firestoreRef.questionGroupRef;

      String targetAuthorId = selectedTeacher.value?.id ?? userController.userData.value?.id ?? 'xxx';
      if (userController.userData.value?.role == 'teacher' || targetAuthorId != 'xxx') {
        query = query.where('author_id', isEqualTo: targetAuthorId);
      }

      final snap = await query.get();
      List<QuestionGroupModel> allGroups = snap.docs.map((doc) => QuestionGroupModel.fromFirestore(doc)).toList();

      Map<String?, List<QuestionGroupModel>> childrenMap = {};
      for (var g in allGroups) {
        childrenMap.putIfAbsent(g.parentId, () => []).add(g);
      }

      List<AiQuestionCreationFolderNode> result = [];
      void traverse(String? parentId, int depth) {
        final children = childrenMap[parentId] ?? [];
        children.sort((a, b) => (a.title ?? '').toLowerCase().compareTo((b.title ?? '').toLowerCase()));
        for (var child in children) {
          result.add(AiQuestionCreationFolderNode(child, depth));
          traverse(child.id, depth + 1);
        }
      }

      traverse(null, 0);
      return result;
    } catch (e) {
      debugPrint("Error fetching potential parents: $e");
      return [];
    }
  }

  void setCreationMode(String mode) {
    creationMode.value = mode;
    errorMessage.value = '';
  }

  void setDocumentProcessMode(String mode) {
    documentProcessMode.value = mode;
  }

  void toggleQuestionType(QuestionType type) {
    if (type == QuestionType.crossWord) return;
    if (selectedQuestionTypes.contains(type)) {
      if (selectedQuestionTypes.length > 1) {
        selectedQuestionTypes.remove(type);
      }
    } else {
      selectedQuestionTypes.add(type);
    }
  }

  // ============================================================================
  // WORD (.DOCX) / PDF (.PDF) UPLOAD & FORMAT INSPECTION (NO QUESTION GUESSING)
  // ============================================================================

  Future<void> pickDocumentFile(BuildContext context) async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['docx', 'pdf', 'txt', 'md'],
        withData: true,
      );

      if (result == null || result.files.isEmpty) return;
      final file = result.files.first;
      if (file.bytes == null || file.bytes!.isEmpty) {
        AppSnackbar.error(context, AppHelper.translate('failed_to_read_file_bytes'));
        return;
      }

      uploadedDocument.value = file;
      creationMode.value = 'document';
      isParsingDocument.value = true;
      errorMessage.value = '';

      final ext = (file.extension ?? '').toLowerCase();
      String rawExtracted = '';

      if (ext == 'docx') {
        rawExtracted = _extractTextFromDocx(file.bytes!);
      } else if (ext == 'pdf') {
        rawExtracted = _extractTextFromPdf(file.bytes!);
      } else {
        rawExtracted = utf8.decode(file.bytes!, allowMalformed: true);
      }

      rawExtracted = _normalizeExtractedMathAndWhitespace(rawExtracted);
      extractedDocumentText.value = rawExtracted;

      analyzeDocumentStructure(rawExtracted, file.name);

      if (!context.mounted) return;
      if (rawExtracted.trim().isEmpty) {
        AppSnackbar.error(
          context,
          AppHelper.translate('document_text_empty_warning'),
        );
      } else {
        AppSnackbar.success(
          context,
          AppHelper.translate('file_loaded_successfully', args: [detectedFormatSummary.value]),
        );
      }
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('failed_to_read_file')}: $e';
      AppSnackbar.error(context, errorMessage.value);
    } finally {
      isParsingDocument.value = false;
    }
  }

  void clearUploadedDocument() {
    uploadedDocument.value = null;
    extractedDocumentText.value = '';
    detectedFormatSummary.value = '';
    detectedQuestionCount.value = 0;
    detectedHasOptions.value = false;
    detectedHasAnswerKey.value = false;
    detectedHasMath.value = false;
    detectedHasStatements.value = false;
    showExtractedPreview.value = false;
  }

  /// Extracts text, Office Math (`<m:oMath>`), automatic numbering (`<w:numPr>`),
  /// AND Word tables (`<w:tbl>`) as clean multi-line GFM Markdown tables!
  String _extractTextFromDocx(Uint8List bytes) {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      ArchiveFile? docXmlFile;
      for (final file in archive.files) {
        if (file.name == 'word/document.xml') {
          docXmlFile = file;
          break;
        }
      }
      if (docXmlFile == null) return '';

      final contentBytes = docXmlFile.content as List<int>;
      String xml = utf8.decode(contentBytes, allowMalformed: true);

      xml = xml.replaceAllMapped(
        _oMathRegex,
            (match) {
          final latex = _convertOMathXmlToLatex(match.group(1) ?? '');
          return latex.trim().isEmpty ? '' : '<w:t> \$$latex\$ </w:t>';
        },
      );

      xml = xml.replaceAll(_wBrRegex, '\n').replaceAll(_wCrRegex, '\n').replaceAll(_wTabRegex, '\t');

      final List<String> blocks = [];
      final Map<String, int> numCounters = {};
      String? lastTopNumId;

      for (final match in _wBodyBlockRegex.allMatches(xml)) {
        final blockXml = match.group(0) ?? '';
        if (blockXml.startsWith('<w:tbl')) {
          final mdTable = _convertDocxTableToMarkdown(blockXml);
          if (mdTable.isNotEmpty) {
            blocks.add('');
            blocks.add(mdTable);
            blocks.add('');
          }
          continue;
        }

        final String line = _extractParagraphText(blockXml, numCounters, (topNumId) {
          lastTopNumId = topNumId;
        }, lastTopNumId);
        if (line.isNotEmpty) {
          blocks.add(line);
        }
      }

      return blocks.join('\n');
    } catch (e) {
      debugPrint('Error extracting DOCX: $e');
      return '';
    }
  }

  String _convertDocxTableToMarkdown(String tblXml) {
    final List<List<String>> rows = [];
    int maxCols = 0;

    for (final trMatch in _wTrRegex.allMatches(tblXml)) {
      final trXml = trMatch.group(1) ?? '';
      final List<String> cells = [];

      for (final tcMatch in _wTcRegex.allMatches(trXml)) {
        final tcXml = tcMatch.group(1) ?? '';
        final List<String> cellParagraphs = [];

        for (final pMatch in _wPRegex.allMatches(tcXml)) {
          final pXml = pMatch.group(1) ?? '';
          final StringBuffer sb = StringBuffer();
          for (final tMatch in _wTRegex.allMatches(pXml)) {
            sb.write(_decodeXmlEntities(tMatch.group(1) ?? ''));
          }
          final pText = sb.toString().replaceAll('\n', ' ').trim();
          if (pText.isNotEmpty) cellParagraphs.add(pText);
        }

        cells.add(cellParagraphs.join(' ').replaceAll('|', '/').trim());
      }

      if (cells.any((c) => c.isNotEmpty)) {
        if (cells.length > maxCols) maxCols = cells.length;
        rows.add(cells);
      }
    }

    if (rows.isEmpty || maxCols == 0) return '';

    final StringBuffer mdOut = StringBuffer();
    for (int r = 0; r < rows.length; r++) {
      final row = rows[r];
      final padded = List<String>.generate(maxCols, (i) => i < row.length ? row[i] : '');
      mdOut.writeln('| ${padded.join(' | ')} |');
      if (r == 0) {
        final sep = List<String>.filled(maxCols, '---');
        mdOut.writeln('| ${sep.join(' | ')} |');
      }
    }

    return mdOut.toString().trim();
  }

  String _extractParagraphText(
      String pXml,
      Map<String, int> numCounters,
      void Function(String) onTopNumId,
      String? lastTopNumId,
      ) {
    final bool hasNumPr = pXml.contains('<w:numPr>');
    final bool hasHighlight = pXml.contains('<w:highlight') || pXml.contains('<w:shd');

    final StringBuffer pBuffer = StringBuffer();
    final rMatches = _wRRegex.allMatches(pXml);

    if (rMatches.isNotEmpty) {
      for (final rMatch in rMatches) {
        final rXml = rMatch.group(0) ?? '';
        final tMatches = _wTRegex.allMatches(rXml);
        for (final t in tMatches) {
          pBuffer.write(_decodeXmlEntities(t.group(1) ?? ''));
        }
      }
    } else {
      final tMatches = _wTRegex.allMatches(pXml);
      for (final t in tMatches) {
        pBuffer.write(_decodeXmlEntities(t.group(1) ?? ''));
      }
    }

    String line = pBuffer.toString().trim();
    if (line.isEmpty) return '';

    if (hasNumPr && !_listPrefixRegex.hasMatch(line)) {
      final String ilvl = _wIlvlRegex.firstMatch(pXml)?.group(1) ?? '0';
      final String numId = _wNumIdRegex.firstMatch(pXml)?.group(1) ?? '1';
      final String key = '$numId:$ilvl';

      if (ilvl == '0' && (lastTopNumId == null || lastTopNumId == numId)) {
        onTopNumId(numId);
        final int nextQ = (numCounters[key] ?? 0) + 1;
        numCounters[key] = nextQ;
        numCounters.removeWhere((k, _) => k != key && k.endsWith(':1'));
        line = '$nextQ. $line';
      } else {
        final int nextOpt = (numCounters[key] ?? 0) + 1;
        numCounters[key] = nextOpt;
        if (nextOpt >= 1 && nextOpt <= 6) {
          final String optLetter = String.fromCharCode(64 + nextOpt);
          line = '$optLetter. $line';
          if (nextOpt >= 5) {
            numCounters[key] = 0;
          }
        } else {
          line = '• $line';
        }
      }
    }

    if (hasHighlight && _optLinePrefixRegex.hasMatch(line)) {
      line = '$line [KEY]';
    }

    return line;
  }

  String _convertOMathXmlToLatex(String oMathXml) {
    String s = oMathXml;

    s = s.replaceAllMapped(
      _mFracRegex,
          (m) => r'\frac{' + _extractOMathText(m.group(1) ?? '') + '}{' + _extractOMathText(m.group(2) ?? '') + '}',
    );

    s = s.replaceAllMapped(
      _mRadRegex,
          (m) {
        final deg = _extractOMathText(m.group(1) ?? '').trim();
        final base = _extractOMathText(m.group(2) ?? '');
        return deg.isEmpty ? r'\sqrt{' + base + '}' : r'\sqrt[' + deg + ']{' + base + '}';
      },
    );

    s = s.replaceAllMapped(
      _mSubSupRegex,
          (m) {
        final base = _extractOMathText(m.group(1) ?? '');
        final sub = _extractOMathText(m.group(2) ?? '');
        final sup = _extractOMathText(m.group(3) ?? '');
        return '${base}_{$sub}^{$sup}';
      },
    );

    s = s.replaceAllMapped(
      _mSupRegex,
          (m) {
        final base = _extractOMathText(m.group(1) ?? '');
        final sup = _extractOMathText(m.group(2) ?? '');
        return '$base^{$sup}';
      },
    );

    s = s.replaceAllMapped(
      _mSubRegex,
          (m) {
        final base = _extractOMathText(m.group(1) ?? '');
        final sub = _extractOMathText(m.group(2) ?? '');
        return '${base}_{$sub}';
      },
    );

    s = s.replaceAllMapped(
      _mAccRegex,
          (m) {
        final props = m.group(1) ?? '';
        final base = _extractOMathText(m.group(2) ?? '');
        if (props.contains('̅') || props.contains('bar')) {
          return r'\bar{' + base + '}';
        }
        if (props.contains('⃗') || props.contains('vec')) {
          return r'\vec{' + base + '}';
        }
        return r'\hat{' + base + '}';
      },
    );

    s = s.replaceAllMapped(
      _mMatrixRegex,
          (m) {
        final rowsXml = m.group(1) ?? '';
        final rows = _mMrRegex
            .allMatches(rowsXml)
            .map((mr) {
          final cells = _mERegex.allMatches(mr.group(1) ?? '').map((cell) => _extractOMathText(cell.group(1) ?? '')).join(' & ');
          return cells;
        })
            .join(r' \\ ');
        return r'\begin{pmatrix} ' + rows + r' \end{pmatrix}';
      },
    );

    return _extractOMathText(s);
  }

  String _extractOMathText(String xmlFragment) {
    final StringBuffer sb = StringBuffer();
    for (final m in _mTRegex.allMatches(xmlFragment)) {
      sb.write(_decodeXmlEntities(m.group(1) ?? ''));
    }
    String stripped = xmlFragment.replaceAll(_mTRegex, '');
    stripped = stripped.replaceAll(_anyXmlTagRegex, '');
    if (sb.isEmpty) return _decodeXmlEntities(stripped).trim();

    final result = _decodeXmlEntities(
      xmlFragment.replaceAllMapped(_mTRegex, (m) => m.group(1) ?? '').replaceAll(_anyXmlTagRegex, ''),
    );
    return result.trim();
  }

  String _decodeXmlEntities(String input) {
    return input.replaceAll('&amp;', '&').replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&quot;', '"').replaceAll('&apos;', "'").replaceAll('&#160;', ' ').replaceAll('\u00A0', ' ');
  }

  String _extractTextFromPdf(Uint8List bytes) {
    try {
      final rawLatin = latin1.decode(bytes, allowInvalid: true);
      final List<String> decompressedStreams = [];

      int searchOffset = 0;
      while (true) {
        final match = _pdfStreamRegex.firstMatch(rawLatin.substring(searchOffset));
        if (match == null) break;

        final int streamStart = searchOffset + match.end;
        final int endStreamIdx = rawLatin.indexOf('endstream', streamStart);
        if (endStreamIdx == -1) break;

        int streamEnd = endStreamIdx;
        while (streamEnd > streamStart && (bytes[streamEnd - 1] == 10 || bytes[streamEnd - 1] == 13)) {
          streamEnd--;
        }

        if (streamEnd > streamStart) {
          final streamBytes = bytes.sublist(streamStart, streamEnd);
          String? decodedStream;
          try {
            final decompressed = ZLibDecoder().decodeBytes(streamBytes);
            decodedStream = latin1.decode(decompressed, allowInvalid: true);
          } catch (_) {
            try {
              final decompressed = Inflate(streamBytes).getBytes();
              decodedStream = latin1.decode(decompressed, allowInvalid: true);
            } catch (_) {
              final rawSection = rawLatin.substring(streamStart, streamEnd);
              if (rawSection.contains('BT') && rawSection.contains('ET')) {
                decodedStream = rawSection;
              }
            }
          }
          if (decodedStream != null && decodedStream.isNotEmpty) {
            decompressedStreams.add(decodedStream);
          }
        }

        searchOffset = endStreamIdx + 9;
      }

      final Map<int, String> toUnicodeMap = {};
      for (final s in decompressedStreams) {
        if (s.contains('beginbfchar') || s.contains('beginbfrange')) {
          _parsePdfToUnicodeCMap(s, toUnicodeMap);
        }
      }

      final StringBuffer textBuffer = StringBuffer();
      for (final s in decompressedStreams) {
        if (s.contains('BT') && s.contains('ET')) {
          final pageText = _extractTextFromPdfContentStream(s, toUnicodeMap);
          if (pageText.trim().isNotEmpty) {
            textBuffer.writeln(pageText.trim());
          }
        }
      }

      final result = textBuffer.toString().trim();
      if (result.isNotEmpty) return result;

      return _extractTextFromPdfContentStream(rawLatin, toUnicodeMap);
    } catch (e) {
      debugPrint('Error extracting PDF: $e');
      return '';
    }
  }

  void _parsePdfToUnicodeCMap(String cmapStream, Map<int, String> map) {
    final bfCharBlocks = _bfCharRegex.allMatches(cmapStream);
    for (final block in bfCharBlocks) {
      final pairs = _hexPairRegex.allMatches(block.group(1) ?? '');
      for (final p in pairs) {
        final src = int.tryParse(p.group(1)!, radix: 16);
        final dstHex = p.group(2)!;
        if (src != null) {
          map[src] = _hexToUtf16String(dstHex);
        }
      }
    }

    final bfRangeBlocks = _bfRangeRegex.allMatches(cmapStream);
    for (final block in bfRangeBlocks) {
      final ranges = _hexTripleRegex.allMatches(block.group(1) ?? '');
      for (final r in ranges) {
        final start = int.tryParse(r.group(1)!, radix: 16);
        final end = int.tryParse(r.group(2)!, radix: 16);
        final dstStart = int.tryParse(r.group(3)!, radix: 16);
        if (start != null && end != null && dstStart != null && end >= start && (end - start) < 1024) {
          for (int code = start; code <= end; code++) {
            map[code] = String.fromCharCode(dstStart + (code - start));
          }
        }
      }
    }
  }

  String _hexToUtf16String(String hex) {
    final clean = hex.replaceAll(_whitespaceRegex, '');
    if (clean.isEmpty) return '';
    final List<int> units = [];
    for (int i = 0; i < clean.length; i += 4) {
      final end = (i + 4 <= clean.length) ? i + 4 : clean.length;
      final val = int.tryParse(clean.substring(i, end), radix: 16);
      if (val != null) units.add(val);
    }
    return String.fromCharCodes(units);
  }

  String _extractTextFromPdfContentStream(String stream, Map<int, String> toUnicodeMap) {
    final StringBuffer out = StringBuffer();
    final btBlocks = _btEtRegex.allMatches(stream);

    for (final bt in btBlocks) {
      final block = bt.group(1) ?? '';

      for (final m in _pdfTokenRegex.allMatches(block)) {
        final tjArray = m.group(1);
        final singleStr = m.group(2);
        final singleOp = m.group(3);
        final posOp = m.group(4);

        if (tjArray != null) {
          final arrContent = tjArray.substring(1, tjArray.length - 1);
          final subTokens = _pdfSubTokenRegex.allMatches(arrContent);
          for (final st in subTokens) {
            final tok = st.group(0)!;
            if (tok.startsWith('(')) {
              out.write(_decodePdfLiteralString(tok.substring(1, tok.length - 1)));
            } else if (tok.startsWith('<')) {
              out.write(_decodePdfHexString(tok.substring(1, tok.length - 1), toUnicodeMap));
            } else {
              final kern = double.tryParse(tok) ?? 0;
              if (kern < -180) {
                out.write(' ');
              }
            }
          }
        } else if (singleStr != null) {
          if (singleOp == "'" || singleOp == '"') {
            out.write('\n');
          }
          if (singleStr.startsWith('(')) {
            out.write(_decodePdfLiteralString(singleStr.substring(1, singleStr.length - 1)));
          } else if (singleStr.startsWith('<')) {
            out.write(_decodePdfHexString(singleStr.substring(1, singleStr.length - 1), toUnicodeMap));
          }
        } else if (posOp != null) {
          if (posOp == 'Td' || posOp == 'TD' || posOp == 'T*') {
            out.write('\n');
          }
        }
      }
      out.write('\n');
    }

    return out.toString();
  }

  String _decodePdfLiteralString(String raw) {
    final StringBuffer sb = StringBuffer();
    for (int i = 0; i < raw.length; i++) {
      final c = raw[i];
      if (c == r'\' && i + 1 < raw.length) {
        final next = raw[i + 1];
        if (next == 'n') {
          sb.write('\n');
          i++;
        } else if (next == 'r') {
          sb.write('\r');
          i++;
        } else if (next == 't') {
          sb.write('\t');
          i++;
        } else if (next == '(' || next == ')' || next == r'\') {
          sb.write(next);
          i++;
        } else if (_octalDigitRegex.hasMatch(next)) {
          String oct = next;
          if (i + 2 < raw.length && _octalDigitRegex.hasMatch(raw[i + 2])) {
            oct += raw[i + 2];
            if (i + 3 < raw.length && _octalDigitRegex.hasMatch(raw[i + 3])) {
              oct += raw[i + 3];
            }
          }
          final code = int.tryParse(oct, radix: 8);
          if (code != null) sb.writeCharCode(code);
          i += oct.length;
        } else {
          sb.write(next);
          i++;
        }
      } else {
        sb.write(c);
      }
    }
    return sb.toString();
  }

  String _decodePdfHexString(String hex, Map<int, String> toUnicodeMap) {
    final clean = hex.replaceAll(_whitespaceRegex, '');
    if (clean.isEmpty) return '';

    final StringBuffer sb = StringBuffer();
    if (toUnicodeMap.isNotEmpty && clean.length % 4 == 0) {
      bool matchedAny = false;
      for (int i = 0; i < clean.length; i += 4) {
        final code = int.tryParse(clean.substring(i, i + 4), radix: 16);
        if (code != null && toUnicodeMap.containsKey(code)) {
          sb.write(toUnicodeMap[code]);
          matchedAny = true;
        } else if (code != null && code >= 32 && code <= 126) {
          sb.writeCharCode(code);
        }
      }
      if (matchedAny) return sb.toString();
    }

    sb.clear();
    for (int i = 0; i < clean.length; i += 2) {
      final end = (i + 2 <= clean.length) ? i + 2 : clean.length;
      final code = int.tryParse(clean.substring(i, end), radix: 16);
      if (code != null) {
        if (toUnicodeMap.containsKey(code)) {
          sb.write(toUnicodeMap[code]);
        } else if (code >= 32) {
          sb.writeCharCode(code);
        }
      }
    }
    return sb.toString();
  }

  String _normalizeExtractedMathAndWhitespace(String input) {
    String s = input.replaceAll('\r\n', '\n').replaceAll('\r', '\n').replaceAll('\u00A0', ' ').replaceAll(_multiSpaceRegex, ' ');

    const Map<String, String> mathSymbols = {
      '×': r' \times ',
      '÷': r' \div ',
      '±': r' \pm ',
      '≤': r' \le ',
      '≥': r' \ge ',
      '≠': r' \ne ',
      '≈': r' \approx ',
      '∞': r' \infty ',
      'π': r'\pi',
      'α': r'\alpha',
      'β': r'\beta',
      'γ': r'\gamma',
      'θ': r'\theta',
      'λ': r'\lambda',
      'μ': r'\mu',
      'σ': r'\sigma',
      'Δ': r'\Delta',
      '∑': r'\sum',
      '∫': r'\int',
    };

    mathSymbols.forEach((unicodeChar, latexCmd) {
      if (s.contains(unicodeChar)) {
        s = s.replaceAll(unicodeChar, latexCmd);
      }
    });

    s = QuillHelper.sanitizeMarkdownAndLatex(s);
    s = s.replaceAll(_multiNewlineRegex, '\n\n');
    return s.trim();
  }

  /// Inspects document features without guessing a question count before AI extraction
  void analyzeDocumentStructure(String text, String fileName) {
    if (text.trim().isEmpty) {
      detectedFormatSummary.value = AppHelper.translate('document_empty_summary');
      detectedQuestionCount.value = 0;
      return;
    }

    final csvMatches = _csvFormatMultiRegex.allMatches(text);
    final optionMatches = _optionMultiRegex.allMatches(text);
    final statementMatches = _statementMultiRegex.allMatches(text);
    final answerKeyMatches = _answerKeyMultiRegex.allMatches(text);
    final mathMatches = _mathDetectRegex.allMatches(text);

    int numberedLines = 0;
    for (final line in text.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      if (!_statementLineRegex.hasMatch(trimmed) && _questionStartLineRegex.hasMatch(trimmed)) {
        numberedLines++;
      }
    }

    detectedQuestionCount.value = 0;
    detectedHasOptions.value = optionMatches.length >= 2 || csvMatches.isNotEmpty;
    detectedHasAnswerKey.value = answerKeyMatches.isNotEmpty || csvMatches.isNotEmpty;
    detectedHasMath.value = mathMatches.isNotEmpty;
    detectedHasStatements.value = statementMatches.isNotEmpty;

    if (detectedHasOptions.value || numberedLines >= 2 || csvMatches.isNotEmpty) {
      documentProcessMode.value = 'extract';
    } else {
      documentProcessMode.value = 'generate_from_material';
    }

    final List<String> tags = [AppHelper.translate('document_ready_to_process')];
    if (detectedHasOptions.value) tags.add(AppHelper.translate('options_a_e'));
    if (detectedHasStatements.value) tags.add(AppHelper.translate('numbered_statements'));
    if (detectedHasAnswerKey.value) tags.add(AppHelper.translate('answer_key'));
    if (detectedHasMath.value) tags.add(AppHelper.translate('math_latex_formula'));

    detectedFormatSummary.value = tags.join(' • ');
  }

  // ============================================================================
  // FALLBACK LOCAL PARSER (ONLY IF OPENAI API KEY IS NOT CONFIGURED)
  // ============================================================================

  void extractQuestionsLocallyFromDocument(BuildContext context) {
    final text = extractedDocumentText.value.trim();
    if (text.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('no_document_uploaded_yet'));
      return;
    }

    final List<QuestionModel> parsed = _parseQuestionsFromStructuredText(text);
    if (parsed.isEmpty) {
      AppSnackbar.error(
        context,
        AppHelper.translate('local_parse_failed_use_ai'),
      );
      return;
    }

    _resetGeneratedQuestionsState();
    _registerQuestionBatchIntoState(parsed, isSkeleton: false);
    totalTargetQuestions.value = parsed.length;
    progress.value = parsed.length;

    AppSnackbar.success(
      context,
      AppHelper.translate(
        'questions_extracted_directly_success',
        args: [parsed.length.toString()],
      ),
    );
  }

  List<QuestionModel> _parseQuestionsFromStructuredText(String rawText) {
    final List<QuestionModel> results = [];
    final String authorId = selectedTeacher.value?.id ?? userController.userData.value?.id ?? '';

    final lines = rawText.split('\n');
    final List<String> questionBlocks = [];
    final StringBuffer currentBlock = StringBuffer();

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) {
        currentBlock.writeln();
        continue;
      }

      final isNewQuestion = _questionStartLineRegex.hasMatch(line) && !_statementLineRegex.hasMatch(line);
      if (isNewQuestion && currentBlock.toString().trim().isNotEmpty && _blockLooksComplete(currentBlock.toString())) {
        questionBlocks.add(currentBlock.toString().trim());
        currentBlock.clear();
      }
      if (isNewQuestion && currentBlock.toString().trim().isEmpty) {
        final m = _questionStartLineRegex.firstMatch(line)!;
        currentBlock.writeln(m.group(2)!.trim());
      } else {
        currentBlock.writeln(line);
      }
    }
    if (currentBlock.toString().trim().isNotEmpty) {
      questionBlocks.add(currentBlock.toString().trim());
    }

    for (final block in questionBlocks) {
      final blockLines = block.split('\n');
      final List<String> stemLines = [];
      final List<String> optionTexts = [];
      final List<int> correctIndices = [];
      String explanation = '';
      bool inOptions = false;

      for (final rawLine in blockLines) {
        final line = rawLine.trim();
        if (line.isEmpty) {
          if (!inOptions && stemLines.isNotEmpty && stemLines.last.isNotEmpty) {
            stemLines.add('');
          }
          continue;
        }

        final ansMatch = _answerLineRegex.firstMatch(line);
        if (ansMatch != null) {
          final rawAns = ansMatch.group(1)!.toUpperCase();
          final extraExp = ansMatch.group(2)?.trim() ?? '';
          if (extraExp.isNotEmpty && explanation.isEmpty) {
            explanation = extraExp;
          }
          final parts = rawAns.split(_answerSplitRegex);
          for (final p in parts) {
            if (_singleLetterKeyRegex.hasMatch(p)) {
              correctIndices.add(p.toUpperCase().codeUnitAt(0) - 65);
            } else if (_singleDigitKeyRegex.hasMatch(p)) {
              correctIndices.add(int.parse(p) - 1);
            }
          }
          continue;
        }

        final expMatch = _explanationLineRegex.firstMatch(line);
        if (expMatch != null) {
          explanation = expMatch.group(1)!.trim();
          continue;
        }

        final optMatch = _optionLineRegex.firstMatch(line);
        if (optMatch != null) {
          inOptions = true;
          String optText = optMatch.group(2)!.trim();
          bool isMarkedKey = false;
          if (optText.contains('[KEY]') || optText.contains('[KUNCI]') || optText.endsWith('*')) {
            isMarkedKey = true;
          }
          optText = QuillHelper.sanitizeMarkdownAndLatex(
            _autoWrapInlineMath(optText),
            isOption: true,
          );
          optionTexts.add(optText);
          if (isMarkedKey) {
            correctIndices.add(optionTexts.length - 1);
          }
          continue;
        }

        if (!inOptions) {
          stemLines.add(_autoWrapInlineMath(line));
        } else if (optionTexts.isNotEmpty) {
          optionTexts[optionTexts.length - 1] = '${optionTexts.last} ${QuillHelper.sanitizeMarkdownAndLatex(_autoWrapInlineMath(line), isOption: true)}';
        }
      }

      final String content = QuillHelper.sanitizeMarkdownAndLatex(
        stemLines.join('\n').replaceAll(_multiNewlineRegex, '\n\n').trim(),
        isQuestionStem: true,
      );
      if (content.isEmpty) continue;

      final bool isMcq = optionTexts.length >= 2;
      final List<McqOptionModel> mcqOptions = [];
      final List<String> mcqAnswers = [];

      if (isMcq) {
        for (int i = 0; i < optionTexts.length && i < 6; i++) {
          final optId = AppHelper.generateRandomString(10);
          mcqOptions.add(McqOptionModel(id: optId, text: optionTexts[i]));
          if (correctIndices.contains(i)) {
            mcqAnswers.add(optId);
          }
        }
        if (mcqAnswers.isEmpty && mcqOptions.isNotEmpty) {
          mcqAnswers.add(mcqOptions.first.id!);
        }
      }

      final QuestionType qType = !isMcq ? QuestionType.subjective : (mcqAnswers.length > 1 ? QuestionType.mcqMultipleAnswer : QuestionType.mcqSingleAnswer);

      results.add(
        QuestionModel(
          id: AppHelper.generateRandomString(10),
          authorisedUsers: [authorId],
          prompt: 'Extracted from ${uploadedDocument.value?.name ?? "Document"}',
          questionType: qType,
          questionContent: [
            {'type': 'markdown', 'data': content},
          ],
          mark: 1.0,
          timer: defaultQuestionTimer,
          mcqOptions: mcqOptions,
          mcqAnswers: mcqAnswers,
          subjectivePossibleAnswers: !isMcq && explanation.isNotEmpty ? [explanation] : [],
          explanation: QuillHelper.sanitizeMarkdownAndLatex(explanation),
        ),
      );
    }

    return results;
  }

  bool _blockLooksComplete(String block) {
    final hasOptions = _blockHasOptionsRegex.allMatches(block).length >= 2;
    return hasOptions || block.length > 75;
  }

  String _autoWrapInlineMath(String text) {
    if (text.contains(r'$') || text.startsWith('|')) return text;
    return text.replaceAllMapped(
      _inlineEquationRegex,
          (m) {
        final expr = m.group(1)!.trim();
        if (expr.length >= 3 && expr.length <= 28 && _mathCharCheckRegex.hasMatch(expr)) {
          return '\$$expr\$';
        }
        return m.group(0)!;
      },
    );
  }

  // ============================================================================
  // INLINE EDIT & QUESTION CARD ACTIONS
  // ============================================================================

  void updateMcqBestAnswer(String questionId, String optionId, bool selected) {
    if (!mcqBestAnswers.containsKey(questionId)) return;

    final index = generatedQuestions.indexWhere((q) => q.id == questionId);
    if (index == -1) return;
    final question = generatedQuestions[index];

    if (question.questionType == QuestionType.mcqSingleAnswer) {
      mcqBestAnswers[questionId]!.clear();
      if (selected) {
        mcqBestAnswers[questionId]!.add(optionId);
      }
    } else if (question.questionType == QuestionType.mcqMultipleAnswer) {
      if (selected && !mcqBestAnswers[questionId]!.contains(optionId)) {
        mcqBestAnswers[questionId]!.add(optionId);
      } else if (!selected) {
        mcqBestAnswers[questionId]!.remove(optionId);
      }
    }
    mcqBestAnswers[questionId]!.refresh();

    generatedQuestions[index] = question.copyWith(mcqAnswers: mcqBestAnswers[questionId]!.toList());
  }

  void removeQuestion(String questionId) {
    generatedQuestions.removeWhere((q) => q.id == questionId);
    editingQuestionIds.remove(questionId);
    markControllers.remove(questionId)?.dispose();
    timerControllers.remove(questionId)?.dispose();
    explanationControllers.remove(questionId)?.dispose();
    contentControllers.remove(questionId)?.dispose();
    final opts = optionControllers.remove(questionId);
    if (opts != null) {
      for (final c in opts) {
        c.dispose();
      }
    }
    mcqBestAnswers.remove(questionId);
    questionGeneratingStatus.remove(questionId);
  }

  void toggleEditMode(String questionId) {
    if (editingQuestionIds.contains(questionId)) {
      final index = generatedQuestions.indexWhere((q) => q.id == questionId);
      if (index != -1) {
        final q = generatedQuestions[index];

        List<McqOptionModel> updatedOptions = [];
        if (q.mcqOptions != null && optionControllers[questionId] != null) {
          for (int i = 0; i < q.mcqOptions!.length; i++) {
            if (i < optionControllers[questionId]!.length) {
              final cleanedOpt = QuillHelper.sanitizeMarkdownAndLatex(
                optionControllers[questionId]![i].text,
                isOption: true,
              );
              optionControllers[questionId]![i].text = cleanedOpt;
              updatedOptions.add(
                q.mcqOptions![i].copyWith(
                  text: cleanedOpt,
                ),
              );
            }
          }
        }

        final sanitizedContent = QuillHelper.sanitizeMarkdownAndLatex(
          contentControllers[questionId]!.text,
          isQuestionStem: true,
        );
        contentControllers[questionId]!.text = sanitizedContent;
        final sanitizedExp = QuillHelper.sanitizeMarkdownAndLatex(explanationControllers[questionId]!.text);

        generatedQuestions[index] = q.copyWith(
          questionContent: [
            {'type': 'markdown', 'data': sanitizedContent},
          ],
          mcqOptions: updatedOptions.isNotEmpty ? updatedOptions : q.mcqOptions,
          explanation: sanitizedExp,
          mark: double.tryParse(markControllers[questionId]!.text) ?? q.mark ?? 1.0,
          timer: int.tryParse(timerControllers[questionId]?.text ?? '') ?? q.timer ?? defaultQuestionTimer,
        );
      }
      editingQuestionIds.remove(questionId);
    } else {
      editingQuestionIds.add(questionId);
    }
  }

  Future<void> copyGeneratedQuestionsAsCsvArray(BuildContext context) async {
    if (generatedQuestions.isEmpty) return;

    final StringBuffer csvBuffer = StringBuffer();
    for (final q in generatedQuestions) {
      String typeStr = 'MCQ Single';
      if (q.questionType == QuestionType.mcqMultipleAnswer) {
        typeStr = 'MCQ Multiple';
      } else if (q.questionType == QuestionType.subjective) {
        typeStr = 'Subjective';
      }

      final String rawContent = (q.questionContent != null && q.questionContent!.isNotEmpty) ? QuillHelper.stripLeadingQuestionNumber(q.questionContent!.first['data']?.toString() ?? '') : '';
      final String singleLineContent = rawContent.replaceAll('\r\n', '\n').replaceAll('\n', r'\n').replaceAll('"', '""');

      final String markStr = (q.mark ?? 1).toInt().toString();
      final String timerStr = (q.timer ?? defaultQuestionTimer).toString();

      final List<String> opts = List.filled(6, '');
      final List<int> answerNumbers = [];
      if (q.mcqOptions != null) {
        for (int i = 0; i < q.mcqOptions!.length && i < 6; i++) {
          opts[i] = QuillHelper.stripLeadingOptionPrefix(q.mcqOptions![i].text ?? '').replaceAll('\r\n', '\n').replaceAll('\n', r'\n').replaceAll('"', '""');
          if (q.mcqAnswers != null && q.mcqAnswers!.contains(q.mcqOptions![i].id)) {
            answerNumbers.add(i + 1);
          }
        }
      }

      String ansStr = '';
      if (q.questionType == QuestionType.subjective) {
        ansStr = (q.subjectivePossibleAnswers ?? []).join(',');
      } else {
        ansStr = answerNumbers.join(',');
      }

      final String expStr = (q.explanation ?? '').replaceAll('\r\n', '\n').replaceAll('\n', r'\n').replaceAll('"', '""');

      csvBuffer.writeln(
        '"$typeStr","$singleLineContent","$markStr","$timerStr","${opts[0]}","${opts[1]}","${opts[2]}","${opts[3]}","${opts[4]}","${opts[5]}",$ansStr,"$expStr"',
      );
    }

    await Clipboard.setData(ClipboardData(text: csvBuffer.toString().trim()));
    if (!context.mounted) return;
    AppSnackbar.success(
      context,
      AppHelper.translate('copied_csv_array_success'),
    );
  }

  // ============================================================================
  // UNIVERSAL ENGLISH AI GENERATION (PURE QUESTION STEMS & PURE OPTIONS)
  // ============================================================================

  void _resetGeneratedQuestionsState() {
    editingQuestionIds.clear();
    generatedQuestions.clear();
    _disposeQuestionControllers();
    contentControllers.clear();
    optionControllers.clear();
    markControllers.clear();
    timerControllers.clear();
    explanationControllers.clear();
    mcqBestAnswers.clear();
    questionGeneratingStatus.clear();
  }

  void _initControllersForQuestion(QuestionModel q, {bool isSkeleton = false}) {
    final id = q.id!;
    final content = (q.questionContent != null && q.questionContent!.isNotEmpty) ? (q.questionContent!.first['data']?.toString() ?? '') : '';

    questionGeneratingStatus[id] = isSkeleton.obs;
    contentControllers[id] = TextEditingController(text: content);
    optionControllers[id] = (q.mcqOptions ?? []).map((e) => TextEditingController(text: e.text ?? '')).toList();
    markControllers[id] = TextEditingController(text: (q.mark ?? 1).toInt().toString());
    timerControllers[id] = TextEditingController(text: (q.timer ?? defaultQuestionTimer).toString());
    explanationControllers[id] = TextEditingController(text: q.explanation ?? '');
    mcqBestAnswers[id] = RxList<String>(q.mcqAnswers ?? []);
  }

  void _registerQuestionBatchIntoState(List<QuestionModel> questions, {bool isSkeleton = false}) {
    for (final q in questions) {
      _initControllersForQuestion(q, isSkeleton: isSkeleton);
    }
    generatedQuestions.addAll(questions);
  }

  Future<void> _generateDirectBatch(
      List<QuestionModel> skeletonBatch,
      int startIndex, {
        String? materialContext,
        List<String>? specificOutlines,
      }) async {
    final batchCount = skeletonBatch.length;
    final allowedTypes = selectedQuestionTypes.isEmpty ? [QuestionType.mcqSingleAnswer] : selectedQuestionTypes.toList();
    final questionTypesString = allowedTypes.map((type) => QuestionModel.questionTypeText(type)).join(', ');

    final outlineSection = (specificOutlines != null && specificOutlines.isNotEmpty)
        ? '\nSpecific sub-topics / outlines to cover in this batch:\n${specificOutlines.asMap().entries.map((e) => '- ${e.value}').join('\n')}\n'
        : '\nEnsure each of the $batchCount questions covers a distinct concept, scenario, or difficulty facet.\n';

    final materialSnippet = (materialContext != null && materialContext.trim().isNotEmpty) ? '\nSource Material Context:\n"""\n${materialContext.length > 10000 ? materialContext.substring(0, 10000) : materialContext}\n"""\n' : '';

    final batchPrompt =
    '''
Generate exactly $batchCount professional educational quiz questions based on the user's prompt and/or source material below.

User Prompt / Instruction: "${topicController.text.trim()}"
$outlineSection$materialSnippet
Allowed question types: $questionTypesString.

LANGUAGE & BILINGUAL AUTO-DETECTION RULES:
- Automatically detect and follow the language(s) requested or used in the User Prompt and/or Source Material.
- Fully support BILINGUAL or MULTILINGUAL questions (for example, Indonesian instructions requesting English reading comprehension questions, bilingual Indonesian-English science/math questions, or regional/foreign language passages).

CRITICAL FORMATTING INSTRUCTIONS (PURE QUESTIONS & OPTIONS FOR RANDOMIZATION):
1. PURE QUESTION CONTENT (NO QUESTION NUMBERS): NEVER include a question number (such as "1.", "6.", "No. 6", "Soal 6:", "(6)", or "6)") at the start of "content" because questions will be randomized in the exam. "content" must contain ONLY the pure question stem, stimulus passage, table, or numbered statements (like `1) ...\\n2) ...\\n3) ...\\n\\nQuestion...`).
2. PURE OPTIONS (NO OPTION LETTERS): NEVER prefix option strings with "A.", "B.", "C.", "D.", "E.", "a)", "(A)", or "1." because options will be randomized. Provide ONLY the pure answer text or LaTeX formula.
3. MARKDOWN TABLES: Whenever a question includes a table, each row of the Markdown table MUST be on its own newline (`\\n`), preceded and followed by a blank line (`\\n\\n`), NEVER collapsed onto a single line! Example:
  `Perhatikan tabel berikut ini!\\n\\n| No | Besaran | Satuan |\\n|---|---|---|\\n| 1 | Impuls | N s |\\n| 2 | Usaha | N m |\\n\\nDari tabel di atas...`
4. LATEX FORMULAS: Format all mathematical, statistical, physics, or chemical formulas in standard LaTeX wrapped in `\$` (inline) or `\$\$` (block), e.g., `\$\\hat{y} = a + bx\$`, `\$x = 0\$`.
5. STRICT LATEX PARENTHESIS RULE: NEVER wrap LaTeX expressions inside parentheses or template braces like `(\${k})`, `\${k}`, `(\$k\$)`, or `\\(...\\)`. Write standalone `\$k\$` directly without surrounding parentheses or `\${...}`.
6. For MCQ single answer type, provide 4 or 5 distinct options and set "correctAnswer" to the exact matching pure option string.
''';

    final completion = await openAIClient!.chat.completions.create(
      ChatCompletionCreateRequest(
        model: gptModel,
        messages: [
          ChatMessage.system(
            'You are an expert multilingual & bilingual curriculum designer and educator that outputs structured JSON quiz questions with pure unnumbered stems and pure unlettered options.',
          ),
          ChatMessage.user(batchPrompt),
        ],
        responseFormat: ResponseFormat.jsonSchema(
          name: 'QuestionBatch',
          description: 'A batch of quiz questions',
          strict: true,
          schema: {
            'type': 'object',
            'properties': {
              'count': {'type': 'integer', 'const': batchCount},
              'questions': {
                'type': 'array',
                'items': {
                  'type': 'object',
                  'properties': {
                    'type': {
                      'type': 'string',
                      'enum': allowedTypes.map((type) => QuestionModel.questionTypeText(type)).toList(),
                    },
                    'content': {'type': 'string'},
                    'mark': {'type': 'integer', 'minimum': 1, 'maximum': 10},
                    'options': {
                      'type': 'array',
                      'items': {'type': 'string'},
                    },
                    'correctAnswer': {
                      'type': ['string', 'array'],
                      'items': {'type': 'string'},
                    },
                    'explanation': {'type': 'string'},
                  },
                  'required': ['type', 'content', 'mark', 'options', 'correctAnswer', 'explanation'],
                  'additionalProperties': false,
                },
                'minItems': batchCount,
                'maxItems': batchCount,
              },
            },
            'required': ['count', 'questions'],
            'additionalProperties': false,
          },
        ),
      ),
    );

    final response = completion.choices.first.message.content;
    final decodedResponse = AppHelper.jsonDecodeHelper(response);
    final List<dynamic> questionsData = decodedResponse['questions'] as List<dynamic>;

    for (int i = 0; i < questionsData.length && i < skeletonBatch.length; i++) {
      final questionData = questionsData[i] as Map<String, dynamic>;
      final skeleton = skeletonBatch[i];
      _applyAiQuestionDataToSkeleton(skeleton, questionData, startIndex + i, notifyList: false);
    }
    generatedQuestions.refresh();
  }

  Future<List<String>> _generateQuestionOutlines(String topic, int count, {String? materialContext}) async {
    final contextSection = (materialContext != null && materialContext.trim().isNotEmpty) ? '\nReference Material from uploaded document:\n"""\n${materialContext.length > 12000 ? materialContext.substring(0, 12000) : materialContext}\n"""\n' : '';

    final outlinePrompt =
    '''
Generate a professional curriculum outline for $count educational quiz questions${topic.isNotEmpty ? ' based on: "$topic"' : ''}.
$contextSection
Automatically detect and use the language(s) of the prompt/material (supporting bilingual or multilingual contexts if present).
Return a JSON object with an array called "outlines" containing $count short, distinct string descriptions (without leading numbers) of the specific concept, stimulus, or scenario each question should cover.
''';

    final completion = await openAIClient!.chat.completions.create(
      ChatCompletionCreateRequest(
        model: gptModel,
        messages: [
          ChatMessage.system('You are an expert curriculum designer and educator.'),
          ChatMessage.user(outlinePrompt),
        ],
        responseFormat: ResponseFormat.jsonSchema(
          name: 'OutlineList',
          description: 'A list of question outlines',
          strict: true,
          schema: {
            'type': 'object',
            'properties': {
              'outlines': {
                'type': 'array',
                'items': {'type': 'string'},
              },
            },
            'required': ['outlines'],
            'additionalProperties': false,
          },
        ),
      ),
    );

    final response = completion.choices.first.message.content;
    final decoded = AppHelper.jsonDecodeHelper(response);
    return List<String>.from(decoded['outlines']);
  }

  /// Extracts all questions from the document without pre-guessing a question count or re-numbering lines!
  Future<void> _extractAndFormatDocumentQuestionsWithAi(String docText) async {
    final List<String> chunks = _splitDocumentIntoSafeChunks(docText, maxCharsPerChunk: 4200);
    final String extraUserInstruction = topicController.text.trim();
    final String authorId = selectedTeacher.value?.id ?? userController.userData.value?.id ?? '';

    totalTargetQuestions.value = chunks.length;
    progress.value = 0;

    for (int cIdx = 0; cIdx < chunks.length; cIdx++) {
      generationStatus.value = AppHelper.translate(
        'detecting_formatting_doc_batch',
        args: [(cIdx + 1).toString(), chunks.length.toString()],
      );

      final extractPrompt =
      '''
Extract and reformat ALL quiz/exam questions found in the following document segment into structured JSON.

${extraUserInstruction.isNotEmpty ? 'Additional User Instructions: "$extraUserInstruction"\n' : ''}
Auto-solve missing answer keys & explanations: ${autoCompleteMissingAnswersWithAi.value ? 'YES (if a question has no answer key or explanation in the text, determine the accurate correct answer and provide a concise explanation matching the question language)' : 'NO (only extract what is explicitly in the document)'}.

CRITICAL EXTRACTION & RANDOMIZATION-READY FORMATTING RULES:
1. EXTRACT EVERY QUESTION SEPARATELY: Extract every single question in this segment in exact sequence without skipping, merging two questions together, or truncating.
2. PURE QUESTION CONTENT (NO QUESTION NUMBERS): Strip ALL leading question numbers (such as "1.", "5.", "6.", "No. 6", "Soal 6:", "(6)", or "6)") from "content"! Because questions will be shuffled randomly in exams, "content" MUST contain ONLY the pure question stem, stimulus passage, quotes, tables, or numbered statement sub-items (e.g. `1) ...\\n2) ...\\n3) ...\\n\\nQuestion...`).
3. PURE OPTIONS (NO OPTION LETTERS): Strip ALL leading option prefixes (such as "A.", "B.", "C.", "D.", "E.", "a)", "(A)", "A -") and "[KEY]"/"[KUNCI]" markers from every string in the "options" array! Because options will be shuffled, each option MUST contain ONLY the pure answer text or LaTeX formula.
4. MARKDOWN TABLES: If a question contains a table, format it as a multi-line Markdown table where EVERY row is separated by `\\n` (NEVER join table rows onto a single line like `| A | B | |---|---| | 1 | 2 |`!). Put `\\n\\n` before and after the table.
5. LATEX FORMULAS: Convert ALL mathematical, statistical, physics, or chemistry formulas/equations into standard LaTeX wrapped in `\$` (inline) or `\$\$` (block), e.g., `\$\\hat{y} = a + bx\$`, `\$x = 0\$`, `\$\\frac{a}{b}\$`.
6. STRICT LATEX PARENTHESIS RULE: NEVER wrap LaTeX expressions inside parentheses or template braces like `(\${k})`, `\${k}`, `(\$k\$)`, or `\\(...\\)`. Always write clean `\$k\$`.
7. Set "type" to one of: "Multiple Choice Single Answer", "Multiple Choice Multiple Answer", or "Subjective".
8. Set "correctAnswer" to the exact matching pure option text (without "A.", "B.", etc.).

DOCUMENT SEGMENT (${cIdx + 1} of ${chunks.length}):
"""
${chunks[cIdx]}
"""
''';

      final completion = await openAIClient!.chat.completions.create(
        ChatCompletionCreateRequest(
          model: gptModel,
          messages: [
            ChatMessage.system(
              'You are a thorough, high-precision multilingual & bilingual educational document parser and LaTeX/Markdown table formatter. You extract every single question separately with pure unnumbered question stems and pure unlettered options.',
            ),
            ChatMessage.user(extractPrompt),
          ],
          responseFormat: ResponseFormat.jsonSchema(
            name: 'ExtractedQuestionBatch',
            description: 'Questions extracted and formatted from document segment',
            strict: true,
            schema: {
              'type': 'object',
              'properties': {
                'questions': {
                  'type': 'array',
                  'items': {
                    'type': 'object',
                    'properties': {
                      'type': {
                        'type': 'string',
                        'enum': [
                          'Multiple Choice Single Answer',
                          'Multiple Choice Multiple Answer',
                          'Subjective',
                        ],
                      },
                      'content': {'type': 'string'},
                      'mark': {'type': 'integer'},
                      'options': {
                        'type': 'array',
                        'items': {'type': 'string'},
                      },
                      'correctAnswer': {
                        'type': ['string', 'array'],
                        'items': {'type': 'string'},
                      },
                      'explanation': {'type': 'string'},
                    },
                    'required': ['type', 'content', 'mark', 'options', 'correctAnswer', 'explanation'],
                    'additionalProperties': false,
                  },
                },
              },
              'required': ['questions'],
              'additionalProperties': false,
            },
          ),
        ),
      );

      final response = completion.choices.first.message.content;
      final decoded = AppHelper.jsonDecodeHelper(response);
      final List<dynamic> questionsData = (decoded['questions'] as List<dynamic>?) ?? [];

      final List<QuestionModel> chunkQuestions = [];
      for (int i = 0; i < questionsData.length; i++) {
        final qData = questionsData[i] as Map<String, dynamic>;
        final tempId = AppHelper.generateRandomString(10);
        final skeleton = QuestionModel(
          id: tempId,
          authorisedUsers: [authorId],
          prompt: 'Extracted from ${uploadedDocument.value?.name ?? "Document"}',
          questionType: QuestionType.mcqSingleAnswer,
          questionContent: [
            {'type': 'markdown', 'data': ''},
          ],
          mark: 1.0,
          mcqOptions: [],
          mcqAnswers: [],
          subjectivePossibleAnswers: [],
          explanation: '',
        );

        final built = _buildQuestionFromAiData(skeleton, qData);
        _initControllersForQuestion(built, isSkeleton: false);
        chunkQuestions.add(built);
      }

      if (chunkQuestions.isNotEmpty) {
        generatedQuestions.addAll(chunkQuestions);
      }
      progress.value = cIdx + 1;
    }
  }

  /// Splits raw document text cleanly by paragraph/question boundaries without altering or re-numbering any text
  List<String> _splitDocumentIntoSafeChunks(String text, {int maxCharsPerChunk = 4200}) {
    if (text.length <= maxCharsPerChunk) return [text];

    final List<String> chunks = [];
    final List<String> lines = text.split('\n');
    final StringBuffer current = StringBuffer();

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i];
      final trimmed = line.trim();
      final bool isQuestionStart = !_statementLineRegex.hasMatch(trimmed) && _questionBoundaryRegex.hasMatch(trimmed);

      if (current.length >= maxCharsPerChunk && current.isNotEmpty && (isQuestionStart || (trimmed.isEmpty && current.length >= maxCharsPerChunk + 600) || current.length >= maxCharsPerChunk + 1400)) {
        chunks.add(current.toString().trim());
        current.clear();
      }
      current.writeln(line);
    }

    if (current.toString().trim().isNotEmpty) {
      chunks.add(current.toString().trim());
    }
    return chunks;
  }

  QuestionModel _buildQuestionFromAiData(
      QuestionModel skeleton,
      Map<String, dynamic> questionData,
      ) {
    final String typeText = (questionData['type'] ?? '').toString();
    // Always strip any leading question number so question content is 100% pure for random shuffling!
    final String markdownContent = QuillHelper.sanitizeMarkdownAndLatex(
      (questionData['content'] ?? '').toString(),
      isQuestionStem: true,
    );
    final int mark = (questionData['mark'] is int) ? (questionData['mark'] as int).clamp(1, 100) : (int.tryParse(questionData['mark']?.toString() ?? '1') ?? 1);

    final List<dynamic> rawOptions = (questionData['options'] as List<dynamic>?) ?? [];
    // Always strip any leading option letter (A., B., C., etc.) so options are 100% pure!
    final List<String> cleanedOptions = rawOptions
        .map(
          (e) => QuillHelper.sanitizeMarkdownAndLatex(
        e.toString(),
        isOption: true,
      ),
    )
        .where((e) => e.isNotEmpty)
        .toList();

    final dynamic correctAnswer = questionData['correctAnswer'];
    final String explanation = QuillHelper.sanitizeMarkdownAndLatex(
      (questionData['explanation'] ?? '').toString(),
    );

    QuestionType questionType = QuestionType.mcqSingleAnswer;
    final lowerType = typeText.toLowerCase();
    if (lowerType.contains('multiple') && !lowerType.contains('single')) {
      questionType = QuestionType.mcqMultipleAnswer;
    } else if (lowerType.contains('subjective') || lowerType.contains('essay')) {
      questionType = QuestionType.subjective;
    } else if (cleanedOptions.isEmpty) {
      questionType = QuestionType.subjective;
    }

    final List<McqOptionModel> mcqOptions = cleanedOptions.isNotEmpty ? cleanedOptions.map((optText) => McqOptionModel(id: AppHelper.generateRandomString(10), text: optText)).toList() : [];

    List<String> mcqAnswers = [];
    if ((questionType == QuestionType.mcqSingleAnswer || questionType == QuestionType.mcqMultipleAnswer) && mcqOptions.isNotEmpty) {
      final List<String> targetCorrectList = correctAnswer is List ? correctAnswer.map((e) => e.toString().trim()).toList() : (correctAnswer != null ? [correctAnswer.toString().trim()] : []);

      for (final ans in targetCorrectList) {
        final String rawTrimmedAns = ans.trim();
        int matchIdx = -1;

        if (_singleLetterKeyRegex.hasMatch(rawTrimmedAns)) {
          final idx = rawTrimmedAns.toUpperCase().codeUnitAt(0) - 65;
          if (idx >= 0 && idx < mcqOptions.length) matchIdx = idx;
        } else if (_singleDigitKeyRegex.hasMatch(rawTrimmedAns)) {
          final idx = int.parse(rawTrimmedAns) - 1;
          if (idx >= 0 && idx < mcqOptions.length) matchIdx = idx;
        }

        final cleanAns = QuillHelper.sanitizeMarkdownAndLatex(
          rawTrimmedAns,
          isOption: true,
        );

        if (matchIdx == -1 && cleanAns.isNotEmpty) {
          matchIdx = cleanedOptions.indexWhere(
                (opt) => opt == cleanAns || opt.toLowerCase() == cleanAns.toLowerCase(),
          );
        }

        if (matchIdx == -1 && cleanAns.isNotEmpty) {
          matchIdx = cleanedOptions.indexWhere(
                (opt) => opt.toLowerCase().contains(cleanAns.toLowerCase()) || cleanAns.toLowerCase().contains(opt.toLowerCase()),
          );
        }

        if (matchIdx != -1) {
          final optId = mcqOptions[matchIdx].id!;
          if (!mcqAnswers.contains(optId)) {
            mcqAnswers.add(optId);
          }
        }
      }

      if (mcqAnswers.isEmpty && mcqOptions.isNotEmpty) {
        mcqAnswers.add(mcqOptions.first.id!);
      }
      if (mcqAnswers.length > 1 && questionType == QuestionType.mcqSingleAnswer) {
        questionType = QuestionType.mcqMultipleAnswer;
      }
    }

    final List<String> subjectiveAnswers = questionType == QuestionType.subjective && correctAnswer != null ? (correctAnswer is List ? correctAnswer.map((e) => e.toString()).toList() : [correctAnswer.toString()]) : [];

    return QuestionModel(
      id: skeleton.id,
      authorisedUsers: skeleton.authorisedUsers,
      prompt: skeleton.prompt,
      questionType: questionType,
      questionContent: [
        {'type': 'markdown', 'data': markdownContent},
      ],
      mark: mark.toDouble(),
      timer: defaultQuestionTimer,
      mcqOptions: mcqOptions,
      mcqAnswers: mcqAnswers,
      subjectivePossibleAnswers: subjectiveAnswers,
      subjectiveAutoValidate: false,
      explanation: explanation,
    );
  }

  void _applyAiQuestionDataToSkeleton(
      QuestionModel skeleton,
      Map<String, dynamic> questionData,
      int targetIndex, {
        bool notifyList = true,
      }) {
    final updatedQuestion = _buildQuestionFromAiData(skeleton, questionData);
    generatedQuestions[targetIndex] = updatedQuestion;

    final markdownContent = (updatedQuestion.questionContent?.isNotEmpty ?? false) ? (updatedQuestion.questionContent!.first['data']?.toString() ?? '') : '';

    contentControllers[skeleton.id!]!.text = markdownContent;
    final oldOpts = optionControllers[skeleton.id!];
    if (oldOpts != null) {
      for (final c in oldOpts) {
        c.dispose();
      }
    }
    optionControllers[skeleton.id!] = (updatedQuestion.mcqOptions ?? []).map((e) => TextEditingController(text: e.text)).toList();
    markControllers[skeleton.id!]!.text = (updatedQuestion.mark ?? 1).toInt().toString();
    timerControllers[skeleton.id!]?.text = (updatedQuestion.timer ?? defaultQuestionTimer).toString();
    explanationControllers[skeleton.id!]!.text = updatedQuestion.explanation ?? '';
    mcqBestAnswers[skeleton.id!] = RxList<String>(updatedQuestion.mcqAnswers ?? []);

    questionGeneratingStatus[skeleton.id!]!.value = false;
    if (notifyList) {
      generatedQuestions.refresh();
    }
  }

  Future<bool> generateQuestions(BuildContext context) async {
    if (selectedQuestionGroup.value == null) {
      AppSnackbar.error(context, AppHelper.translate('please_select_question_group'));
      return false;
    }

    final bool isDocMode = creationMode.value == 'document' && uploadedDocument.value != null;

    if (isDocMode && extractedDocumentText.value.trim().isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('document_empty_error'));
      return false;
    }

    if (!isDocMode && (topicController.text.trim().isEmpty || selectedQuestionTypes.isEmpty)) {
      AppSnackbar.error(context, AppHelper.translate('please_complete_required_fields'));
      return false;
    }

    if (openAIClient == null) {
      if (isDocMode && documentProcessMode.value == 'extract') {
        extractQuestionsLocallyFromDocument(context);
        return generatedQuestions.isNotEmpty;
      }
      errorMessage.value = AppHelper.translate('openai_api_key_not_configured');
      AppSnackbar.error(context, errorMessage.value);
      return false;
    }

    isGenerating.value = true;
    progress.value = 0;
    errorMessage.value = '';
    _resetGeneratedQuestionsState();

    try {
      if (isDocMode && documentProcessMode.value == 'extract') {
        await _extractAndFormatDocumentQuestionsWithAi(extractedDocumentText.value);
        generationStatus.value = AppHelper.translate('extraction_complete');
        return true;
      }

      final int targetCount = numQuestions.value;
      totalTargetQuestions.value = targetCount;

      final allowedTypes = selectedQuestionTypes.isEmpty ? [QuestionType.mcqSingleAnswer] : selectedQuestionTypes.toList();
      final String authorId = selectedTeacher.value?.id ?? userController.userData.value?.id ?? '';

      // Fast path: for <= 8 questions, skip separate outline call and generate directly in 1 pass
      if (targetCount <= 8) {
        generationStatus.value = AppHelper.translate(
          'expanding_questions_batch',
          args: ['1', '1'],
        );

        final List<QuestionModel> skeletons = List.generate(targetCount, (i) {
          final tempId = AppHelper.generateRandomString(10);
          return QuestionModel(
            id: tempId,
            authorisedUsers: [authorId],
            prompt: topicController.text.trim(),
            questionType: allowedTypes[i % allowedTypes.length],
            questionContent: [
              {'type': 'markdown', 'data': '_${AppHelper.translate("generating")}_'},
            ],
            mark: 1,
            timer: defaultQuestionTimer,
            mcqOptions: [],
            mcqAnswers: [],
            subjectivePossibleAnswers: [],
            explanation: '',
          );
        });

        _registerQuestionBatchIntoState(skeletons, isSkeleton: true);
        await _generateDirectBatch(
          skeletons,
          0,
          materialContext: isDocMode ? extractedDocumentText.value : null,
        );
        progress.value = targetCount;
        generationStatus.value = AppHelper.translate('extraction_complete');
        return true;
      }

      // Multi-batch path for > 8 questions
      generationStatus.value = AppHelper.translate('drafting_curriculum_outline');
      final outlines = await _generateQuestionOutlines(
        topicController.text.trim(),
        targetCount,
        materialContext: isDocMode ? extractedDocumentText.value : null,
      );

      final List<QuestionModel> skeletons = [];
      for (int i = 0; i < outlines.length; i++) {
        final tempId = AppHelper.generateRandomString(10);
        final cleanOutline = QuillHelper.stripLeadingQuestionNumber(outlines[i]);
        final defaultMarkdown = '_${AppHelper.translate("drafting_question_regarding")}_\n\n**$cleanOutline**';

        skeletons.add(
          QuestionModel(
            id: tempId,
            authorisedUsers: [authorId],
            prompt: cleanOutline,
            questionType: allowedTypes[i % allowedTypes.length],
            questionContent: [
              {'type': 'markdown', 'data': defaultMarkdown},
            ],
            mark: 1,
            timer: defaultQuestionTimer,
            mcqOptions: [],
            mcqAnswers: [],
            subjectivePossibleAnswers: [],
            explanation: '',
          ),
        );
      }
      _registerQuestionBatchIntoState(skeletons, isSkeleton: true);

      const int batchSize = 5;
      for (int i = 0; i < generatedQuestions.length; i += batchSize) {
        final end = (i + batchSize < generatedQuestions.length) ? i + batchSize : generatedQuestions.length;
        final skeletonBatch = generatedQuestions.sublist(i, end);
        final batchOutlines = outlines.sublist(i, end);

        generationStatus.value = AppHelper.translate(
          'expanding_questions_batch',
          args: [
            ((i ~/ batchSize) + 1).toString(),
            (generatedQuestions.length / batchSize).ceil().toString(),
          ],
        );
        await _generateDirectBatch(
          skeletonBatch,
          i,
          materialContext: isDocMode ? extractedDocumentText.value : null,
          specificOutlines: batchOutlines,
        );
        progress.value = end;
      }

      generationStatus.value = AppHelper.translate('extraction_complete');
      return true;
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('error_generating_questions')}: $e';
      AppSnackbar.error(context, errorMessage.value);
      return false;
    } finally {
      isGenerating.value = false;
    }
  }

  Future<void> saveQuestions(BuildContext context) async {
    if (isSaving.value) return;

    if (generatedQuestions.isEmpty) {
      errorMessage.value = AppHelper.translate('no_questions_to_save');
      AppSnackbar.error(context, errorMessage.value);
      return;
    }

    if (selectedQuestionGroup.value == null) {
      AppSnackbar.error(context, AppHelper.translate('please_select_question_group'));
      return;
    }

    for (var qId in editingQuestionIds.toList()) {
      toggleEditMode(qId);
    }

    isSaving.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();
      for (int i = 0; i < generatedQuestions.length; i++) {
        final question = generatedQuestions[i];
        final ref = _firestoreRef.questionRef.doc();

        if ((question.mcqAnswers == null || question.mcqAnswers!.isEmpty) && (question.questionType == QuestionType.mcqSingleAnswer || question.questionType == QuestionType.mcqMultipleAnswer)) {
          errorMessage.value = '${AppHelper.translate('please_select_correct_answer')} (#${i + 1})';
          AppSnackbar.error(context, errorMessage.value);
          isSaving.value = false;
          return;
        }

        List questionContent = question.questionContent!;
        if (questionContent.first['type'] == 'markdown') {
          final markdownContent = QuillHelper.sanitizeMarkdownAndLatex(
            questionContent.first['data'] as String,
            isQuestionStem: true,
          );
          questionContent = [
            {'type': 'text', 'data': markdownContent},
          ];
        }

        final List<McqOptionModel>? cleanMcqOptions = question.mcqOptions
            ?.map(
              (o) => o.copyWith(
            text: QuillHelper.sanitizeMarkdownAndLatex(o.text ?? '', isOption: true),
          ),
        )
            .toList();

        final String? resolvedAuthorId = selectedTeacher.value?.id ??
            ((selectedQuestionGroup.value?.authorId?.isNotEmpty ?? false) ? selectedQuestionGroup.value!.authorId : null) ??
            userController.userData.value?.id;
        final questionData = QuestionModel(
          id: ref.id,
          authorId: resolvedAuthorId,
          authorisedUsers: [resolvedAuthorId ?? ''],
          prompt: question.prompt,
          groupId: selectedQuestionGroup.value!.id,
          questionContent: questionContent,
          questionType: question.questionType,
          mark: question.mark ?? 1.0,
          timer: question.timer ?? defaultQuestionTimer,
          mcqOptions: cleanMcqOptions,
          mcqAnswers: question.mcqAnswers,
          subjectivePossibleAnswers: question.subjectivePossibleAnswers,
          subjectiveAutoValidate: question.subjectiveAutoValidate,
          crosswordGrid: question.crosswordGrid,
          crosswordAnswers: question.crosswordAnswers,
          explanation: QuillHelper.sanitizeMarkdownAndLatex(question.explanation ?? ''),
          createdAt: Timestamp.now(),
        );
        batch.set(ref, questionData.toFirestore(), SetOptions(merge: true));
      }

      await batch.commit();
      if (!context.mounted) return;
      AppSnackbar.success(context, AppHelper.translate('questions_saved_successfully'));
      Navigator.pop(context, true);
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('error_saving_questions')}: $e';
      AppSnackbar.error(context, errorMessage.value);
    } finally {
      isSaving.value = false;
    }
  }
}