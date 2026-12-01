import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:get/get.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:markdown_quill/markdown_quill.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/quill_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class QuestionImportFolderNode {
  final QuestionGroupModel group;
  final int depth;
  QuestionImportFolderNode(this.group, this.depth);
}

class QuestionImportController extends GetxController {
  final QuestionGroupModel? initialGroup;
  QuestionImportController({this.initialGroup});

  // ============================================================================
  // PRE-COMPILED STATIC REGEXPS (Zero Re-Allocation Overhead in Loops)
  // ============================================================================
  static final RegExp _csvHeaderTypeRegex = RegExp(
    r'"?(?:MCQ\s*Single|MCQ\s*Multiple|Subjective)"?\s*,',
    caseSensitive: false,
  );
  static final RegExp _codeFenceStartRegex = RegExp(r'^```[a-zA-Z]*\s*\n?', multiLine: true);
  static final RegExp _codeFenceEndRegex = RegExp(r'\n?```\s*$', multiLine: true);
  static final RegExp _smartOpenQuoteRegex = RegExp(r'(^|[,;\t\n])\s*[“”„]');
  static final RegExp _smartCloseQuoteRegex = RegExp(r'[“”„]\s*(?=[,;\t\n]|$)');
  static final RegExp _answerSplitRegex = RegExp(r'[,|;\s]+');
  static final RegExp _numericAnswerRegex = RegExp(r'^[0-9]+$');
  static final RegExp _alphaAnswerRegex = RegExp(r'^[a-zA-Z]$');

  static final RegExp _wBrRegex = RegExp(r'<w:br[^>]*/?>');
  static final RegExp _wCrRegex = RegExp(r'<w:cr[^>]*/?>');
  static final RegExp _wTabRegex = RegExp(r'<w:tab[^>]*/?>');
  static final RegExp _wBodyBlockRegex = RegExp(
    r'<w:tbl(?:\s[^>]*)?>[\s\S]*?</w:tbl>|<w:p(?:\s[^>]*)?>[\s\S]*?</w:p>',
  );
  static final RegExp _wTrRegex = RegExp(r'<w:tr(?:\s[^>]*)?>([\s\S]*?)</w:tr>');
  static final RegExp _wTcRegex = RegExp(r'<w:tc(?:\s[^>]*)?>([\s\S]*?)</w:tc>');
  static final RegExp _wTRegex = RegExp(r'<w:t[^>]*>([\s\S]*?)</w:t>');
  static final RegExp _optHighlightPrefixRegex = RegExp(r'^[A-Fa-f][\.\)\s]');

  static final RegExp _pdfStreamRegex = RegExp(r'stream[\r\n]+');
  static final RegExp _btEtRegex = RegExp(r'BT([\s\S]*?)ET');
  static final RegExp _pdfLiteralRegex = RegExp(r'\((?:\\.|[^\\)])*\)');

  static final RegExp _qStartRegex = RegExp(
    r'^(?:(?:Soal|Nomor|No\.?|Question|Pertanyaan|Q)\s*(?:No\.?\s*)?)?[\(\[]?(\d{1,3})[\)\]\.\-:]\s+(.+)$',
    caseSensitive: false,
  );
  static final RegExp _stmtLineRegex = RegExp(r'^\s*\d\)\s+');
  static final RegExp _blockOptsRegex = RegExp(r'^\s*[A-Da-d][\.\)]\s+', multiLine: true);
  static final RegExp _optLineRegex = RegExp(r'^([A-Fa-f])[\.\)]\s+(.+)$');
  static final RegExp _keyLineRegex = RegExp(
    r'^(?:Kunci|Jawaban|Answer|Ans)\s*[:=]\s*([A-Fa-f1-6])',
    caseSensitive: false,
  );
  static final RegExp _singleLetterKeyRegex = RegExp(r'^[A-F]$');
  static final RegExp _singleDigitKeyRegex = RegExp(r'^[1-6]$');

  static final RegExp _latexBlockOrInlineRegex = RegExp(r'(\$\$[\s\S]*?\$\$|\$[\s\S]*?\$)', multiLine: true);
  static final RegExp _leadingIndentRegex = RegExp(r'^( +|\t+)(?=\S)', multiLine: true);
  static final RegExp _trailingLineSpaceRegex = RegExp(r'(\S)[ \t]*$', multiLine: true);
  static final RegExp _multiNewlineRegex = RegExp(r'\n{3,}');

  final UserController userController = Get.find<UserController>();
  final FirestoreReferences _firestoreRef = Get.find<FirestoreReferences>();

  final RxBool isLoading = false.obs;
  final RxBool isSaving = false.obs;
  final RxString errorMessage = ''.obs;

  final Rxn<QuestionGroupModel> selectedQuestionGroup = Rxn<QuestionGroupModel>();
  final Rxn<UserModel> selectedTeacher = Rxn<UserModel>();

  final RxList<QuestionModel> importedQuestions = RxList<QuestionModel>([]);
  final Rxn<PlatformFile> selectedFile = Rxn<PlatformFile>();

  final TextEditingController csvTextController = TextEditingController();
  final TextEditingController rawQuestionsForPromptController = TextEditingController();
  final RxBool hasCsvText = false.obs;

  // State for Smart Copy Prompt Builder (Universal English Prompt)
  final RxString promptDefaultMark = '1'.obs;
  final RxString promptDefaultTimer = '120'.obs;
  final RxBool promptAutoSolveKeys = true.obs;
  final RxBool promptAutoExplanation = false.obs;
  final RxBool showPromptCustomization = false.obs;
  final RxBool showPromptPreview = false.obs;

  final TextEditingController editExplanationController = TextEditingController();
  quill.QuillController? activeQuillController;
  final FocusNode quillFocusNode = FocusNode();
  final ScrollController quillScrollController = ScrollController();

  late MarkdownToDelta _mdToDelta;
  late DeltaToMarkdown _deltaToMd;

  final RxnInt editingContentIndex = RxnInt(null);
  final RxnInt editingExplanationIndex = RxnInt(null);

