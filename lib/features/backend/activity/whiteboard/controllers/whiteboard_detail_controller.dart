import 'dart:async';
import 'dart:ui' as ui;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/whiteboard/image_content.dart';
import 'package:skulhub/models/activity/whiteboard/triangle.dart';
import 'package:skulhub/models/activity/whiteboard/whiteboard_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/package/drawing_board/flutter_drawing_board.dart';
import 'package:skulhub/package/drawing_board/paint_contents.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/storage_service.dart';

class WhiteboardDetailController extends GetxController {
  final Activity activity;
  final String classroomId;
  final String programId;

  WhiteboardDetailController({
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  // -----------------------------------------------------------------
  // OBSERVABLES
  // -----------------------------------------------------------------
  Rxn<UserModel> user = Get.find<UserController>().userData;
  final DrawingController drawingController = DrawingController();
  final dbRefs = Get.find<FirestoreReferences>();
  late final DocumentReference presentationRef;
  late final FirebaseStorage storage;

  final adminUserId = RxnString();
  final adminName = RxnString();
  RxList<String> userDrawingAccess = <String>[].obs;
  RxBool isSaving = false.obs;
  RxBool isDrawing = false.obs;
  RxBool isAddingImage = false.obs;
  RxDouble colorOpacity = 1.0.obs;

  StreamSubscription<DocumentSnapshot>? firestoreSub;

  // CRITICAL FLAG: Prevents the local drawing update from re-triggering a save
  // while loading a new state from the network.
  RxBool isUpdatingState = false.obs;

  RxInt currentSlideIndex = 0.obs;
  RxBool canDraw = false.obs;
  final presentationTimestamp = Rxn<Timestamp>();
  final lastUpdatedBy = Rxn<LastUpdatedBy>();
  final accessedBy = RxList<UserAccess>([]);

  final ImagePicker picker = ImagePicker();
  RxBool presentationExists = false.obs;
  RxBool firstLoading = true.obs;
  final errorValue = RxString('');
  final RxString currentBackgroundUrl = ''.obs;
  final Rx<Whiteboard?> whiteboard = Rxn<Whiteboard>();

  bool get isAdmin {
    final currentUserId = user.value?.id;
    return currentUserId == adminUserId.value || user.value?.role == 'admin';
  }

  // -----------------------------------------------------------------
  @override
  void onInit() {
    super.onInit();
    storage = FirebaseStorage.instance;
    drawingController.setStyle(color: Colors.black);
    _initFirestoreRef();
    drawingController.addListener(onDrawingChange);

    ever(userDrawingAccess, (_) => checkDrawingPermission());

    ever(canDraw, (bool allowed) {
      drawingController.setBoardEnable(allowed);
      if (kDebugMode) debugPrint('Drawing board ${allowed ? 'enabled' : 'disabled'}');
    });
  }

  @override
  void onClose() {
    drawingController.removeListener(onDrawingChange);
    firestoreSub?.cancel();
    markUserInactive();
    drawingController.dispose();
    super.onClose();
  }

  // -----------------------------------------------------------------
  // FIRESTORE INITIALISATION – FIRST LOAD MUST LOAD SLIDE
  // -----------------------------------------------------------------
  void _initFirestoreRef() async {
    await Get.find<FirestoreReferences>().waitForInitialization();
    presentationRef = dbRefs.whiteboardRef.doc(activity.id);

    await loadPresentationData(shouldLoadSlide: true);

    firstLoading.value = false;

    if (presentationExists.value) {
      await logAccess(markActive: true);
      listenToFirestoreChanges();
      checkDrawingPermission();
    }
  }

  // -----------------------------------------------------------------
  // LOAD INITIAL DOC – ONLY LOAD SLIDE IF NEEDED
  // -----------------------------------------------------------------
  Future<void> loadPresentationData({bool shouldLoadSlide = true}) async {
    try {
      isUpdatingState.value = true;
      final doc = await presentationRef.get();
      if (!doc.exists) {
        presentationExists.value = false;
        _createPresentationIfMissing();
        return;
      }
      presentationExists.value = true;
      final data = doc.data() as Map<String, dynamic>;
      final newWb = Whiteboard.fromMap(activity.id, data);

      final bool indexChanged = newWb.currentSlideIndex != currentSlideIndex.value;
      final bool isFirstLoad = whiteboard.value == null;

      // Sync all data
      whiteboard.value = newWb;
      adminUserId.value = sanitizeFirebaseKey(newWb.adminUserId);
      currentSlideIndex.value = newWb.currentSlideIndex;
      userDrawingAccess.value = newWb.userDrawingAccess.map(sanitizeFirebaseKey).toList();
      presentationTimestamp.value = newWb.timestamp;
      lastUpdatedBy.value = newWb.lastUpdatedBy;

      accessedBy.assignAll(
        newWb.accessedBy
            .map(
              (ua) => UserAccess(
                userId: sanitizeFirebaseKey(ua.userId),
                name: ua.name,
                timestamp: ua.timestamp,
                isActive: ua.isActive,
              ),
            )
            .toList(),
      );

      // Only load slide if first time or index changed
      if (shouldLoadSlide && (isFirstLoad || indexChanged)) {
        await loadSlide(currentSlideIndex.value);
      } else {
        final slide = newWb.slides[safeIndex(currentSlideIndex.value, newWb.slides.length)];
        currentBackgroundUrl.value = slide.backgroundUrl ?? '';
      }

      checkDrawingPermission();
    } catch (e) {
      errorValue.value = 'Error loading presentation: $e';
      presentationExists.value = false;
    } finally {
      isUpdatingState.value = false;
    }
  }

  // -----------------------------------------------------------------
  // REAL-TIME LISTENER – SINGLE SOURCE OF TRUTH
  // -----------------------------------------------------------------
  void listenToFirestoreChanges() {
    firestoreSub = presentationRef.snapshots().listen((snapshot) async {
      if (!snapshot.exists) return;

      final data = snapshot.data() as Map<String, dynamic>;
      final newWb = Whiteboard.fromMap(activity.id, data);

      final int newIndex = newWb.currentSlideIndex;
      final bool indexChanged = newIndex != currentSlideIndex.value;

      // Compare drawing data on current slide
      final oldSlide = whiteboard.value?.slides[safeIndex(currentSlideIndex.value, whiteboard.value?.slides.length ?? 0)];
      final newSlide = newWb.slides[safeIndex(newIndex, newWb.slides.length)];
      final bool drawingDataChanged = !listEquals(oldSlide?.drawingData, newSlide.drawingData);

      // Set flag before updating UI based on remote data
      isUpdatingState.value = true;

      // UPDATE MODEL
      whiteboard.value = newWb;
      adminUserId.value = sanitizeFirebaseKey(newWb.adminUserId);
      currentSlideIndex.value = newIndex;
      userDrawingAccess.value = newWb.userDrawingAccess.map(sanitizeFirebaseKey).toList();
      presentationTimestamp.value = newWb.timestamp;
      lastUpdatedBy.value = newWb.lastUpdatedBy;

      accessedBy.assignAll(
        newWb.accessedBy
            .map(
              (ua) => UserAccess(
                userId: sanitizeFirebaseKey(ua.userId),
                name: ua.name,
                timestamp: ua.timestamp,
                isActive: ua.isActive,
              ),
            )
            .toList(),
      );

      // RELOAD IF NEEDED
      if (indexChanged || drawingDataChanged) {
        await loadSlide(currentSlideIndex.value);
      } else {
        currentBackgroundUrl.value = newSlide.backgroundUrl ?? '';
      }

      checkDrawingPermission();

      // Clear flag after updating UI
      isUpdatingState.value = false;
    });
  }

  // -----------------------------------------------------------------
  // LOG ACCESS
  // -----------------------------------------------------------------
  Future<void> logAccess({bool markActive = false}) async {
    final now = Timestamp.now();
    final userId = sanitizeFirebaseKey(user.value?.id ?? 'unknown');
    final userName = user.value?.name ?? 'Unknown User';

    final newEntry = UserAccess(
      userId: userId,
      name: userName,
      timestamp: now,
      isActive: markActive,
    );

    // Using arrayUnion/arrayRemove is appropriate here as conflicts don't matter much.
    final existing = accessedBy.where((ua) => ua.userId == userId).toList();
    if (existing.isNotEmpty) {
      await presentationRef.set({
        'accessedBy': FieldValue.arrayRemove(existing.map((e) => e.toMap()).toList()),
      }, SetOptions(merge: true));
    }

    await presentationRef.set({
      'accessedBy': FieldValue.arrayUnion([newEntry.toMap()]),
    }, SetOptions(merge: true));
  }

  void markUserInactive() async {
    await logAccess(markActive: false);
  }

  // -----------------------------------------------------------------
  // SLIDE LOADING
  // -----------------------------------------------------------------
  Future<void> loadSlide(int index) async {
    if (whiteboard.value == null || index < 0 || index >= whiteboard.value!.slides.length) return;

    print('load Slides');

    // Clearing the controller triggers onDrawingChange(), so isUpdatingState must be true
    drawingController.clear();

    final slide = whiteboard.value!.slides[index];
    final List<Map<String, dynamic>>? jsonList = slide.drawingData;

    if (jsonList != null && jsonList.isNotEmpty) {
      final contents = await convertJsonToContents(jsonList);
      drawingController.addContents(contents);
    }

    currentBackgroundUrl.value = slide.backgroundUrl ?? '';
    currentSlideIndex.value = index;
  }

  // -----------------------------------------------------------------
  // CONVERT JSON → PaintContent
  // -----------------------------------------------------------------
  // -----------------------------------------------------------------
  // CONVERT JSON → PaintContent
  // -----------------------------------------------------------------
  Future<List<PaintContent>> convertJsonToContents(List<Map<String, dynamic>> jsonList) async {
    print('convertJsonToContents');

    final List<PaintContent> contents = [];
    for (final map in jsonList) {
      try {
        final type = map['type'] as String?;
        if (type == null) continue;

        // CRITICAL FIX: Create a mutable copy of the map to perform type coercion
        final mutableMap = Map<String, dynamic>.from(map);

        // Apply the coerced map to the deserialization logic
        PaintContent? content;
        switch (type) {
          case 'SimpleLine':
            // Pass the potentially coerced map
            content = SimpleLine.fromJson(mutableMap);
            break;
          case 'SmoothLine':
            content = SmoothLine.fromJson(mutableMap);
            break;
          case 'StraightLine':
            content = StraightLine.fromJson(mutableMap);
            break;
          case 'Rectangle':
            content = Rectangle.fromJson(mutableMap);
            break;
          case 'Circle':
            content = Circle.fromJson(mutableMap);
            break;
          case 'Eraser':
            content = Eraser.fromJson(mutableMap);
            break;
          case 'Triangle':
            content = Triangle.fromJson(mutableMap);
            break;
          case 'ImageContent':
            // ImageContent also needs internal handling, but we fix the external call here.
            final ic = ImageContent.fromJson(mutableMap);

            final img = await getImage(ic.imageUrl);
            contents.add(
              ImageContent.data(
                startPoint: ic.startPoint,
                size: ic.size,
                image: img,
                imageUrl: ic.imageUrl,
                paint: ic.paint,
              ),
            );
            break;
          default:
            if (kDebugMode) debugPrint('Unknown type: $type');
        }
        if (content != null) contents.add(content);
      } catch (e) {
        // Keep your debug print, which is now more informative.
        print('Parse error: $e');
      }
    }
    return contents;
  }

  // -----------------------------------------------------------------
  // FAST DIRECT WRITE TO FIRESTORE (Non-Atomic)
  // -----------------------------------------------------------------
  Future<void> writeDrawingToFirebase() async {
    if (!canDraw.value || whiteboard.value == null || isSaving.value) return;

    isSaving.value = true;
    final now = Timestamp.now();
    final currentUserId = sanitizeFirebaseKey(user.value?.id ?? '');
    final currentSlide = currentSlideIndex.value;

    try {
      // 1. Get the current drawing data from the board.
      final rawDrawingData = drawingController.getJsonList();

      // 2. Create the new slides array by applying local drawing data
      // NOTE: This assumes whiteboard.value is reasonably up-to-date and is the fastest path.
      final slides = List<Slide>.from(whiteboard.value!.slides);
      slides[currentSlide] = slides[currentSlide].copyWith(drawingData: rawDrawingData);

      // 3. Prepare the update map.
      final updateMap =
          {
                'slides': slides.map((s) => s.toMap()).toList(),
                'timestamp': now,
                'lastUpdatedBy': LastUpdatedBy(
                  userId: currentUserId,
                ).toMap(),
              }
              as Map<String, dynamic>;

      // 4. Perform the fast, direct set (merge).
      await presentationRef.set(updateMap, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore direct write error: $e');
    } finally {
      isSaving.value = false;
    }
  }

  // -----------------------------------------------------------------
  // CLEAR CURRENT SLIDE – DIRECT WRITE
  // -----------------------------------------------------------------
  Future<void> clearCurrentSlideDrawing() async {
    if (!canDraw.value || whiteboard.value == null) return;

    isUpdatingState.value = true;
    drawingController.clear();

    final now = Timestamp.now();
    final currentUserId = sanitizeFirebaseKey(user.value?.id ?? '');

    try {
      final slides = List<Slide>.from(whiteboard.value!.slides);
      slides[currentSlideIndex.value] = slides[currentSlideIndex.value].copyWith(drawingData: <Map<String, dynamic>>[]);

      final updateMap =
          {
                'slides': slides.map((s) => s.toMap()).toList(),
                'timestamp': now,
                'lastUpdatedBy': LastUpdatedBy(
                  userId: currentUserId,
                ).toMap(),
              }
              as Map<String, dynamic>;

      await presentationRef.set(updateMap, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore clear error: $e');
    } finally {
      isUpdatingState.value = false;
    }
  }

  // -----------------------------------------------------------------
  // ADD / DELETE SLIDE – DIRECT WRITE
  // -----------------------------------------------------------------
  void addNewSlide() async {
    if (!canDraw.value || whiteboard.value == null) return;

    final now = Timestamp.now();
    final currentUserId = sanitizeFirebaseKey(user.value?.id ?? '');

    try {
      final newSlide = Slide(drawingData: <Map<String, dynamic>>[], backgroundUrl: '');
      final slides = List<Slide>.from(whiteboard.value!.slides)..add(newSlide);
      final newIndex = slides.length - 1;

      final updateMap =
          {
                'slides': slides.map((s) => s.toMap()).toList(),
                'currentSlideIndex': newIndex,
                'timestamp': now,
                'lastUpdatedBy': LastUpdatedBy(
                  userId: currentUserId,
                ).toMap(),
              }
              as Map<String, dynamic>;

      await presentationRef.set(updateMap, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore add slide error: $e');
    }
  }

  void deleteSlide(int index) async {
    if (!canDraw.value || whiteboard.value == null || whiteboard.value!.slides.length <= 1) return;

    final now = Timestamp.now();
    final currentUserId = sanitizeFirebaseKey(user.value?.id ?? '');

    try {
      final slides = List<Slide>.from(whiteboard.value!.slides)..removeAt(index);
      int newIndex = currentSlideIndex.value;
      if (newIndex >= slides.length) newIndex = slides.length - 1;
      if (newIndex > index) newIndex--;

      final updateMap =
          {
                'slides': slides.map((s) => s.toMap()).toList(),
                'currentSlideIndex': newIndex,
                'timestamp': now,
                'lastUpdatedBy': LastUpdatedBy(
                  userId: currentUserId,
                ).toMap(),
              }
              as Map<String, dynamic>;

      await presentationRef.set(updateMap, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Firestore delete slide error: $e');
    }
  }

  // -----------------------------------------------------------------
  // SWITCH SLIDE – DIRECT WRITE
  // -----------------------------------------------------------------
  Future<void> updateSlideIndex(int newIndex) async {
    if (whiteboard.value == null || newIndex < 0 || newIndex >= whiteboard.value!.slides.length) return;

    final now = Timestamp.now();
    final currentUserId = sanitizeFirebaseKey(user.value?.id ?? '');

    // Save current drawing if allowed *before* switching
    if (canDraw.value) {
      // Set flag to prevent listener loop on direct write
      isUpdatingState.value = true;

      final currentData = drawingController.getJsonList();
      final slides = List<Slide>.from(whiteboard.value!.slides);

      // Update the old slide's data locally
      slides[currentSlideIndex.value] = slides[currentSlideIndex.value].copyWith(drawingData: currentData);

      final updateMap =
          {
                'currentSlideIndex': newIndex,
                'slides': slides.map((s) => s.toMap()).toList(),
                'timestamp': now,
                'lastUpdatedBy': LastUpdatedBy(
                  userId: currentUserId,
                ).toMap(),
              }
              as Map<String, dynamic>;

      try {
        await presentationRef.set(updateMap, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Slide switch failed: $e');
      } finally {
        // We rely on the listener to fire and clear the isUpdatingState flag after loadSlide.
      }
    } else {
      // If cannot draw, only update the index
      final updateMap =
          {
                'currentSlideIndex': newIndex,
                'timestamp': now,
                'lastUpdatedBy': LastUpdatedBy(
                  userId: currentUserId,
                ).toMap(),
              }
              as Map<String, dynamic>;

      await presentationRef.set(updateMap, SetOptions(merge: true));
    }
  }

  // -----------------------------------------------------------------
  // IMAGE / BACKGROUND – GUARDED
  // -----------------------------------------------------------------
  Future<void> addDraggableImage(BuildContext context) async {
    if (!canDraw.value || isSaving.value || whiteboard.value == null) return;

    isAddingImage.value = true;
    try {
      final file = await StorageService.getImage(
        source: ImageSource.gallery,
        context: context,
        disableCrop: false,
      );
      if (file == null) return;

      final path = 'presentations/${activity.id}/img_${currentSlideIndex.value}_${Timestamp.now().millisecondsSinceEpoch}.jpg';
      await StorageService.uploadFile(path: path, file: file, contentType: 'image/jpeg');
      final url = await FirebaseStorage.instance.ref(path).getDownloadURL();

      final img = await getImage(url);
      final ic = ImageContent(img, imageUrl: url);

      // Temporarily disable listening to prevent the write from looping
      isUpdatingState.value = true;
      drawingController.setPaintContent(ic);
      isUpdatingState.value = false;

      // Call the direct save
      await writeDrawingToFirebase();
    } catch (e) {
      debugPrint('Image upload error: $e');
    } finally {
      isAddingImage.value = false;
    }
  }

  Future<void> setSlideBackground(BuildContext context) async {
    if (!isAdmin || whiteboard.value == null) return;

    isAddingImage.value = true;
    final now = Timestamp.now();
    final currentUserId = sanitizeFirebaseKey(user.value?.id ?? '');
    final currentSlide = currentSlideIndex.value;

    try {
      final file = await StorageService.getImage(
        source: ImageSource.gallery,
        context: context,
        disableCrop: false,
      );
      if (file == null) return;

      final path = 'presentations/${activity.id}/bg_${currentSlideIndex.value}_${Timestamp.now().millisecondsSinceEpoch}.jpg';
      await StorageService.uploadFile(path: path, file: file, contentType: 'image/jpeg');
      final url = await FirebaseStorage.instance.ref(path).getDownloadURL();

      final slides = List<Slide>.from(whiteboard.value!.slides);
      slides[currentSlide] = slides[currentSlide].copyWith(backgroundUrl: url);

      final updateMap =
          {
                'slides': slides.map((s) => s.toMap()).toList(),
                'timestamp': now,
                'lastUpdatedBy': LastUpdatedBy(
                  userId: currentUserId,
                ).toMap(),
              }
              as Map<String, dynamic>;

      await presentationRef.set(updateMap, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Bg upload error: $e');
    } finally {
      isAddingImage.value = false;
    }
  }

  Future<void> removeSlideBackground() async {
    if (!isAdmin || whiteboard.value == null) return;

    final now = Timestamp.now();
    final currentUserId = sanitizeFirebaseKey(user.value?.id ?? '');
    final currentSlide = currentSlideIndex.value;

    try {
      final slides = List<Slide>.from(whiteboard.value!.slides);
      slides[currentSlide] = slides[currentSlide].copyWith(backgroundUrl: '');

      final updateMap =
          {
                'slides': slides.map((s) => s.toMap()).toList(),
                'timestamp': now,
                'lastUpdatedBy': LastUpdatedBy(
                  userId: currentUserId,
                ).toMap(),
              }
              as Map<String, dynamic>;

      await presentationRef.set(updateMap, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Remove Bg error: $e');
    }
  }

  // -----------------------------------------------------------------
  // DRAWING PERMISSION
  // -----------------------------------------------------------------
  void checkDrawingPermission() {
    final currentUserId = sanitizeFirebaseKey(user.value?.id ?? '');

    if (userDrawingAccess.isNotEmpty) {
      canDraw.value = userDrawingAccess.contains(currentUserId);
    } else {
      canDraw.value = isAdmin;
    }
  }

  // -----------------------------------------------------------------
  // GRANT / REVOKE
  // -----------------------------------------------------------------
  Future<void> grantDrawingAccess(String uid) async {
    final s = sanitizeFirebaseKey(uid);
    if (!userDrawingAccess.contains(s)) {
      await presentationRef.set({
        'userDrawingAccess': FieldValue.arrayUnion([s]),
      }, SetOptions(merge: true));
    }
  }

  Future<void> revokeDrawingAccess(String uid) async {
    final s = sanitizeFirebaseKey(uid);
    if (userDrawingAccess.contains(s)) {
      await presentationRef.set({
        'userDrawingAccess': FieldValue.arrayRemove([s]),
      }, SetOptions(merge: true));
    }
  }

  // -----------------------------------------------------------------
  // UTILS
  // -----------------------------------------------------------------
  Future<ui.Image> getImage(String url) async {
    final c = Completer<ImageInfo>();
    final img = NetworkImage(url);
    img.resolve(const ImageConfiguration()).addListener(ImageStreamListener((info, _) => c.complete(info)));
    final info = await c.future;
    return info.image;
  }

  void onDrawingChange() {
    // CRITICAL FIX: Only call the write if we are not currently updating state
    // from a Firestore snapshot. This prevents the infinite loop.
    if (canDraw.value && !isSaving.value && !isUpdatingState.value) {
      writeDrawingToFirebase();
    }
  }

  int safeIndex(int i, int len) => i < 0 ? 0 : (i >= len ? len - 1 : i);

  String sanitizeFirebaseKey(String key) => key.replaceAll(RegExp(r'[.#$/\[\]]'), '_');

  // -----------------------------------------------------------------
  // CREATE PRESENTATION IF MISSING
  // -----------------------------------------------------------------
  Future<void> _createPresentationIfMissing() async {
    if (presentationExists.value) return;

    final now = Timestamp.now();
    final initSlide = Slide(drawingData: <Map<String, dynamic>>[], backgroundUrl: '');
    final newWhiteboard = Whiteboard(
      id: activity.id,
      title: 'Untitled Whiteboard',
      slides: [initSlide],
      adminUserId: user.value?.id ?? '',
      currentSlideIndex: 0,
      userDrawingAccess: <String>[],
      timestamp: now,
      lastUpdatedBy: LastUpdatedBy(userId: sanitizeFirebaseKey(user.value?.id ?? '')),
      accessedBy: <UserAccess>[],
    );

    try {
      await presentationRef.set(newWhiteboard.toMap(), SetOptions(merge: true));
      await loadPresentationData(shouldLoadSlide: true);
      if (kDebugMode) debugPrint('Created new whiteboard for activity ${activity.id}');
    } catch (e) {
      errorValue.value = 'Failed to create whiteboard: $e';
      if (kDebugMode) debugPrint(errorValue.value);
    }
  }
}
