import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:openai_dart/openai_dart.dart' hide Container;
import 'package:get/get.dart';
import 'package:pexels_client/pexels_client.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/slide_deck_item.dart';
import 'package:skulhub/models/activity/slide_deck_theme.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/curriculum/learning_unit.dart';
import 'package:skulhub/models/curriculum/module.dart';
import 'package:skulhub/models/curriculum/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class SlideDeckFormController extends GetxController {
  final String studyProgramId;
  final Activity? activity;
  final BuildContext context;

  SlideDeckFormController({
    required this.studyProgramId,
    this.activity,
    required this.context,
  });

  final titleController = TextEditingController();
  final briefDescriptionController = TextEditingController();
  final selectedModule = Rxn<Module>();
  final selectedLearningUnit = Rxn<LearningUnit>();
  final selectedClassIds = RxList<String>();
  final classSchedules = RxMap<String, Map<String, Timestamp?>>();
  final classes = RxList<ClassroomModel>();
  final modules = RxList<Module>();
  final learningUnits = RxList<LearningUnit>();
  final isLoading = RxBool(false);
  final classLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final slides = RxList<SlideItem>();
  final localActivity = Rxn<Activity>();
  final studyProgram = Rxn<StudyProgram>();

  final UserController userController = Get.find<UserController>();
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final RxString result = ''.obs;
  final RxBool isGenerating = false.obs;
  final RxBool isSavingSlideDeck = false.obs;
  final RxBool isThemesLoaded = false.obs;
  final RxInt progress = 0.obs;
  final RxInt regeneratingSlideIndex = (-1).obs;
  final TextEditingController topicController = TextEditingController();
  final TextEditingController additionalInstructionsController = TextEditingController();
  final TextEditingController noteController = TextEditingController();

  final RxString slideCountRange = AppHelper.translate("below_10").obs;
  final RxString outputLanguage = 'en'.obs;
  final selectedTheme = RxnString();
  final RxInt hoverIndex = (-1).obs;
  final RxMap<String, TextEditingController> titleControllers = <String, TextEditingController>{}.obs;
  final RxMap<String, TextEditingController> descriptionControllers = <String, TextEditingController>{}.obs;
  final RxMap<String, FocusNode> titleFocusNodes = <String, FocusNode>{}.obs;
  final RxMap<String, FocusNode> descriptionFocusNodes = <String, FocusNode>{}.obs;
  final RxMap<String, GlobalKey<EditableTextState>> titleEditableTextKeys = <String, GlobalKey<EditableTextState>>{}.obs;
  final RxMap<String, GlobalKey<EditableTextState>> descriptionEditableTextKeys = <String, GlobalKey<EditableTextState>>{}.obs;
  final RxMap<String, bool> isEditingDescription = <String, bool>{}.obs;

  // For image search dialog
  final TextEditingController imageSearchController = TextEditingController();
  final RxBool isSearchingImages = false.obs;
  final RxList<String> pexelsSearchResults = <String>[].obs;
  final RxInt pexelsPage = 1.obs;
  final RxBool isLoadingMore = false.obs;
  final RxBool isUploading = false.obs;

  final themes = RxList<SlideDeckTheme>();

  final List<Map<String, String>> languages = [
    {'code': 'id', 'name': 'Indonesia'},
    {'code': 'en', 'name': 'English'},
    {'code': 'ar', 'name': 'Arabic'},
  ];

  final List<String> slideCountRanges = [
    'below 10',
    '10 to 15',
    '16 to 20',
  ];

  OpenAIClient? openAIClient;
  PexelsClient? pexelsClient;

  @override
  void onInit() {
    super.onInit();
    initData();
  }

  initData() async {
    await _getSlideThemes();
    await _initializeOpenAI();
    await _initializePexels();
    studyProgram.value = await FirebaseService.getItemById<StudyProgram>(
      collectionRef: Get.find<FirestoreReferences>().studyProgramRef,
      id: studyProgramId,
      fromFirestore: (doc) => StudyProgram.fromFirestore(doc),
    );

    if (studyProgram.value == null) {
      isLoading.value = false;
      firstLoading.value = false;
      return;
    }
    loadModules();
    if (activity != null) {
      await loadActivity();
    }
    firstLoading.value = false;
  }

  Future<void> loadModules() async {
    try {
      isLoading.value = true;
      final snapshot = await dbRefs.learningModuleRef.where('studyProgramId', isEqualTo: studyProgramId).get();
      modules.value = snapshot.docs.map((doc) => Module.fromFirestore(doc)).toList();
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate('error_loading_modules', args: [e.toString()]));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadLearningUnits({bool isUserTriggered = false}) async {
    try {
      isLoading.value = true;
      learningUnits.clear();
      selectedLearningUnit.value = null;
      selectedClassIds.clear();
      classSchedules.clear();
      if (isUserTriggered) {
        classes.clear();
      }
      if (selectedModule.value != null) {
        final snapshot = await dbRefs.learningUnitRef.where('moduleId', isEqualTo: selectedModule.value!.id).where('studyProgramId', isEqualTo: studyProgramId).get();
        learningUnits.value = snapshot.docs.map((doc) => LearningUnit.fromFirestore(doc)).toList();
      }
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate('error_loading_learning_units', args: [e.toString()]));
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> loadClasses() async {
    try {
      if (classLoading.value) return;
      classLoading.value = true;
      classes.clear();
      selectedClassIds.clear();
      classSchedules.clear();

      if (selectedLearningUnit.value != null && selectedLearningUnit.value!.assignedClassIds != null && selectedLearningUnit.value!.assignedClassIds!.isNotEmpty) {
        final classIds = selectedLearningUnit.value!.assignedClassIds!;
        final loadedClasses = await AcademyService.getClassroomByListId(classIds);
        classes.assignAll(loadedClasses);

        // Auto-select all classes by default
        selectedClassIds.addAll(classIds);

        // Initialize class schedules with default timestamps
        final now = Timestamp.now();
        for (var classId in classIds) {
          classSchedules[classId] = {
            'startTime': now,
            'endTime': now,
          };
        }
      }
    } catch (e) {
      AppSnackbar.error(context, AppHelper.translate('error_loading_classes', args: [e.toString()]));
    } finally {
      classLoading.value = false;
    }
  }

  void setClassSchedule(
    String classId, {
    Timestamp? startTime,
    Timestamp? endTime,
  }) {
    classSchedules[classId] = {
      'startTime': startTime ?? classSchedules[classId]?['startTime'],
      'endTime': endTime ?? classSchedules[classId]?['endTime'],
    };
  }

  Future<void> loadActivity() async {
    if (activity != null) {
      isLoading.value = true;
      localActivity.value = activity!.copyWith();
      try {
        if (localActivity.value!.classSchedules != null) {
          classSchedules.value = localActivity.value!.classSchedules!.map(
            (key, value) => MapEntry(
              key,
              {
                'startTime': value['startTime'],
                'endTime': value['endTime'],
              },
            ),
          );
          selectedClassIds.addAll(localActivity.value!.assignedClassIds ?? []);
        }
        titleController.text = localActivity.value!.title;
        briefDescriptionController.text = localActivity.value!.briefDescription ?? '';
        topicController.text = localActivity.value!.slideDeckTopic ?? '';
        noteController.text = localActivity.value!.lessonNote ?? '';
        additionalInstructionsController.text = localActivity.value!.slideDeckInstructions ?? '';
        outputLanguage.value = localActivity.value!.aiLanguage ?? 'en';
        slideCountRange.value = localActivity.value!.slideCountRange ?? "below 10";
        selectedTheme.value = localActivity.value!.slideDeckTheme ?? (themes.isNotEmpty ? themes.first.id : 'minimalist');
        slides.assignAll(localActivity.value!.aiSlides ?? []);

        for (var slide in slides) {
          titleControllers[slide.id] = TextEditingController(text: slide.title);
          descriptionControllers[slide.id] = TextEditingController(text: slide.description ?? '');
          titleFocusNodes[slide.id] = FocusNode();
          descriptionFocusNodes[slide.id] = FocusNode();
          titleEditableTextKeys[slide.id] = GlobalKey<EditableTextState>();
          descriptionEditableTextKeys[slide.id] = GlobalKey<EditableTextState>();
          isEditingDescription[slide.id] = false;
        }

        if (localActivity.value!.moduleId != null) {
          final moduleDoc = await dbRefs.learningModuleRef.doc(localActivity.value!.moduleId).get();
          if (moduleDoc.exists) {
            selectedModule.value = Module.fromFirestore(moduleDoc);
            await loadLearningUnits(isUserTriggered: false);
          } else {
            AppSnackbar.warning(context, AppHelper.translate('module_not_found'));
          }
        }
        if (localActivity.value!.unitId != null) {
          final unitDoc = await dbRefs.learningUnitRef.doc(localActivity.value!.unitId).get();
          if (unitDoc.exists) {
            selectedLearningUnit.value = LearningUnit.fromFirestore(unitDoc);
            await loadClasses();
          } else {
            AppSnackbar.warning(context, AppHelper.translate('unit_not_found'));
          }
        }
      } catch (e) {
        AppSnackbar.error(context, AppHelper.translate('error_loading_activity', args: [e.toString()]));
      } finally {
        isLoading.value = false;
      }
    }
  }

  Future<void> _initializePexels() async {
    InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
    String pexelApiKey = settingController.schoolSetting.value?.pexelApiKey ?? '';

    String apiKey = pexelApiKey;
    if (apiKey.isNotEmpty) {
      pexelsClient = PexelsClient(apiKey: apiKey);
    } else {
      debugPrint('Pexels API key not found');
    }
  }

  Future<void> _getSlideThemes() async {
    isThemesLoaded.value = false;
    try {
      QuerySnapshot querySnapshot = await dbRefs.slideDeckRef.get();
      themes.value = querySnapshot.docs.map<SlideDeckTheme>((document) {
        final data = SlideDeckTheme.fromFirestore(document);
        return data;
      }).toList();

      if (themes.isNotEmpty) {
        selectedTheme.value = themes.first.id;
      } else {
        selectedTheme.value = '';
      }
      isThemesLoaded.value = true;
    } catch (e) {
      result.value = AppHelper.translate('error_loading_themes');
      debugPrint('Error loading slide themes: $e');
      isThemesLoaded.value = true;
    }
  }

  Future<void> _initializeOpenAI() async {
    final apiKey = Get.find<InstitutionSettingController>().schoolSetting.value?.gptApiKey ?? '';
    if (apiKey.isNotEmpty) {
      openAIClient = OpenAIClient.withApiKey(apiKey);
    }
  }

  void setSlideCountRange(String? value) {
    if (value != null) slideCountRange.value = value;
  }

  void setOutputLanguage(String? value) {
    if (value != null) outputLanguage.value = value;
  }

  void setTheme(String theme) {
    selectedTheme.value = theme;
    final themeData = themes.firstWhereOrNull((t) => t.id == theme);
    final slideTheme = themeData?.slides ?? [];
    for (var slide in slides) {
      if (slide.backgroundIndex != null && slide.backgroundIndex! >= slideTheme.length) {
        slide.backgroundIndex = null;
      }
    }
  }

  void setHoverIndex(int index) {
    hoverIndex.value = index;
  }

  void setBackgroundIndex(int slideIndex, int backgroundIndex) {
    if (slideIndex >= 0 && slideIndex < (slides.length)) {
      final theme = themes.firstWhereOrNull((t) => t.id == selectedTheme.value);
      final slideTheme = theme?.slides ?? [];
      if (backgroundIndex >= 0 && backgroundIndex < slideTheme.length) {
        SlideItem currentSlide = slides[slideIndex];
        currentSlide.backgroundIndex = backgroundIndex;
        slides[slideIndex] = currentSlide;
      }
    }
  }

  void updateBoundingBox(
    int index, {
    required String category,
    Offset? position,
    Size? size,
  }) {
    if (index >= 0 && index < (slides.length)) {
      final currentSlide = slides[index];

      if (category == 'title') {
        currentSlide
          ..titleOffset = {
            'x': position!.dx,
            'y': position.dy,
          }
          ..titleSize = {
            'width': size!.width,
            'height': size.height,
          };
      } else if (category == 'description') {
        currentSlide
          ..descriptionOffset = {
            'x': position!.dx,
            'y': position.dy,
          }
          ..descriptionSize = {
            'width': size!.width,
            'height': size.height,
          };
      } else if (category == 'image') {
        currentSlide
          ..imageOffset = {
            'x': position!.dx,
            'y': position.dy,
          }
          ..imageSize = {
            'width': size!.width,
            'height': size.height,
          };
      }
    }
  }

  void updateSlide(int index, {String? image, String? imagePosition, String? imageQuery, List<String>? availableImages, int? backgroundIndex}) {
    if (index >= 0 && index < (slides.length)) {
      final currentSlide = slides[index];
      final String title = titleControllers[currentSlide.id]?.text ?? currentSlide.title;
      final String description = descriptionControllers[currentSlide.id]?.text ?? currentSlide.description ?? '';
      final theme = themes.firstWhereOrNull((t) => t.id == selectedTheme.value);
      final slideTheme = theme?.slides ?? [];

      final validatedBackgroundIndex = backgroundIndex != null && backgroundIndex >= 0 && backgroundIndex < slideTheme.length ? backgroundIndex : currentSlide.backgroundIndex;

      currentSlide
        ..title = title
        ..description = description
        ..image = image
        ..imagePosition = imagePosition ?? currentSlide.imagePosition ?? 'right'
        ..imageQuery = imageQuery ?? currentSlide.imageQuery
        ..availableImages = availableImages ?? currentSlide.availableImages
        ..backgroundIndex = validatedBackgroundIndex;

      titleControllers[currentSlide.id]?.text = title;
      descriptionControllers[currentSlide.id]?.text = description;
      slides[index] = currentSlide;
    }
  }

  void deleteSlide(int index) {
    if (index >= 0 && index < (slides.length)) {
      final slideId = slides[index].id;
      slides.removeAt(index);
      titleControllers.remove(slideId);
      descriptionControllers.remove(slideId);
      titleFocusNodes.remove(slideId);
      descriptionFocusNodes.remove(slideId);
      titleEditableTextKeys.remove(slideId);
      descriptionEditableTextKeys.remove(slideId);
      isEditingDescription.remove(slideId);
    }
  }

  void reorderSlide(int index, bool moveUp) {
    if (slides.isEmpty) return;
    if (moveUp && index > 0) {
      final item = slides.removeAt(index);
      slides.insert(index - 1, item);
    } else if (!moveUp && index < slides.length - 1) {
      final item = slides.removeAt(index);
      slides.insert(index + 1, item);
    }
  }

  (int, int) getExpectedSlideCount() {
    switch (slideCountRange.value) {
      case 'below 10':
        return (5, 9);
      case '10 to 15':
        return (10, 15);
      case '16 to 20':
        return (16, 20);
      default:
        return (5, 10);
    }
  }

  Future<List<String>?> _fetchPexelsImages(String query, {int page = 1}) async {
    if (pexelsClient == null) {
      debugPrint('Pexels client not initialized');
      return null;
    }
    try {
      final response = await pexelsClient!.searchPhotos(query: query, page: page);
      print(response?.photos);

      final photos = response?.photos;
      if (photos == null || photos.isEmpty) {
        return null;
      }
      return photos.map((photo) => photo.src?.medium ?? photo.src?.original).whereType<String>().toList();
    } catch (e, stack) {
      debugPrint('Error fetching Pexels images for query "$query": $e');
      debugPrintStack(stackTrace: stack);
      return null;
    }
  }

  Future<void> searchPexelsImages(String query) async {
    if (query.isEmpty) {
      pexelsSearchResults.clear();
      return;
    }
    isSearchingImages.value = true;
    pexelsPage.value = 1;
    pexelsSearchResults.clear();
    try {
      final results = await _fetchPexelsImages(query, page: pexelsPage.value);
      if (results != null) {
        pexelsSearchResults.assignAll(results);
      }
    } catch (e) {
      debugPrint("Error searching pexels images: $e");
    } finally {
      isSearchingImages.value = false;
    }
  }

  Future<void> loadMorePexelsImages() async {
    if (isLoadingMore.value || imageSearchController.text.isEmpty) return;

    isLoadingMore.value = true;
    pexelsPage.value++;
    try {
      final results = await _fetchPexelsImages(imageSearchController.text, page: pexelsPage.value);
      if (results != null) {
        pexelsSearchResults.addAll(results);
      }
    } catch (e) {
      debugPrint("Error loading more pexels images: $e");
    } finally {
      isLoadingMore.value = false;
    }
  }

  Future<void> uploadImage(int slideIndex, BuildContext context) async {
    if (isUploading.value) return;

    try {
      final XFile? imageFile = await StorageService.getImage(source: ImageSource.gallery, context: context, disableCrop: true);
      if (imageFile == null) return;

      final slideId = slides[slideIndex].id;
      final path = 'slide_decks/${localActivity.value?.id}/$slideId/${DateTime.now().millisecondsSinceEpoch}';

      isUploading.value = true;

      final uploadTask = await StorageService.uploadFile(path: path, file: imageFile);

      if (uploadTask != null) {
        final imageUrl = await uploadTask.ref.getDownloadURL();
        updateSlide(slideIndex, image: imageUrl);
        if (context.mounted) {
          AppRoutes.goBack(context: context);
        }
      } else {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('image_upload_failed'))));
        }
      }
    } catch (e) {
      debugPrint("Error uploading image: $e");
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppHelper.translate('error_occurred', args: [e.toString()]))));
      }
    } finally {
      isUploading.value = false;
    }
  }

  Future<bool> createSlideDeck(BuildContext context) async {
    final localContext = context;

    if (topicController.text.trim().isEmpty) {
      result.value = AppHelper.translate('please_provide_topic');
      if (localContext.mounted) {
        ScaffoldMessenger.of(localContext).showSnackBar(SnackBar(content: Text(result.value)));
      }
      return false;
    }

    if (selectedModule.value == null || selectedLearningUnit.value == null) {
      result.value = AppHelper.translate('module_and_learning_unit_must_not_be_empty').toSentenceCase();
      if (localContext.mounted) {
        ScaffoldMessenger.of(localContext).showSnackBar(SnackBar(content: Text(result.value)));
      }
      return false;
    }

    isGenerating.value = true;
    progress.value = 0;
    result.value = '';

    // ==========================================
    // CLEAR OLD DATA TO OVERWRITE PREVIOUS DECK
    // ==========================================
    slides.clear();
    titleControllers.clear();
    descriptionControllers.clear();
    titleFocusNodes.clear();
    descriptionFocusNodes.clear();
    titleEditableTextKeys.clear();
    descriptionEditableTextKeys.clear();
    isEditingDescription.clear();

    localActivity.value = Activity(
      id: localActivity.value?.id ?? dbRefs.activityRef.doc().id,
      title: titleController.text.trim().isEmpty ? 'Untitled Slide Deck' : titleController.text.trim(),
      aiSearchIndex: AppHelper.searchIndexGenerator(titleController.text.trim().isEmpty ? 'Untitled Slide Deck' : titleController.text.trim()),
      slideDeckTopic: topicController.text.trim(),
      slideDeckInstructions: additionalInstructionsController.text.trim(),
      aiSlides: [], // Starting fresh
      slideCountRange: slideCountRange.value,
      slideDeckTheme: selectedTheme.value,
      userId: studyProgram.value?.userId ?? dbRefs.auth.currentUser!.uid,
      type: ActivityType.slideDeck,
      aiLanguage: outputLanguage.value,
      lessonNote: noteController.text,
      order: localActivity.value?.order ?? 0,
      studyProgramId: studyProgramId,
    );

    try {
      if (openAIClient == null) {
        throw Exception('OpenAI client not initialized');
      }

      // --- INJEKSI KONTEKS LEARNING UNIT ---
      final hasLearningUnitContext = selectedLearningUnit.value?.briefDescription?.isNotEmpty == true;
      String unitContextPrompt = "";

      if (hasLearningUnitContext) {
        unitContextPrompt =
            '''
**LEARNING UNIT CONTEXT (FOUNDATIONAL MATERIAL):**
- Unit Title: "${selectedLearningUnit.value!.title}"
- Unit Description/Material: "${selectedLearningUnit.value!.briefDescription}"
Use this learning unit context as the foundational factual material for the slide deck to ensure it aligns with the curriculum.
''';
      }

      final (minSlides, maxSlides) = getExpectedSlideCount();
      final int schemaMinSlides = (minSlides - 2) < 1 ? 1 : (minSlides - 2);

      final singlePrompt =
          '''
You are an expert Senior Curriculum Designer and Professional Presentation Consultant.
Your task is to generate a comprehensive, high-quality educational slide deck JSON structure.

**CORE SUBJECT MATTER:**
- **Primary Topic:** "${topicController.text.trim()}" (Content must STRICTLY focus on this topic).
$unitContextPrompt
- **Style/Context Instructions:** "${additionalInstructionsController.text.trim()}" (Use these *only* to guide tone or specific inclusions. Do not let these instructions override the factual content of the Primary Topic).
- **Language:** ${languages.firstWhere((lang) => lang['code'] == outputLanguage.value, orElse: () => {'name': 'English'})['name']!} (IMPORTANT: If the "Primary Topic" or "Style/Context Instructions" explicitly request specific languages, mixed languages, or multiple languages (e.g., "bilingual", "2 bahasa"), you MUST IGNORE this default language setting and STRICTLY FOLLOW the user's requested language(s)).
- **Target Slide Count:** Approximately $minSlides to $maxSlides slides.

**CRITICAL FORMATTING INSTRUCTIONS FOR JSON & LATEX (MARKDOWN SUPPORT):**
- Use `\\n` or `\\n\\n` strictly for newlines.
- ALL mathematical formulas, equations, or matrix representations MUST be formatted in standard LaTeX.
- IMPORTANT: You MUST use \$ for inline math and \$\$ for block math. Do not provide plain text math.
- Because the output is JSON, you MUST properly escape all backslashes in your LaTeX code (e.g., use `\\\\begin{pmatrix}` instead of `\\begin{pmatrix}`).
- Structure the slide descriptions using Markdown (bullet points, bold keywords).

**CONTENT & QUALITY RULES:**
1. **Professional Depth:** Content must be substantial and academic. Avoid superficial summaries. Use professional vocabulary.
2. **Logical Flow:** Intro -> Core Concepts (breakdown) -> Practical Application/Examples -> Summary.
3. **Structure:**
   - Each slide must have **3-5 detailed bullet points**.
   - **Length:** Ensure sufficient detail to explain concepts clearly (approx. 80-120 words per slide). **Do not be brief.**
4. **Imagery:** The `imageQuery` must be a specific, concrete English noun relevant to the specific slide content (e.g., "Microscope" instead of "Science").

**JSON OUTPUT REQUIREMENTS:**
Return a strict JSON object.
- `count`: Integer (Actual number of slides generated).
- `slides`: Array of objects (Titles, Descriptions, ImageQueries).
''';

      // [UPDATE] Menggunakan chat.completions.create dan ResponseFormat.jsonSchema terbaru
      final completion = await openAIClient!.chat.completions.create(
        ChatCompletionCreateRequest(
          model: gptModel,
          messages: [
            ChatMessage.system('You are a strict JSON generator. Output valid JSON matching the schema. Create between $minSlides and $maxSlides slides.'),
            ChatMessage.user(singlePrompt),
          ],
          responseFormat: ResponseFormat.jsonSchema(
            name: 'SlideDeck',
            description: 'A complete PowerPoint slide deck',
            strict: true,
            schema: {
              'type': 'object',
              'properties': {
                'count': {'type': 'integer'},
                'slides': {
                  'type': 'array',
                  'items': {
                    'type': 'object',
                    'properties': {
                      'title': {'type': 'string'},
                      'description': {'type': 'string'},
                      'imageQuery': {'type': 'string'},
                    },
                    'required': ['title', 'description', 'imageQuery'],
                    'additionalProperties': false,
                  },
                  'minItems': schemaMinSlides,
                  'maxItems': maxSlides,
                },
              },
              'required': ['count', 'slides'],
              'additionalProperties': false,
            },
          ),
        ),
      );

      final response = completion.choices.first.message.content;
      final decodedResponse = AppHelper.jsonDecodeHelper(response);

      final List<dynamic> slidesData = decodedResponse['slides'] as List<dynamic>;
      final int slideCount = slidesData.length;

      if (slideCount == 0) {
        throw Exception('No slides were generated.');
      }

      for (int i = 0; i < slideCount; i++) {
        final slide = slidesData[i] as Map<String, dynamic>;
        final String title = slide['title'] as String;
        final String description = slide['description'] ?? '';
        final String imageQuery = slide['imageQuery'] ?? 'default';
        final List<String>? imageUrls = await _fetchPexelsImages(imageQuery, page: 1);

        slides.add(
          SlideItem(
            id: DateTime.now().millisecondsSinceEpoch.toString() + i.toString(),
            title: title,
            description: description,
            image: imageUrls?.isNotEmpty ?? false ? imageUrls!.first : null,
            imagePosition: 'right',
            imageQuery: imageQuery,
            availableImages: imageUrls,
            backgroundIndex: i < ((themes.firstWhereOrNull((t) => t.id == selectedTheme.value)?.slides) ?? []).length ? i : null,
          ),
        );
        titleControllers[slides.last.id] = TextEditingController(text: title);
        descriptionControllers[slides.last.id] = TextEditingController(text: description);
        titleFocusNodes[slides.last.id] = FocusNode();
        descriptionFocusNodes[slides.last.id] = FocusNode();
        titleEditableTextKeys[slides.last.id] = GlobalKey<EditableTextState>();
        descriptionEditableTextKeys[slides.last.id] = GlobalKey<EditableTextState>();
        isEditingDescription[slides.last.id] = false;

        progress.value = i + 1;
        await Future.delayed(const Duration(milliseconds: 100));
      }

      progress.value = slideCount;
      result.value = AppHelper.translate('slide_deck_generated_successfully');
      return true;
    } catch (e) {
      debugPrint("Creation Error: $e");
      result.value = AppHelper.translate('error_processing_slide_deck');
      if (localContext.mounted) {
        ScaffoldMessenger.of(localContext).showSnackBar(SnackBar(content: Text(AppHelper.translate("error_msg", args: [e.toString()]))));
      }
      return false;
    } finally {
      isGenerating.value = false;
    }
  }

  Future<void> saveSlideDeck() async {
    BuildContext localContext = context;

    if (isSavingSlideDeck.value && localActivity.value == null) return;

    isSavingSlideDeck.value = true;
    try {
      for (int i = 0; i < slides.length; i++) {
        final slide = slides[i];
        final newTitle = titleControllers[slide.id]?.text ?? slide.title;
        final newDescription = descriptionControllers[slide.id]?.text ?? slide.description ?? '';
        slide
          ..title = newTitle
          ..description = newDescription;

        slides[i] = slide;
      }

      final validClassIds = selectedClassIds
          .where(
            (e) => (selectedModule.value?.assignedClassIds ?? []).contains(e) && (studyProgram.value?.assignedClassIds ?? []).contains(e) && (selectedLearningUnit.value?.assignedClassIds ?? []).contains(e),
          )
          .toList();

      final activityData = localActivity.value!.copyWith(
        id: activity?.id ?? dbRefs.activityRef.doc().id,
        code: (activity?.code ?? '') == '' ? AppHelper.generateRandomUppercaseString(4) : activity?.code,
        userId: studyProgram.value?.userId ?? dbRefs.auth.currentUser!.uid,
        studyProgramId: studyProgramId,
        moduleId: selectedModule.value!.id,
        unitId: selectedLearningUnit.value!.id,
        title: titleController.text,
        briefDescription: briefDescriptionController.text,
        order: localActivity.value?.order ?? 0,
        settingsByClass: {},
        assignedClassIds: validClassIds,
        classSchedules: classSchedules.isNotEmpty
            ? Map.fromEntries(
                classSchedules.entries.where((entry) => validClassIds.contains(entry.key)).map((entry) => MapEntry(entry.key, {'startTime': entry.value['startTime'], 'endTime': entry.value['endTime']})),
              )
            : null,
        slideDeckTheme: selectedTheme.value,
        aiSearchIndex: AppHelper.searchIndexGenerator(titleController.text.trim().toLowerCase()),
        aiLanguage: outputLanguage.value,
        aiSlides: slides, // Saves overwritten populated slides
        lessonNote: noteController.text,
      );

      final firestoreRef = dbRefs.activityRef.doc(activityData.id);
      await firestoreRef.set(activityData.toFirebase(), SetOptions(merge: true));
      result.value = AppHelper.translate('saved_successfully');
      if (localContext.mounted) {
        AppSnackbar.success(context, result.value.toSentenceCase());
        AppRoutes.goBack(context: localContext);
      }
    } catch (e) {
      result.value = AppHelper.translate('error_saving_slide_deck');
      if (localContext.mounted) {
        ScaffoldMessenger.of(localContext).showSnackBar(SnackBar(content: Text(result.value)));
      }
    } finally {
      isSavingSlideDeck.value = false;
    }
  }

  void showRegenerateDialog(BuildContext context, int index) {
    TextEditingController customPromptController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppHelper.translate('regenerate_slide_index', args: [(index + 1).toString()])),
        content: SizedBox(
          width: 400,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppHelper.translate('any_specific_improvements'), style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              TextField(
                controller: customPromptController,
                decoration: InputDecoration(
                  hintText: AppHelper.translate('regenerate_hint'),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            child: Text(AppHelper.translate('cancel'), style: const TextStyle(color: Colors.grey)),
            onPressed: () => Navigator.of(context).pop(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).primaryColor,
            ),
            child: Text(AppHelper.translate('regenerate'), style: const TextStyle(color: Colors.white)),
            onPressed: () {
              Navigator.of(context).pop();
              regenerateSlide(index, context, customInstruction: customPromptController.text);
            },
          ),
        ],
      ),
    );
  }

  Future<void> regenerateSlide(int index, BuildContext context, {String? customInstruction}) async {
    if (index < 0 || index >= slides.length) return;

    regeneratingSlideIndex.value = index;
    isGenerating.value = true;
    try {
      final slide = slides[index];

      // --- INJEKSI KONTEKS LEARNING UNIT ---
      String unitContextPrompt = "";
      if (selectedLearningUnit.value?.briefDescription?.isNotEmpty == true) {
        unitContextPrompt = '**Learning Unit Context:** "${selectedLearningUnit.value!.briefDescription}"\nEnsure the slide aligns with this curriculum context.';
      }

      final prompt =
          '''
Generate professional content for a PowerPoint slide.
**Current Title:** "${titleControllers[slide.id]?.text ?? slide.title}"
**General Topic:** "${topicController.text.trim()}"
$unitContextPrompt
**User Feedback/Refinement:** "${customInstruction ?? "Improve professional depth and clarity."}"
**Language:** ${languages.firstWhere((lang) => lang['code'] == outputLanguage.value, orElse: () => {'name': 'English'})['name']!} (IMPORTANT: If the "User Feedback/Refinement" explicitly requests a specific language or multiple languages, IGNORE this default language and STRICTLY FOLLOW the user's request).

**CRITICAL FORMATTING INSTRUCTIONS FOR JSON & LATEX:**
- Use `\\n` or `\\n\\n` strictly for newlines.
- ALL mathematical formulas, equations, or matrix representations MUST be formatted in standard LaTeX.
- IMPORTANT: You MUST use \$ for inline math and \$\$ for block math. Do not provide plain text math.
- Because the output is JSON, you MUST properly escape all backslashes in your LaTeX code.
- Structure the slide descriptions using Markdown.

**Instructions:**
1. Content must be in Markdown (detailed bullet points/bold text).
2. **Substance:** Provide 3-4 substantial points. Do not be vague. Use professional/academic tone.
3. **Constraint:** Content must NOT repeat the title.
4. **Imagery:** Provide a unique English image search query.
''';

      // [UPDATE] Menggunakan chat.completions.create dan ResponseFormat.jsonSchema terbaru
      final completion = await openAIClient!.chat.completions.create(
        ChatCompletionCreateRequest(
          model: gptModel,
          messages: [
            ChatMessage.system('You are an AI assistant that generates valid JSON for a slide.'),
            ChatMessage.user(prompt),
          ],
          responseFormat: ResponseFormat.jsonSchema(
            name: 'Slide',
            description: 'Slide content',
            strict: true,
            schema: {
              'type': 'object',
              'properties': {
                'title': {'type': 'string'},
                'description': {'type': 'string'},
                'imageQuery': {'type': 'string'},
              },
              'required': ['title', 'description', 'imageQuery'],
              'additionalProperties': false,
            },
          ),
        ),
      );

      final response = completion.choices.first.message.content;
      final decodedResponse = AppHelper.jsonDecodeHelper(response);
      final String title = decodedResponse['title'] ?? 'Untitled Slide';
      final String description = decodedResponse['description'] ?? '';
      final String imageQuery = decodedResponse['imageQuery'] ?? 'default';

      final String uniqueImageQuery = '$imageQuery slide${index}_${DateTime.now().millisecondsSinceEpoch}';
      List<String>? imageUrls = await _fetchPexelsImages(uniqueImageQuery, page: 1);

      final existingImages = slides.asMap().entries.where((entry) => entry.key != index && entry.value.image != null).map((entry) => entry.value.image).toList();
      int page = 2;
      while (imageUrls != null && imageUrls.isNotEmpty && imageUrls.every((url) => existingImages.contains(url)) && page <= 5) {
        imageUrls = await _fetchPexelsImages(uniqueImageQuery, page: page);
        page++;
      }

      updateSlide(
        index,
        image: imageUrls?.isNotEmpty ?? false ? imageUrls!.first : slide.image,
        imagePosition: slide.imagePosition ?? 'right',
        imageQuery: imageQuery,
        availableImages: imageUrls,
        backgroundIndex: slide.backgroundIndex,
      );
      titleControllers[slide.id]?.text = title;
      descriptionControllers[slide.id]?.text = description;
      result.value = AppHelper.translate('slide_regenerated_successfully', args: [index.toString()]);
    } catch (e) {
      result.value = AppHelper.translate('error_processing_slide');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.value)));
      }
    } finally {
      regeneratingSlideIndex.value = -1;
      isGenerating.value = false;
    }
  }

  Future<void> regenerateSlideImage(int index, String query, BuildContext context) async {
    if (index < 0 || index >= slides.length) return;

    regeneratingSlideIndex.value = index;
    isGenerating.value = true;
    try {
      final slide = slides[index];
      final String uniqueImageQuery = query;

      List<String>? imageUrls = await _fetchPexelsImages(uniqueImageQuery, page: 1);

      final existingImages = slides.asMap().entries.where((entry) => entry.key != index && entry.value.image != null).map((entry) => entry.value.image).toList();
      int page = 2;
      while (imageUrls != null && imageUrls.isNotEmpty && imageUrls.every((url) => existingImages.contains(url)) && page <= 5) {
        imageUrls = await _fetchPexelsImages(uniqueImageQuery, page: page);
        page++;
      }

      updateSlide(
        index,
        image: imageUrls?.isNotEmpty ?? false ? imageUrls!.first : null,
        imagePosition: slide.imagePosition ?? 'right',
        imageQuery: query,
        availableImages: imageUrls,
        backgroundIndex: slide.backgroundIndex,
      );
      result.value = AppHelper.translate('image_for_slide_added', args: [index.toString()]);
    } catch (e) {
      result.value = AppHelper.translate('error_processing_slide');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(result.value)));
      }
    } finally {
      regeneratingSlideIndex.value = -1;
      isGenerating.value = false;
    }
  }

  @override
  void dispose() {
    topicController.dispose();
    additionalInstructionsController.dispose();
    titleController.dispose();
    imageSearchController.dispose();
    titleControllers.forEach((_, controller) => controller.dispose());
    descriptionControllers.forEach((_, controller) => controller.dispose());
    titleFocusNodes.forEach((_, focusNode) => focusNode.dispose());
    descriptionFocusNodes.forEach((_, focusNode) => focusNode.dispose());
    super.dispose();
  }

  void toggleEditingDescription(String slideId) {
    isEditingDescription[slideId] = !isEditingDescription[slideId]!;
  }
}