  @override
  void onInit() {
    super.onInit();
    ever<QuestionGroupModel?>(selectedQuestionGroup, _syncTeacherFromGroup);
    if (initialGroup != null) {
      selectedQuestionGroup.value = initialGroup;
      _syncTeacherFromGroup(initialGroup);
    }
    final mdDocument = md.Document(
      encodeHtml: false,
      extensionSet: md.ExtensionSet.gitHubFlavored,
    );
    _mdToDelta = MarkdownToDelta(markdownDocument: mdDocument);
    _deltaToMd = DeltaToMarkdown();

    csvTextController.addListener(() {
      final bool nonEmpty = csvTextController.text.isNotEmpty;
      if (hasCsvText.value != nonEmpty) {
        hasCsvText.value = nonEmpty;
      }
    });
  }

  @override
  void onClose() {
    csvTextController.dispose();
    rawQuestionsForPromptController.dispose();
    editExplanationController.dispose();
    activeQuillController?.dispose();
    quillFocusNode.dispose();
    quillScrollController.dispose();
    super.onClose();
  }

  Future<void> _syncTeacherFromGroup(QuestionGroupModel? group) async {
    final String? folderAuthorId = group?.authorId;
    if (folderAuthorId == null || folderAuthorId.isEmpty) return;
    if (selectedTeacher.value?.id == folderAuthorId) return;

    final folderOwner = await UserService.getUserById(folderAuthorId);
    if (folderOwner != null && selectedQuestionGroup.value?.id == group?.id) {
      selectedTeacher.value = folderOwner;
    }
  }

