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
import '../helper/point_reduction.dart';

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

  Timer? debounceTimer;
  StreamSubscription<DocumentSnapshot>? firestoreSub;
  RxBool isLocalChange = false.obs;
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

    // Re-check permission when access list changes
    ever(userDrawingAccess, (_) => checkDrawingPermission());

    // When permission revoked → disable board + cancel pending save
    ever(canDraw, (bool allowed) {
      drawingController.setBoardEnable(allowed);
      if (!allowed) {
        debounceTimer?.cancel();
        debounceTimer = null;
      }
      if (kDebugMode) debugPrint('Drawing board ${allowed ? 'enabled' : 'disabled'}');
    });
  }

  @override
  void onClose() {
    drawingController.removeListener(onDrawingChange);
    firestoreSub?.cancel();
    markUserInactive();
    drawingController.dispose();
    debounceTimer?.cancel();
    super.onClose();
  }

  // -----------------------------------------------------------------
  // FIRESTORE INITIALISATION – FIRST LOAD MUST LOAD SLIDE
  // -----------------------------------------------------------------
  void _initFirestoreRef() async {
    await Get.find<FirestoreReferences>().waitForInitialization();
    presentationRef = dbRefs.whiteboardRef.doc(activity.id);

    // FIRST LOAD → MUST LOAD SLIDE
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
    }
  }

  // -----------------------------------------------------------------
  // REAL-TIME LISTENER – ONLY INDEX + ACCESS LIST
  // -----------------------------------------------------------------
  void listenToFirestoreChanges() {
    firestoreSub = presentationRef.snapshots().listen((snapshot) async {
      if (isLocalChange.value) {
        isLocalChange.value = false;
        return;
      }
      if (!snapshot.exists) return;

      final data = snapshot.data() as Map<String, dynamic>;
      final newWb = Whiteboard.fromMap(activity.id, data);

      final int newIndex = newWb.currentSlideIndex;
      final bool indexChanged = newIndex != currentSlideIndex.value;

      // Compare drawing data on current slide
      final oldSlide = whiteboard.value?.slides[safeIndex(currentSlideIndex.value, whiteboard.value?.slides.length ?? 0)];
      final newSlide = newWb.slides[safeIndex(newIndex, newWb.slides.length)];
      final bool drawingDataChanged = !listEquals(oldSlide?.drawingData, newSlide.drawingData);

      print('dra ${drawingDataChanged}');

      // UPDATE MODEL
      whiteboard.value = newWb;
      currentSlideIndex.value = newIndex;
      userDrawingAccess.value = newWb.userDrawingAccess.map(sanitizeFirebaseKey).toList();

      // RELOAD IF NEEDED
      if (indexChanged || drawingDataChanged) {
        await loadSlide(currentSlideIndex.value);
      } else {
        currentBackgroundUrl.value = newSlide.backgroundUrl ?? '';
      }

      checkDrawingPermission();
    });
  }

  // -----------------------------------------------------------------
  // LOG ACCESS – NO DUPLICATES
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

    final existing = accessedBy.where((ua) => ua.userId == userId).toList();
    if (existing.isNotEmpty) {
      accessedBy.removeWhere((ua) => ua.userId == userId);
      await presentationRef.set({
        'accessedBy': FieldValue.arrayRemove(existing.map((e) => e.toMap()).toList()),
      }, SetOptions(merge: true));
    }

    accessedBy.add(newEntry);
    accessedBy.refresh();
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
  Future<List<PaintContent>> convertJsonToContents(List<Map<String, dynamic>> jsonList) async {
    final List<PaintContent> contents = [];
    for (final map in jsonList) {
      try {
        final type = map['type'] as String?;
        if (type == null) continue;

        PaintContent? content;
        switch (type) {
          case 'SimpleLine':
            content = SimpleLine.fromJson(map);
            break;
          case 'SmoothLine':
            content = SmoothLine.fromJson(map);
            break;
          case 'StraightLine':
            content = StraightLine.fromJson(map);
            break;
          case 'Rectangle':
            content = Rectangle.fromJson(map);
            break;
          case 'Circle':
            content = Circle.fromJson(map);
            break;
          case 'Eraser':
            content = Eraser.fromJson(map);
            break;
          case 'Triangle':
            content = Triangle.fromJson(map);
            break;
          case 'ImageContent':
            final ic = ImageContent.fromJson(map);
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
        if (kDebugMode) debugPrint('Parse error: $e');
      }
    }
    return contents;
  }

  // -----------------------------------------------------------------
  // SAVE TO FIRESTORE – GUARDED
  // -----------------------------------------------------------------
  Future<void> saveToFirebase() async {
    if (!canDraw.value || whiteboard.value == null || isSaving.value) return;

    isSaving.value = true;
    isLocalChange.value = true;
    isDrawing.value = false;

    try {
      final raw = drawingController.getJsonList();
      // final reduced = <Map<String, dynamic>>[];
      //
      // for (final map in raw) {
      //   final originalPoints = map['points'] as List?;
      //   if (originalPoints != null && originalPoints.length > 50) {
      //     final tolerance = originalPoints.length > 200 ? 1.3 : 1.4;
      //     final reducedPoints = PointReduction.reducePoints(
      //       originalPoints.map((p) => Offset(p['dx'], p['dy'])).toList(),
      //       tolerance,
      //     );
      //     map['points'] = reducedPoints.map((p) => {'dx': p.dx, 'dy': p.dy}).toList();
      //   }
      //   reduced.add(map);
      // }

      final slides = List<Slide>.from(whiteboard.value!.slides);
      slides[currentSlideIndex.value] = slides[currentSlideIndex.value].copyWith(drawingData: raw);

      final now = Timestamp.now();
      final updateMap =
          {
                'slides': slides.map((s) => s.toMap()).toList(),
                'currentSlideIndex': currentSlideIndex.value,
                'timestamp': now,
                'lastUpdatedBy': LastUpdatedBy(
                  userId: sanitizeFirebaseKey(user.value?.id ?? ''),
                ).toMap(),
              }
              as Map<String, dynamic>;

      await presentationRef.set(updateMap, SetOptions(merge: true));

      whiteboard.value = whiteboard.value!.copyWith(
        slides: slides,
        currentSlideIndex: currentSlideIndex.value,
        timestamp: now,
        lastUpdatedBy: LastUpdatedBy(userId: sanitizeFirebaseKey(user.value?.id ?? '')),
      );
    } catch (e) {
      debugPrint('Firestore save error: $e');
    } finally {
      isSaving.value = false;
    }
  }

  // -----------------------------------------------------------------
  // CLEAR CURRENT SLIDE – GUARDED
  // -----------------------------------------------------------------
  Future<void> clearCurrentSlideDrawing() async {
    if (!canDraw.value || whiteboard.value == null) return;

    drawingController.clear();
    final slides = List<Slide>.from(whiteboard.value!.slides);
    slides[currentSlideIndex.value] = slides[currentSlideIndex.value].copyWith(drawingData: <Map<String, dynamic>>[]);

    final now = Timestamp.now();
    final updateMap =
        {
              'slides': slides.map((s) => s.toMap()).toList(),
              'timestamp': now,
              'lastUpdatedBy': LastUpdatedBy(
                userId: sanitizeFirebaseKey(user.value?.id ?? ''),
              ).toMap(),
            }
            as Map<String, dynamic>;

    await presentationRef.set(updateMap, SetOptions(merge: true));

    whiteboard.value = whiteboard.value!.copyWith(
      slides: slides,
      timestamp: now,
      lastUpdatedBy: LastUpdatedBy(userId: sanitizeFirebaseKey(user.value?.id ?? '')),
    );
  }

  // -----------------------------------------------------------------
  // ADD / DELETE SLIDE – GUARDED
  // -----------------------------------------------------------------
  void addNewSlide() {
    if (!canDraw.value || whiteboard.value == null) return;

    final newSlide = Slide(drawingData: <Map<String, dynamic>>[], backgroundUrl: '');
    final slides = List<Slide>.from(whiteboard.value!.slides)..add(newSlide);

    whiteboard.value = whiteboard.value!.copyWith(
      slides: slides,
      currentSlideIndex: slides.length - 1,
    );

    currentSlideIndex.value = slides.length - 1;
    currentBackgroundUrl.value = '';
    drawingController.clear();

    isLocalChange.value = true;
    saveToFirebase();
  }

  void deleteSlide(int index) {
    if (!canDraw.value || whiteboard.value == null || whiteboard.value!.slides.length <= 1) return;

    final slides = List<Slide>.from(whiteboard.value!.slides)..removeAt(index);
    if (currentSlideIndex.value >= slides.length) currentSlideIndex.value = slides.length - 1;
    if (currentSlideIndex.value > index) currentSlideIndex.value--;

    whiteboard.value = whiteboard.value!.copyWith(slides: slides);
    loadSlide(currentSlideIndex.value);
    saveToFirebase();
  }

  // -----------------------------------------------------------------
  // SWITCH SLIDE – FIXED RACE CONDITION
  // -----------------------------------------------------------------
  Future<void> updateSlideIndex(int newIndex) async {
    if (whiteboard.value == null || newIndex < 0 || newIndex >= whiteboard.value!.slides.length) return;

    isLocalChange.value = true;

    // Save current drawing if allowed
    if (canDraw.value) {
      final currentData = drawingController.getJsonList();
      final slides = List<Slide>.from(whiteboard.value!.slides);
      slides[currentSlideIndex.value] = slides[currentSlideIndex.value].copyWith(drawingData: currentData);
      whiteboard.value = whiteboard.value!.copyWith(slides: slides);
    }

    // Update index immediately
    currentSlideIndex.value = newIndex;

    // Save to Firestore
    final now = Timestamp.now();
    final updateMap =
        {
              'currentSlideIndex': newIndex,
              'slides': whiteboard.value!.slides.map((s) => s.toMap()).toList(),
              'timestamp': now,
              'lastUpdatedBy': LastUpdatedBy(
                userId: sanitizeFirebaseKey(user.value?.id ?? ''),
              ).toMap(),
            }
            as Map<String, dynamic>;

    try {
      await presentationRef.set(updateMap, SetOptions(merge: true));
      await loadSlide(newIndex);
    } catch (e) {
      debugPrint('Slide switch failed: $e');
      currentSlideIndex.value = whiteboard.value!.currentSlideIndex;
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
      drawingController.setPaintContent(ic);

      debounceSave();
    } catch (e) {
      debugPrint('Image upload error: $e');
    } finally {
      isAddingImage.value = false;
    }
  }

  Future<void> setSlideBackground(BuildContext context) async {
    if (!isAdmin || whiteboard.value == null) return;

    isAddingImage.value = true;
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
      slides[currentSlideIndex.value] = slides[currentSlideIndex.value].copyWith(backgroundUrl: url);

      final now = Timestamp.now();
      final updateMap =
          {
                'slides': slides.map((s) => s.toMap()).toList(),
                'timestamp': now,
                'lastUpdatedBy': LastUpdatedBy(
                  userId: sanitizeFirebaseKey(user.value?.id ?? ''),
                ).toMap(),
              }
              as Map<String, dynamic>;

      await presentationRef.set(updateMap, SetOptions(merge: true));

      whiteboard.value = whiteboard.value!.copyWith(slides: slides, timestamp: now);
      await loadSlide(currentSlideIndex.value);
    } catch (e) {
      debugPrint('Bg upload error: $e');
    } finally {
      isAddingImage.value = false;
    }
  }

  Future<void> removeSlideBackground() async {
    if (!isAdmin || whiteboard.value == null) return;

    final slides = List<Slide>.from(whiteboard.value!.slides);
    slides[currentSlideIndex.value] = slides[currentSlideIndex.value].copyWith(backgroundUrl: '');

    final now = Timestamp.now();
    final updateMap =
        {
              'slides': slides.map((s) => s.toMap()).toList(),
              'timestamp': now,
              'lastUpdatedBy': LastUpdatedBy(
                userId: sanitizeFirebaseKey(user.value?.id ?? ''),
              ).toMap(),
            }
            as Map<String, dynamic>;

    await presentationRef.set(updateMap, SetOptions(merge: true));

    currentBackgroundUrl.value = '';
    whiteboard.value = whiteboard.value!.copyWith(slides: slides, timestamp: now);
    await loadSlide(currentSlideIndex.value);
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
      userDrawingAccess.add(s);
      isLocalChange.value = true;
      await presentationRef.set({
        'userDrawingAccess': FieldValue.arrayUnion([s]),
      }, SetOptions(merge: true));
      checkDrawingPermission();
    }
  }

  Future<void> revokeDrawingAccess(String uid) async {
    final s = sanitizeFirebaseKey(uid);
    if (userDrawingAccess.contains(s)) {
      userDrawingAccess.remove(s);
      isLocalChange.value = true;
      await presentationRef.set({
        'userDrawingAccess': FieldValue.arrayRemove([s]),
      }, SetOptions(merge: true));
      checkDrawingPermission();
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

  void debounceSave() {
    debounceTimer?.cancel();
    debounceTimer = Timer(const Duration(milliseconds: 800), saveToFirebase);
  }

  void onDrawingChange() {
    if (canDraw.value && !isSaving.value) debounceSave();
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