  Future<List<QuestionImportFolderNode>> getAllPotentialParents() async {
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

      List<QuestionImportFolderNode> result = [];
      void traverse(String? parentId, int depth) {
        final children = childrenMap[parentId] ?? [];
        children.sort((a, b) => (a.title ?? '').toLowerCase().compareTo((b.title ?? '').toLowerCase()));
        for (var child in children) {
          result.add(QuestionImportFolderNode(child, depth));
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

  // ============================================================================
  // UNIVERSAL ENGLISH PROMPT GENERATOR (PURE UNNUMBERED STEMS & PURE OPTIONS)
  // ============================================================================

  /// Builds a universal English prompt that formats any questions into single-line CSV Array with \n and $...$ LaTeX
  String buildAiFormatPrompt({bool includeRawQuestions = false}) {
    final String markVal = promptDefaultMark.value.trim().isEmpty ? '1' : promptDefaultMark.value.trim();
    final String timerVal = promptDefaultTimer.value.trim().isEmpty ? '120' : promptDefaultTimer.value.trim();
    final String keyInstruction = promptAutoSolveKeys.value ? 'If a question does not include an answer key, accurately determine the correct option number.' : 'Set the Answers column strictly according to the provided answer key.';
    final String expInstruction = promptAutoExplanation.value ? 'Provide a brief, clear explanation in the Explanation column (using LaTeX \$...\$ for any math).' : 'If no explanation is provided, leave the Explanation column empty as "".';

    final String rawQuestionsText = rawQuestionsForPromptController.text.trim();
    final String bottomSection = (includeRawQuestions && rawQuestionsText.isNotEmpty) ? '\nQUESTIONS TO REFORMAT:\n$rawQuestionsText' : '\nQUESTIONS TO REFORMAT:\n[Paste your questions below]';

    return '''Reformat ALL questions below into a single-line CSV Array format with the exact column order:
Type,Question Content,Mark,Timer (Second),Option 1,Option 2,Option 3,Option 4,Option 5,Option 6,Answers,Explanation

Examples of the exact required output format:
"MCQ Single","Budaya bahari di perairan Kepulauan Nusantara dibuktikan dengan adanya berbagai jenis perahu dan kapal yang memiliki beragam fungsi. Berikut yang bukan merupakan fungsi dari kapal-kapal dan perahu tersebut adalah ...................","$markVal","$timerVal","Merupakan alat penghubung antarpulau","Tempat tinggal sementara bagi para pelaut ketika sedang berlayar","Sebagai alat angkut dari berbagai jenis barang, termasuk manusia","Sebagai sarana rekreasi para raja dan pejabat istana","Sebagai sarana penangkap ikan bagi para nelayan","",4,""
"MCQ Single","Perhatikan pernyataan-pernyataan di bawah ini.\\n1) Letak Indonesia strategis, yaitu berada di jalur pelayaran yang menghubungkan negara Barat dan Timur.\\n2) Pola angin musim yang berubah setiap enam bulan sekali, memudahkan kapal-kapal dagang asing singgah di Indonesia dalam waktu yang cukup lama.\\n3) Kerajaan Hindu-Buddha di Indonesia mendukung penyebaran Hindu-Buddha.\\n4) Agama dan kebudayaan Hindu-Buddha tidak mengenal sitem kasta.\\n5) Kaum brahmana aktif menyebarkan ajarannya ke seluruh dunia.\\n\\nFaktor geografis yang memudahkan masuknya agama dan kebudayaan Hindu-Buddha ke Indonesia ditunjukkan nomor .................","$markVal","$timerVal","1) dan 2)","1) dan 3)","2) dan 3)","3) dan 4)","4) dan 5)","",1,""
"MCQ Single","Pada persamaan regresi \$\\hat{y} = a + bx\$, nilai \$a\$ merupakan nilai \$\\hat{y}\$ ketika...","2","$timerVal","\$x = 1\$","\$x = a\$","\$x = 0\$","\$x = b\$","\$x = -1\$","",3,""

STRICT FORMATTING RULES:
1. Extract EVERY SINGLE question completely from start to finish without skipping, merging, or truncating. Automatically detect and preserve the original language(s) of the questions and options, including bilingual or multilingual questions.
2. PURE QUESTION CONTENT (NO QUESTION NUMBERS): Strip ALL leading question numbers (such as "1.", "6.", "No. 6", "Soal 6:", "(6)", or "6)") from Question Content! Because questions will be shuffled randomly in exams, Question Content must contain ONLY the pure question stem, stimulus passage, table, or numbered statement sub-items (like `1) ...\\n2) ...`).
3. PURE OPTIONS (NO OPTION LETTERS): Strip ALL leading option letters (such as "A.", "B.", "C.", "D.", "E.", "a)", "(A)", "A -") from Option 1 to Option 6! If a question only has 4 or 5 options, keep Option 5 / Option 6 as empty quotes `""`.
4. All passages, numbered statement lists (1), 2), 3)), tables, and quotes MUST be placed on a SINGLE CSV LINE per question using literal `\\n` and `\\n\\n` codes.
5. MARKDOWN TABLES: If a question contains a table, separate every table row with literal `\\n` and surround the table with `\\n\\n` (e.g. `Perhatikan tabel berikut!\\n\\n| No | Besaran | Satuan |\\n|---|---|---|\\n| 1 | Impuls | N s |\\n| 2 | Usaha | N m |\\n\\nDari tabel di atas...`). NEVER join table rows with spaces like `| A | B | |---|---|`!
6. LATEX FORMULAS: Ensure ALL mathematical, statistical, physics, or chemical formulas use standard LaTeX wrapped in `\$...\$` (for example: `\$\\hat{y} = a + bx\$`, `\$x = 0\$`, `\$\\frac{a}{b}\$`).
7. NO PARENTHESIZED LATEX: NEVER wrap LaTeX inside parentheses or template braces such as `(\${k})`, `\${k}`, `(\$k\$)`, or `\\(...\\)`. Always write clean standalone `\$k\$`.
8. Set Type to `"MCQ Single"`, `"MCQ Multiple"` (separate multiple correct option numbers with a comma, e.g. `"1,3"`), or `"Subjective"`.
9. Set Answers to the 1-based option index (1=A, 2=B, 3=C, 4=D, 5=E, 6=F). $keyInstruction
10. $expInstruction
11. Output ONLY the raw CSV rows inside a single code block (without the header row and without extra conversational text) so it can be copied and pasted directly.$bottomSection''';
  }

  Future<void> copyAiFormatPrompt(BuildContext context, {bool includeRawQuestions = false}) async {
    final promptText = buildAiFormatPrompt(
      includeRawQuestions: includeRawQuestions || rawQuestionsForPromptController.text.trim().isNotEmpty,
    );
    await Clipboard.setData(ClipboardData(text: promptText));
    if (!context.mounted) return;
    AppSnackbar.success(
      context,
      rawQuestionsForPromptController.text.trim().isNotEmpty ? AppHelper.translate('prompt_and_questions_copied') : AppHelper.translate('prompt_copied_successfully'),
    );
  }

  Future<void> pickWordOrPdfForPromptOrImport(BuildContext context) async {
    try {
      final PlatformFile? file = await StorageService.pickFile(
        allowedType: ['docx', 'pdf', 'txt'],
      );
      if (file == null) return;

      final Uint8List bytes = await file.readAsBytes();
      if (bytes.isEmpty) return;

      final String ext = (file.extension ?? '').toLowerCase();
      String extracted = '';
      if (ext == 'docx') {
        extracted = _extractTextFromDocx(bytes);
      } else if (ext == 'pdf') {
        extracted = _extractTextFromPdf(bytes);
      } else {
        extracted = utf8.decode(bytes, allowMalformed: true);
      }

      extracted = QuillHelper.sanitizeMarkdownAndLatex(extracted.trim());
      if (extracted.isEmpty) {
        if (!context.mounted) return;
        AppSnackbar.error(context, AppHelper.translate('document_text_empty_warning'));
        return;
      }

      rawQuestionsForPromptController.text = extracted;
      showPromptCustomization.value = true;

      if (!context.mounted) return;
      await copyAiFormatPrompt(context, includeRawQuestions: true);
    } catch (e) {
      if (!context.mounted) return;
      AppSnackbar.error(context, '${AppHelper.translate('failed_to_read_file')}: $e');
    }
  }

  Future<void> pasteFromClipboard(BuildContext context, {bool autoProcess = false}) async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      if (!context.mounted) return;
      AppSnackbar.error(context, AppHelper.translate('clipboard_is_empty'));
      return;
    }

    csvTextController.text = text;
    if (!context.mounted) return;
    if (autoProcess) {
      processCsvInput(context);
    } else {
      AppSnackbar.success(context, AppHelper.translate('pasted_from_clipboard'));
    }
  }

  void insertSampleCsvData(BuildContext context) {
    csvTextController.text = '''"MCQ Single","Budaya bahari di perairan Kepulauan Nusantara dibuktikan dengan adanya berbagai jenis perahu dan kapal yang memiliki beragam fungsi. Berikut yang bukan merupakan fungsi dari kapal-kapal dan perahu tersebut adalah ...................","1","120","Merupakan alat penghubung antarpulau","Tempat tinggal sementara bagi para pelaut ketika sedang berlayar","Sebagai alat angkut dari berbagai jenis barang, termasuk manusia","Sebagai sarana rekreasi para raja dan pejabat istana","Sebagai sarana penangkap ikan bagi para nelayan","",4,""
"MCQ Single","Perhatikan pernyataan-pernyataan di bawah ini.\\n1) Letak Indonesia strategis, yaitu berada di jalur pelayaran yang menghubungkan negara Barat dan Timur.\\n2) Pola angin musim yang berubah setiap enam bulan sekali, memudahkan kapal-kapal dagang asing singgah di Indonesia dalam waktu yang cukup lama.\\n3) Kerajaan Hindu-Buddha di Indonesia mendukung penyebaran Hindu-Buddha.\\n4) Agama dan kebudayaan Hindu-Buddha tidak mengenal sitem kasta.\\n5) Kaum brahmana aktif menyebarkan ajarannya ke seluruh dunia.\\n\\nFaktor geografis yang memudahkan masuknya agama dan kebudayaan Hindu-Buddha ke Indonesia ditunjukkan nomor .................","1","120","1) dan 2)","1) dan 3)","2) dan 3)","3) dan 4)","4) dan 5)","",1,""
"MCQ Single","Pada persamaan regresi \$\\hat{y} = a + bx\$, nilai \$a\$ merupakan nilai \$\\hat{y}\$ ketika...","2","120","\$x = 1\$","\$x = a\$","\$x = 0\$","\$x = b\$","\$x = -1\$","",3,""''';

    processCsvInput(context);
  }

  // ============================================================================
  // EXCEL TEMPLATE & MULTI-FORMAT UPLOAD (.XLSX, .XLS, .CSV, .DOCX, .PDF)
  // ============================================================================

  Future<void> downloadTemplate(BuildContext context) async {
    try {
      var excel = Excel.createExcel();
      String sheetName = 'Questions';
      Sheet sheetObject = excel[sheetName];
      excel.setDefaultSheet(sheetName);

      if (excel.tables.keys.contains('Sheet1')) {
        excel.delete('Sheet1');
      }

      sheetObject.appendRow([
        TextCellValue('Type (MCQ Single, MCQ Multiple, Subjective)'),
        TextCellValue('Question Content'),
        TextCellValue('Mark'),
        TextCellValue('Timer (Seconds)'),
        TextCellValue('Option 1'),
        TextCellValue('Option 2'),
        TextCellValue('Option 3'),
        TextCellValue('Option 4'),
        TextCellValue('Option 5'),
        TextCellValue('Option 6'),
        TextCellValue('Answers (Single: 1 | Multi: 1,3 or 1|3 | Subj: tags)'),
        TextCellValue('Explanation'),
      ]);

      sheetObject.appendRow([
        TextCellValue('MCQ Single'),
        TextCellValue('Pada persamaan regresi \$\\hat{y} = a + bx\$, nilai \$a\$ merupakan nilai \$\\hat{y}\$ ketika...'),
        TextCellValue('2'),
        TextCellValue('120'),
        TextCellValue('\$x = 1\$'),
        TextCellValue('\$x = a\$'),
        TextCellValue('\$x = 0\$'),
        TextCellValue('\$x = b\$'),
        TextCellValue('\$x = -1\$'),
        TextCellValue(''),
        TextCellValue('3'),
        TextCellValue('Substitute \$x = 0\$ to obtain \$\\hat{y} = a + b(0) = a\$.'),
      ]);

      sheetObject.appendRow([
        TextCellValue('MCQ Multiple'),
        TextCellValue('Which of the following numbers are prime numbers?'),
        TextCellValue('1'),
        TextCellValue('120'),
        TextCellValue('2'),
        TextCellValue('4'),
        TextCellValue('5'),
        TextCellValue('9'),
        TextCellValue(''),
        TextCellValue(''),
        TextCellValue('1,3'),
        TextCellValue('2 and 5 only have two positive divisors (1 and themselves).'),
      ]);

      var fileBytes = excel.save();
      if (fileBytes != null) {
        await FileSaver.instance.saveFile(
          name: 'SkulHub_Question_Import_Template',
          bytes: Uint8List.fromList(fileBytes),
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
        if (!context.mounted) return;
        AppSnackbar.success(context, AppHelper.translate('template_downloaded_successfully'));
      }
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate('failed_to_download_template', args: [e.toString()]));
    }
  }

  Future<void> pickExcelFile(BuildContext context) async {
    try {
      final PlatformFile? file = await StorageService.pickFile(
        allowedType: ['xlsx', 'xls', 'csv', 'docx', 'pdf'],
      );
      if (file == null) return;

      selectedFile.value = file;
      final String ext = (file.extension ?? '').toLowerCase();

      if (ext == 'xlsx' || ext == 'xls') {
        final Uint8List bytes = await file.readAsBytes();
        if (!context.mounted) return;
        await _parseExcel(context, bytes, file.name);
      } else if (ext == 'csv') {
        final Uint8List bytes = await file.readAsBytes();
        csvTextController.text = utf8.decode(bytes, allowMalformed: true);
        if (!context.mounted) return;
        processCsvInput(context);
      } else if (ext == 'docx' || ext == 'pdf') {
        if (!context.mounted) return;
        await _parseWordOrPdfImport(context, file);
      }
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('error_picking_file')}: $e';
      if (context.mounted) {
        AppSnackbar.error(context, errorMessage.value);
      }
    }
  }

  Future<void> _parseWordOrPdfImport(BuildContext context, PlatformFile file) async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final Uint8List bytes = await file.readAsBytes();
      final String ext = (file.extension ?? '').toLowerCase();
      final String text = ext == 'docx' ? _extractTextFromDocx(bytes) : _extractTextFromPdf(bytes);

      if (text.trim().isEmpty) {
        if (!context.mounted) return;
        AppSnackbar.error(context, AppHelper.translate('document_text_empty_warning'));
        return;
      }

      if (_csvHeaderTypeRegex.hasMatch(text)) {
        csvTextController.text = text;
        if (!context.mounted) return;
        processCsvInput(context);
        return;
      }

      final structured = _parseStructuredDocumentQuestions(text);
      if (structured.isNotEmpty) {
        importedQuestions.assignAll(structured);
        if (!context.mounted) return;
        AppSnackbar.success(
          context,
          AppHelper.translate(
            'loaded_questions_from_file',
            args: [structured.length.toString(), file.name],
          ),
        );
      } else {
        rawQuestionsForPromptController.text = QuillHelper.sanitizeMarkdownAndLatex(text);
        showPromptCustomization.value = true;
        if (!context.mounted) return;
        await copyAiFormatPrompt(context, includeRawQuestions: true);
      }
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('failed_to_read_file')}: $e';
      if (context.mounted) AppSnackbar.error(context, errorMessage.value);
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _parseExcel(BuildContext context, List<int> bytes, String fileName) async {
    isLoading.value = true;
    errorMessage.value = '';

    try {
      var excel = Excel.decodeBytes(bytes);
      final List<QuestionModel> parsedBuffer = [];

      for (var table in excel.tables.keys) {
        var sheet = excel.tables[table]!;
        for (int i = 1; i < sheet.rows.length; i++) {
          var row = sheet.rows[i].map((cell) => cell?.value).toList();
          final q = _buildQuestionFromRow(row);
          if (q != null) parsedBuffer.add(q);
        }
      }

      importedQuestions.assignAll(parsedBuffer);

      if (parsedBuffer.isNotEmpty && context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate(
            'loaded_questions_from_file',
            args: [parsedBuffer.length.toString(), fileName],
          ),
        );
      }
    } catch (e) {
      errorMessage.value = AppHelper.translate('failed_to_parse_excel', args: [e.toString()]);
      if (context.mounted) AppSnackbar.error(context, errorMessage.value);
    } finally {
      isLoading.value = false;
    }
  }

  // ============================================================================
  // SMART CSV / ARRAY PARSER (Single Batch Assignment — Zero Per-Row Lag)
  // ============================================================================

  String _sanitizeRawCsvInput(String raw) {
    String cleaned = raw.replaceAll('\u00A0', ' ').replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();

    cleaned = cleaned.replaceAll(_codeFenceStartRegex, '');
    cleaned = cleaned.replaceAll(_codeFenceEndRegex, '');

    cleaned = cleaned.replaceAllMapped(_smartOpenQuoteRegex, (m) => '${m.group(1)}"').replaceAllMapped(_smartCloseQuoteRegex, (m) => '"');

    return cleaned.trim();
  }

  void processCsvInput(BuildContext context) {
    String input = _sanitizeRawCsvInput(csvTextController.text);
    if (input.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('please_paste_csv_first'));
      return;
    }

    isLoading.value = true;
    errorMessage.value = '';

    try {
      List<String> lines = [];
      StringBuffer lineBuffer = StringBuffer();
      bool insideQuotes = false;

      for (int i = 0; i < input.length; i++) {
        String c = input[i];
        if (c == '"') {
          if (insideQuotes && i + 1 < input.length && input[i + 1] == '"') {
            lineBuffer.write('""');
            i++;
            continue;
          }
          insideQuotes = !insideQuotes;
        }

        if ((c == '\n' || c == '\r') && !insideQuotes) {
          if (c == '\r' && i + 1 < input.length && input[i + 1] == '\n') {
            i++;
          }
          if (lineBuffer.toString().trim().isNotEmpty) {
            lines.add(lineBuffer.toString());
          }
          lineBuffer.clear();
        } else {
          lineBuffer.write(c);
        }
      }
      if (lineBuffer.toString().trim().isNotEmpty) {
        lines.add(lineBuffer.toString());
      }

      final List<QuestionModel> parsedBuffer = [];
      for (String line in lines) {
        final trimmedLine = line.trim();
        if (trimmedLine.isEmpty) continue;
        if (!trimmedLine.contains(',') && !trimmedLine.contains('\t')) continue;

        List<String> row = _parseCsvRow(trimmedLine);
        if (row.isEmpty || row.every((element) => element.trim().isEmpty)) continue;
        final q = _buildQuestionFromRow(row);
        if (q != null) parsedBuffer.add(q);
      }

      importedQuestions.assignAll(parsedBuffer);

      if (parsedBuffer.isNotEmpty) {
        csvTextController.clear();
        AppSnackbar.success(
          context,
          AppHelper.translate('csv_parsed_count_success', args: [parsedBuffer.length.toString()]),
        );
      } else {
        AppSnackbar.error(
          context,
          AppHelper.translate('no_valid_questions_parsed'),
        );
      }
    } catch (e) {
      errorMessage.value = AppHelper.translate('failed_to_parse_csv', args: [e.toString()]);
      AppSnackbar.error(context, errorMessage.value);
    } finally {
      isLoading.value = false;
    }
  }

  List<String> _parseCsvRow(String row) {
    List<String> values = [];
    StringBuffer current = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < row.length; i++) {
      String char = row[i];
      if (char == '"') {
        if (inQuotes && i + 1 < row.length && row[i + 1] == '"') {
          current.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if ((char == ',' || char == '\t') && !inQuotes) {
        values.add(current.toString().trim());
        current.clear();
      } else {
        current.write(char);
      }
    }
    values.add(current.toString().trim());
    return values;
  }

  QuestionModel? _buildQuestionFromRow(List<dynamic> row) {
    if (row.every((cell) => cell == null || cell.toString().trim().isEmpty)) return null;

    String typeString = row.isNotEmpty ? row[0]?.toString().trim() ?? '' : '';
    String contentString = row.length > 1 ? row[1]?.toString().trim() ?? '' : '';

    final lowerHeaderCheck = typeString.toLowerCase();
    if (lowerHeaderCheck.contains('type (mcq') || lowerHeaderCheck == 'type' || contentString.toLowerCase() == 'question content') {
      return null;
    }

    // Always strip leading question numbers so question stems are 100% pure for random shuffling!
    contentString = QuillHelper.sanitizeMarkdownAndLatex(
      contentString,
      isQuestionStem: true,
    );

    String markString = row.length > 2 ? row[2]?.toString().trim() ?? '1' : '1';
    String timerString = row.length > 3 ? row[3]?.toString().trim() ?? '$defaultQuestionTimer' : '$defaultQuestionTimer';

    List<String> rawOptions = [];
    for (int col = 4; col <= 9; col++) {
      if (row.length > col) {
        // Always strip leading option letters (A., B., C., etc.) so options are 100% pure!
        String opt = QuillHelper.sanitizeMarkdownAndLatex(
          (row[col] ?? '').toString().trim(),
          isOption: true,
        );
        if (opt.isNotEmpty) {
          rawOptions.add(opt);
        }
      }
    }

    String answersString = row.length > 10 ? row[10]?.toString().trim() ?? '' : '';
    String explanationString = row.length > 11 ? row[11]?.toString().trim() ?? '' : '';

    explanationString = QuillHelper.sanitizeMarkdownAndLatex(explanationString);

    if (typeString.isEmpty || contentString.isEmpty) return null;

    final lowerType = typeString.toLowerCase();
    QuestionType? qType;
    if (lowerType.contains('single') || lowerType == 'pg' || lowerType == 'pilihan ganda') {
      qType = QuestionType.mcqSingleAnswer;
    } else if (lowerType.contains('multi') || lowerType.contains('kompleks') || lowerType.contains('multiple')) {
      qType = QuestionType.mcqMultipleAnswer;
    } else if (lowerType.contains('subjective') || lowerType.contains('subjektif') || lowerType.contains('essay') || lowerType.contains('uraian') || lowerType.contains('isian')) {
      qType = QuestionType.subjective;
    } else if (lowerType.contains('mcq')) {
      qType = QuestionType.mcqSingleAnswer;
    }

    if (qType == null) return null;

    List<String> rawAnswers = [];
    if (answersString.isNotEmpty) {
      String cleanAnswersStr = answersString.replaceAll('[', '').replaceAll(']', '').replaceAll('"', '').replaceAll("'", '').replaceAll('\u00A0', ' ').trim();
      rawAnswers = cleanAnswersStr.split(_answerSplitRegex).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    }

    List<McqOptionModel> mcqOptions = [];
    List<String> mcqAnswerIds = [];
    List<String> subjectiveAnswers = [];

    if (qType == QuestionType.mcqSingleAnswer || qType == QuestionType.mcqMultipleAnswer) {
      for (String opt in rawOptions) {
        mcqOptions.add(McqOptionModel(id: AppHelper.generateRandomString(10), text: opt));
      }

      for (String ans in rawAnswers) {
        int? optionIndex;
        if (_numericAnswerRegex.hasMatch(ans)) {
          optionIndex = int.tryParse(ans);
        } else if (_alphaAnswerRegex.hasMatch(ans)) {
          optionIndex = ans.toUpperCase().codeUnitAt(0) - 64;
        }

        if (optionIndex != null && optionIndex >= 1 && optionIndex <= rawOptions.length) {
          String optId = mcqOptions[optionIndex - 1].id!;
          if (!mcqAnswerIds.contains(optId)) {
            mcqAnswerIds.add(optId);
          }
        }
      }

      if (mcqAnswerIds.length > 1 && qType == QuestionType.mcqSingleAnswer) {
        qType = QuestionType.mcqMultipleAnswer;
      }
    } else if (qType == QuestionType.subjective) {
      subjectiveAnswers = rawAnswers.map((e) => e.toLowerCase()).toList();
    }

    List<dynamic> parsedContent = [
      {'type': 'markdown', 'data': contentString},
    ];

    return QuestionModel(
      authorisedUsers: [selectedTeacher.value?.id ?? userController.userData.value?.id ?? ''],
      id: AppHelper.generateRandomString(15),
      prompt: "Imported via Controller",
      questionType: qType,
      questionContent: parsedContent,
      mark: double.tryParse(markString) ?? 1.0,
      timer: int.tryParse(timerString) ?? defaultQuestionTimer,
      mcqOptions: mcqOptions,
      mcqAnswers: mcqAnswerIds,
      subjectivePossibleAnswers: subjectiveAnswers,
      explanation: explanationString,
    );
  }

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

      String xml = utf8.decode(docXmlFile.content as List<int>, allowMalformed: true);
      xml = xml.replaceAll(_wBrRegex, '\n').replaceAll(_wCrRegex, '\n').replaceAll(_wTabRegex, '\t');

      final List<String> blocks = [];
      for (final match in _wBodyBlockRegex.allMatches(xml)) {
        final blockXml = match.group(0) ?? '';
        if (blockXml.startsWith('<w:tbl')) {
          final List<List<String>> rows = [];
          int maxCols = 0;
          for (final trMatch in _wTrRegex.allMatches(blockXml)) {
            final trXml = trMatch.group(1) ?? '';
            final List<String> cells = [];
            for (final tcMatch in _wTcRegex.allMatches(trXml)) {
              final tcXml = tcMatch.group(1) ?? '';
              final StringBuffer cellSb = StringBuffer();
              for (final t in _wTRegex.allMatches(tcXml)) {
                cellSb.write(
                  (t.group(1) ?? '').replaceAll('&amp;', '&').replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&quot;', '"').replaceAll('&apos;', "'").replaceAll('\u00A0', ' '),
                );
              }
              cells.add(cellSb.toString().replaceAll('\n', ' ').replaceAll('|', '/').trim());
            }
            if (cells.any((c) => c.isNotEmpty)) {
              if (cells.length > maxCols) maxCols = cells.length;
              rows.add(cells);
            }
          }
          if (rows.isNotEmpty && maxCols > 0) {
            final StringBuffer tblOut = StringBuffer();
            for (int r = 0; r < rows.length; r++) {
              final padded = List<String>.generate(maxCols, (i) => i < rows[r].length ? rows[r][i] : '');
              tblOut.writeln('| ${padded.join(' | ')} |');
              if (r == 0) {
                tblOut.writeln('| ${List<String>.filled(maxCols, '---').join(' | ')} |');
              }
            }
            blocks.add('');
            blocks.add(tblOut.toString().trim());
            blocks.add('');
          }
          continue;
        }

        final bool hasHighlight = blockXml.contains('<w:highlight') || blockXml.contains('<w:shd');
        final StringBuffer sb = StringBuffer();
        for (final t in _wTRegex.allMatches(blockXml)) {
          sb.write(
            (t.group(1) ?? '').replaceAll('&amp;', '&').replaceAll('&lt;', '<').replaceAll('&gt;', '>').replaceAll('&quot;', '"').replaceAll('&apos;', "'").replaceAll('\u00A0', ' '),
          );
        }
        String line = sb.toString().trim();
        if (line.isEmpty) continue;
        if (hasHighlight && _optHighlightPrefixRegex.hasMatch(line)) {
          line = '$line [KEY]';
        }
        blocks.add(line);
      }
      return blocks.join('\n');
    } catch (_) {
      return '';
    }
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
          final subBytes = bytes.sublist(streamStart, streamEnd);
          try {
            final decompressed = ZLibDecoder().decodeBytes(subBytes);
            final s = latin1.decode(decompressed, allowInvalid: true);
            if (s.contains('BT') && s.contains('ET')) decompressedStreams.add(s);
          } catch (_) {
            try {
              final decompressed = Inflate(subBytes).getBytes();
              final s = latin1.decode(decompressed, allowInvalid: true);
              if (s.contains('BT') && s.contains('ET')) decompressedStreams.add(s);
            } catch (_) {}
          }
        }
        searchOffset = endStreamIdx + 9;
      }

      final StringBuffer out = StringBuffer();
      for (final stream in decompressedStreams) {
        for (final bt in _btEtRegex.allMatches(stream)) {
          final block = bt.group(1) ?? '';
          for (final lit in _pdfLiteralRegex.allMatches(block)) {
            final s = lit.group(0)!;
            out.write(s.substring(1, s.length - 1).replaceAll(r'\(', '(').replaceAll(r'\)', ')'));
          }
          out.write('\n');
        }
      }
      return out.toString();
    } catch (_) {
      return '';
    }
  }

  List<QuestionModel> _parseStructuredDocumentQuestions(String text) {
    final List<QuestionModel> list = [];
    final String authorId = selectedTeacher.value?.id ?? userController.userData.value?.id ?? '';
    final lines = text.split('\n');
    final List<String> blocks = [];
    final StringBuffer current = StringBuffer();

    for (final raw in lines) {
      final line = raw.trim();
      if (line.isEmpty) {
        current.writeln();
        continue;
      }
      final isNewQ = _qStartRegex.hasMatch(line) && !_stmtLineRegex.hasMatch(line);
      if (isNewQ && current.toString().trim().isNotEmpty && _blockOptsRegex.allMatches(current.toString()).length >= 2) {
        blocks.add(current.toString().trim());
        current.clear();
      }
      if (isNewQ && current.toString().trim().isEmpty) {
        current.writeln(_qStartRegex.firstMatch(line)!.group(2)!.trim());
      } else {
        current.writeln(line);
      }
    }
    if (current.toString().trim().isNotEmpty) blocks.add(current.toString().trim());

    for (final b in blocks) {
      final bLines = b.split('\n');
      final List<String> stem = [];
      final List<String> opts = [];
      final List<int> keyIndices = [];
      bool inOpts = false;

      for (final l in bLines) {
        final km = _keyLineRegex.firstMatch(l);
        if (km != null) {
          final k = km.group(1)!.toUpperCase();
          if (_singleLetterKeyRegex.hasMatch(k)) {
            keyIndices.add(k.codeUnitAt(0) - 65);
          } else if (_singleDigitKeyRegex.hasMatch(k)) {
            keyIndices.add(int.parse(k) - 1);
          }
          continue;
        }
        final om = _optLineRegex.firstMatch(l);
        if (om != null) {
          inOpts = true;
          String oText = om.group(2)!.trim();
          if (oText.contains('[KEY]') || oText.contains('[KUNCI]')) {
            keyIndices.add(opts.length);
          }
          opts.add(QuillHelper.sanitizeMarkdownAndLatex(oText, isOption: true));
          continue;
        }
        if (!inOpts) stem.add(l);
      }

      if (stem.isEmpty || opts.length < 2) continue;
      final mcqOpts = opts.map((t) => McqOptionModel(id: AppHelper.generateRandomString(10), text: t)).toList();
      final mcqAns = <String>[];
      for (final idx in keyIndices) {
        if (idx >= 0 && idx < mcqOpts.length) mcqAns.add(mcqOpts[idx].id!);
      }

      list.add(
        QuestionModel(
          id: AppHelper.generateRandomString(15),
          authorisedUsers: [authorId],
          prompt: 'Imported from document',
          questionType: mcqAns.length > 1 ? QuestionType.mcqMultipleAnswer : QuestionType.mcqSingleAnswer,
          questionContent: [
            {
              'type': 'markdown',
              'data': QuillHelper.sanitizeMarkdownAndLatex(stem.join('\n'), isQuestionStem: true),
            },
          ],
          mark: double.tryParse(promptDefaultMark.value) ?? 1.0,
          timer: int.tryParse(promptDefaultTimer.value) ?? defaultQuestionTimer,
          mcqOptions: mcqOpts,
          mcqAnswers: mcqAns,
          subjectivePossibleAnswers: [],
          explanation: '',
        ),
      );
    }
    return list;
  }

  void toggleMcqAnswer(int questionIndex, String optionId) {
    if (questionIndex < 0 || questionIndex >= importedQuestions.length) return;
    final q = importedQuestions[questionIndex];
    List<String> currentAnswers = List<String>.from(q.mcqAnswers ?? []);

    if (q.questionType == QuestionType.mcqSingleAnswer) {
      currentAnswers = [optionId];
    } else if (q.questionType == QuestionType.mcqMultipleAnswer) {
      if (currentAnswers.contains(optionId)) {
        currentAnswers.remove(optionId);
      } else {
        currentAnswers.add(optionId);
      }
    }

    importedQuestions[questionIndex] = q.copyWith(mcqAnswers: currentAnswers);
  }

  void removeImportedQuestion(int index) {
    if (index < 0 || index >= importedQuestions.length) return;
    if (editingContentIndex.value == index) cancelEditingContent();
    if (editingExplanationIndex.value == index) cancelEditingExplanation();
    importedQuestions.removeAt(index);
  }

  // ========================================================
  // EDITING SECTION - CONTENT
  // ========================================================
  void startEditingContent(int index) {
    if (editingContentIndex.value != null) cancelEditingContent();

    final q = importedQuestions[index];
    String rawText = "";
    if (q.questionContent != null && q.questionContent!.isNotEmpty) {
      rawText = q.questionContent!.first['data'] as String;
    }

    String protectedText = rawText.replaceAllMapped(
      _latexBlockOrInlineRegex,
      (match) {
        return match.group(1)!.replaceAll(r'\', r'\\');
      },
    );

    final quillDelta = _mdToDelta.convert(protectedText);

    activeQuillController = quill.QuillController(
      document: quill.Document.fromDelta(quillDelta),
      selection: const TextSelection.collapsed(offset: 0),
    );

    editingContentIndex.value = index;
  }

  void saveEditingContent() {
    if (editingContentIndex.value == null || activeQuillController == null) return;

    final delta = activeQuillController!.document.toDelta();
    String rawMarkdown = _deltaToMd.convert(delta);

    String newMarkdown = rawMarkdown
        .replaceAll(r'\\', r'\')
        .replaceAll(r'\{', r'{')
        .replaceAll(r'\}', r'}')
        .replaceAll(r'\(', r'(')
        .replaceAll(r'\)', r')')
        .replaceAll(r'\[', r'[')
        .replaceAll(r'\]', r']')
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
      _leadingIndentRegex,
      (match) {
        int spaceCount = match.group(1)!.replaceAll('\t', '    ').length;
        return '&nbsp;' * spaceCount;
      },
    );
    newMarkdown = newMarkdown.replaceAllMapped(_trailingLineSpaceRegex, (match) => '${match.group(1)}  ');
    newMarkdown = newMarkdown.replaceAll(_multiNewlineRegex, '\n\n&nbsp;\n\n');
    newMarkdown = QuillHelper.sanitizeMarkdownAndLatex(newMarkdown, isQuestionStem: true);

    final index = editingContentIndex.value!;
    final q = importedQuestions[index];

    final newContent = [
      {'type': 'markdown', 'data': newMarkdown},
    ];

    importedQuestions[index] = q.copyWith(questionContent: newContent);

    editingContentIndex.value = null;
    activeQuillController?.dispose();
    activeQuillController = null;
  }

  void cancelEditingContent() {
    editingContentIndex.value = null;
    activeQuillController?.dispose();
    activeQuillController = null;
  }

  // ========================================================
  // EDITING SECTION - EXPLANATION
  // ========================================================
  void startEditingExplanation(int index) {
    if (editingExplanationIndex.value != null) cancelEditingExplanation();

    final q = importedQuestions[index];
    editExplanationController.text = q.explanation ?? '';
    editingExplanationIndex.value = index;
  }

  void saveEditingExplanation() {
    if (editingExplanationIndex.value == null) return;

    final index = editingExplanationIndex.value!;
    final q = importedQuestions[index];

    importedQuestions[index] = q.copyWith(
      explanation: QuillHelper.sanitizeMarkdownAndLatex(editExplanationController.text.trim()),
    );

    editingExplanationIndex.value = null;
    editExplanationController.clear();
  }

  void cancelEditingExplanation() {
    editingExplanationIndex.value = null;
    editExplanationController.clear();
  }

  // ========================================================
  // SAVING
  // ========================================================
  Future<void> saveQuestions(BuildContext context) async {
    if (isSaving.value) return;

    if (importedQuestions.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate('no_questions_to_save'));
      return;
    }

    if (selectedQuestionGroup.value == null) {
      AppSnackbar.error(context, AppHelper.translate('please_select_question_group'));
      return;
    }

    if (editingContentIndex.value != null || editingExplanationIndex.value != null) {
      AppSnackbar.error(context, AppHelper.translate('please_save_or_cancel_active_edits'));
      return;
    }

    for (int i = 0; i < importedQuestions.length; i++) {
      final q = importedQuestions[i];
      if ((q.questionType == QuestionType.mcqSingleAnswer || q.questionType == QuestionType.mcqMultipleAnswer) && (q.mcqAnswers == null || q.mcqAnswers!.isEmpty)) {
        AppSnackbar.error(
          context,
          AppHelper.translate('answer_key_missing_at_number', args: [(i + 1).toString()]),
        );
        return;
      }
    }

    isSaving.value = true;

    try {
      final batch = FirebaseFirestore.instance.batch();
      String authorId = selectedTeacher.value?.id ?? ((selectedQuestionGroup.value?.authorId?.isNotEmpty ?? false) ? selectedQuestionGroup.value!.authorId : null) ?? userController.userData.value?.id ?? '';

      for (var question in importedQuestions) {
        final ref = _firestoreRef.questionRef.doc();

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

        final List<McqOptionModel>? cleanOptions = question.mcqOptions
            ?.map(
              (o) => o.copyWith(
                text: QuillHelper.sanitizeMarkdownAndLatex(o.text ?? '', isOption: true),
              ),
            )
            .toList();

        final questionData = question.copyWith(
          id: ref.id,
          authorId: authorId,
          authorisedUsers: [authorId],
          groupId: selectedQuestionGroup.value!.id,
          questionContent: questionContent,
          mcqOptions: cleanOptions,
          explanation: QuillHelper.sanitizeMarkdownAndLatex(question.explanation ?? ''),
          createdAt: Timestamp.now(),
        );

        batch.set(ref, questionData.toFirestore(), SetOptions(merge: true));
      }

      await batch.commit();
      if (!context.mounted) return;
      AppSnackbar.success(
        context,
        AppHelper.translate('imported_questions_saved_count', args: [importedQuestions.length.toString()]),
      );
      Navigator.pop(context, true);
    } catch (e) {
      errorMessage.value = '${AppHelper.translate('error_saving_questions')}: $e';
      AppSnackbar.error(context, errorMessage.value);
    } finally {
      isSaving.value = false;
    }
  }

  void clearSelection() {
    selectedFile.value = null;
    importedQuestions.clear();
    errorMessage.value = '';
    csvTextController.clear();
    cancelEditingContent();
    cancelEditingExplanation();
  }
}
