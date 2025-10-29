import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/whiteboard/image_content.dart';
import 'package:skulhub/models/activity/whiteboard/text_content.dart';
import 'package:skulhub/models/activity/whiteboard/triangle.dart';
import 'package:skulhub/models/activity/whiteboard/whiteboard_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/package/drawing_board/flutter_drawing_board.dart';
import 'package:skulhub/package/drawing_board/paint_contents.dart';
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

  Rxn<UserModel> user = Get.find<UserController>().userData;
  final DrawingController drawingController = DrawingController();
  late DatabaseReference databaseRef;
  late FirebaseStorage storage;
  final adminUserId = RxnString();
  final adminName = RxnString();
  RxList<String> userDrawingAccess = <String>[].obs;
  RxBool isSaving = false.obs;
  RxBool isDrawing = false.obs;
  RxBool isAddingImage = false.obs;
  RxDouble colorOpacity = 1.0.obs;
  Timer? debounceTimer;
  StreamSubscription<DatabaseEvent>? firebaseSubscription;
  RxBool isLocalChange = false.obs;
  RxInt currentSlideIndex = 0.obs;
  RxBool canDraw = false.obs;
  RxString presentationTimestamp = ''.obs;
  Rx<Map<String, String>?> lastUpdatedBy = Rx<Map<String, String>?>(null);
  RxList<Map<String, dynamic>> accessedBy = <Map<String, dynamic>>[].obs;
  final ImagePicker picker = ImagePicker();
  RxBool presentationExists = false.obs;
  RxBool firstLoading = true.obs;
  final errorValue = RxString('');
  bool get isAdmin => user.value?.id == adminUserId.value || user.value?.role == 'admin';

  final RxString currentBackgroundUrl = ''.obs;
  final Rx<Whiteboard?> whiteboard = Rxn<Whiteboard>();

  // -----------------------------------------------------------------
  // Helper: Convert Firebase snapshot → Map<String,dynamic>
  // -----------------------------------------------------------------
  Map<String, dynamic>? _toMap(Object? raw) {
    if (raw == null) return null;
    if (raw is Map) {
      final map = <String, dynamic>{};
      raw.forEach((k, v) {
        final key = k?.toString() ?? '';
        map[key] = _convertValue(v);
      });
      return map;
    }
    return null;
  }

  dynamic _convertValue(Object? value) {
    if (value is Map) {
      final map = <String, dynamic>{};
      value.forEach((k, v) {
        final key = k?.toString() ?? '';
        map[key] = _convertValue(v);
      });
      return map;
    } else if (value is List) {
      return value.map(_convertValue).toList();
    }
    return value;
  }

  // -----------------------------------------------------------------
  @override
  void onInit() {
    super.onInit();
    storage = FirebaseStorage.instance;
    drawingController.setStyle(color: Colors.black);
    initializeUserIdAndFirebase();
    drawingController.addListener(onDrawingChange);

    ever(canDraw, (bool canDrawValue) {
      if (drawingController.isBoardEnable != canDrawValue) {
        drawingController.setBoardEnable(canDrawValue);
        if (kDebugMode) {
          debugPrint('Drawing board ${canDrawValue ? 'enabled' : 'disabled'} at ${DateTime.now()}');
        }
      }
    });
  }

  @override
  void onClose() {
    drawingController.removeListener(onDrawingChange);
    firebaseSubscription?.cancel();
    markUserInactive();
    drawingController.dispose();
    debounceTimer?.cancel();
    super.onClose();
  }

  String sanitizeFirebaseKey(String key) {
    return key.replaceAll(RegExp(r'[.#$/\[\]]'), '_');
  }

  // -----------------------------------------------------------------
  Future<void> initializeUserIdAndFirebase() async {
    await _setUserIdAndName();
    if (kDebugMode) {
      debugPrint('Initialized userId: ${user.value?.id}, userName: ${user.value?.name}');
    }
    await Firebase.initializeApp();
    databaseRef = FirebaseDatabase.instance.ref().child('presentations').child(activity.id);
    await loadPresentationData();
    firstLoading.value = false;

    if (presentationExists.value) {
      await logAccess(markActive: true);
      listenToFirebaseChanges();
      checkDrawingPermission();
    } else {
      if (kDebugMode) {
        debugPrint('Presentation ${activity.id} does not exist. Stopping initialization.');
      }
    }
  }

  Future<void> _setUserIdAndName() async {}

  // -----------------------------------------------------------------
  // Load initial data
  // -----------------------------------------------------------------
  Future<void> loadPresentationData() async {
    try {
      final snapshot = await databaseRef.get();
      if (!snapshot.exists) {
        presentationExists.value = false;
        if (kDebugMode) debugPrint('Presentation ${activity.id} not found in Firebase.');
        return;
      }

      presentationExists.value = true;
      final raw = snapshot.value;
      final data = _toMap(raw);
      if (data == null) {
        errorValue.value = 'Invalid data format: Expected a Map';
        debugPrint('Error: Snapshot value could not be converted to Map');
        presentationExists.value = false;
        return;
      }

      whiteboard.value = Whiteboard.fromMap(activity.id, data);

      adminUserId.value = sanitizeFirebaseKey(whiteboard.value!.adminUserId);
      currentSlideIndex.value = whiteboard.value!.currentSlideIndex;
      userDrawingAccess.value = whiteboard.value!.userDrawingAccess.map(sanitizeFirebaseKey).toList();
      presentationTimestamp.value = whiteboard.value!.timestamp.toIso8601String();

      lastUpdatedBy.value = {
        'userId': sanitizeFirebaseKey(whiteboard.value!.lastUpdatedBy.userId),
        'name': '',
      };

      accessedBy.value = whiteboard.value!.accessedBy.map((ua) {
        return {
          'userId': sanitizeFirebaseKey(ua.userId),
          'name': ua.name,
          'timestamp': ua.timestamp.toIso8601String(),
          'isActive': false,
        };
      }).toList();

      await loadSlide(currentSlideIndex.value);

      if (kDebugMode) {
        debugPrint('Initial load for user ${user.value?.id}: slides ${whiteboard.value!.slides.length}, index ${currentSlideIndex.value}');
      }
    } catch (e) {
      errorValue.value = 'Error loading presentation data: $e';
      debugPrint('Error loading presentation data: $e');
      presentationExists.value = false;
    }
  }

  // -----------------------------------------------------------------
  Future<void> logAccess({bool markActive = false}) async {
    try {
      final now = DateTime.now();
      final entry = {
        'userId': sanitizeFirebaseKey(user.value?.id ?? 'unknown'),
        'name': user.value?.name ?? 'Unknown User',
        'timestamp': now.toIso8601String(),
        'isActive': markActive,
      };

      accessedBy.removeWhere((e) => e['userId'] == user.value?.id);
      accessedBy.add(entry);
      accessedBy.refresh();

      final updated = whiteboard.value!.accessedBy.where((ua) => ua.userId != user.value?.id).toList();
      updated.add(
        UserAccess(
          userId: sanitizeFirebaseKey(user.value?.id ?? 'unknown'),
          name: user.value?.name ?? 'Unknown User',
          timestamp: now,
        ),
      );
      whiteboard.value = whiteboard.value!.copyWith(accessedBy: updated);

      await databaseRef
          .child('accessedBy')
          .set(
            accessedBy
                .map(
                  (e) => {
                    'userId': sanitizeFirebaseKey(e['userId']?.toString() ?? 'unknown'),
                    'name': e['name']?.toString() ?? 'Unknown User',
                    'timestamp': e['timestamp']?.toString() ?? now.toIso8601String(),
                    'isActive': e['isActive'] is bool ? e['isActive'] : false,
                  },
                )
                .toList(),
          );

      if (kDebugMode) {
        debugPrint('Access logged – active: $markActive, total users: ${accessedBy.length}');
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Error logging access: $e');
    }
  }

  void markUserInactive() async {
    final idx = accessedBy.indexWhere((e) => e['userId'] == user.value?.id);
    if (idx == -1) return;

    accessedBy[idx]['isActive'] = false;
    accessedBy[idx]['timestamp'] = DateTime.now().toIso8601String();
    accessedBy.refresh();

    final updated = whiteboard.value!.accessedBy.map((ua) {
      if (ua.userId == user.value?.id) {
        return UserAccess(userId: ua.userId, name: ua.name, timestamp: DateTime.now());
      }
      return ua;
    }).toList();
    whiteboard.value = whiteboard.value!.copyWith(accessedBy: updated);

    await databaseRef
        .child('accessedBy')
        .set(
          accessedBy
              .map(
                (e) => {
                  'userId': sanitizeFirebaseKey(e['userId']?.toString() ?? 'unknown'),
                  'name': e['name']?.toString() ?? 'Unknown User',
                  'timestamp': e['timestamp']?.toString() ?? '',
                  'isActive': e['isActive'] is bool ? e['isActive'] : false,
                },
              )
              .toList(),
        );

    if (kDebugMode) debugPrint('Marked ${user.value?.name} as inactive');
  }

  // -----------------------------------------------------------------
  // Load slide with real array
  // -----------------------------------------------------------------
  Future<void> loadSlide(int index) async {
    if (whiteboard.value == null || index < 0 || index >= whiteboard.value!.slides.length) {
      if (kDebugMode) debugPrint('Invalid slide index $index');
      return;
    }

    drawingController.clear();
    final slide = whiteboard.value!.slides[index];
    final List<Map<String, dynamic>>? jsonList = slide.drawingData;

    if (jsonList != null && jsonList.isNotEmpty) {
      try {
        final List<PaintContent> contents = await convertJsonToContents(jsonList);
        drawingController.addContents(contents);
      } catch (e) {
        if (kDebugMode) debugPrint('Error decoding JSON for slide $index: $e');
      }
    }

    currentBackgroundUrl.value = slide.backgroundUrl ?? '';
    currentSlideIndex.value = index;

    if (kDebugMode) {
      debugPrint('Loaded slide $index: ${jsonList?.length ?? 0} items');
    }
  }

  // -----------------------------------------------------------------
  // RESTORED: Convert Firebase JSON → PaintContent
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
            if (kDebugMode) debugPrint('Unknown paint content type: $type');
        }

        if (content != null) {
          contents.add(content);
        }
      } catch (e) {
        if (kDebugMode) debugPrint('Error parsing content: $e');
      }
    }

    return contents;
  }

  // -----------------------------------------------------------------
  // SAVE TO FIREBASE – WITH NULL SAFETY & NO DUPLICATES
  // -----------------------------------------------------------------
  Future<void> saveToFirebase() async {
    if (!canDraw.value || whiteboard.value == null) return;

    isSaving.value = true;
    isLocalChange.value = true;
    isDrawing.value = false;

    try {
      final List<Map<String, dynamic>> rawContents = drawingController.getJsonList();
      final List<Map<String, dynamic>> reducedContents = [];

      if (rawContents.isNotEmpty) {
        for (final content in rawContents) {
          final map = Map<String, dynamic>.from(content);

          // if (map['type'] == 'SmoothLine' || map['type'] == 'SimpleLine') {
          //   final pointsJson = map['points'] as List<dynamic>;
          //   final originalPoints = pointsJson.map((p) => Offset(p['dx'] as double, p['dy'] as double)).toList();
          //
          //   double tolerance = 1.2;
          //   if (originalPoints.length > 200)
          //     tolerance = 1.3;
          //   else if (originalPoints.length > 100)
          //     tolerance = 1.4;
          //
          //   final reducedPoints = PointReduction.reducePoints(originalPoints, tolerance);
          //   map['points'] = reducedPoints.map((p) => {'dx': p.dx, 'dy': p.dy}).toList();
          // }

          reducedContents.add(map);
        }
      }

      final updatedSlides = List<Slide>.from(whiteboard.value!.slides);
      updatedSlides[currentSlideIndex.value] = updatedSlides[currentSlideIndex.value].copyWith(drawingData: reducedContents);

      final now = DateTime.now();
      final updatedWb = whiteboard.value!.copyWith(
        slides: updatedSlides,
        currentSlideIndex: currentSlideIndex.value,
        timestamp: now,
        lastUpdatedBy: LastUpdatedBy(userId: sanitizeFirebaseKey(user.value?.id ?? '')),
      );
      whiteboard.value = updatedWb;

      final updateMap = {
        'slides': updatedSlides.map((s) => s.toMap()).toList(),
        'currentSlideIndex': currentSlideIndex.value,
        'timestamp': now.toIso8601String(),
        'lastUpdatedBy': {
          'userId': sanitizeFirebaseKey(user.value?.id ?? ''),
          'name': user.value?.name ?? '',
        },
      };

      await databaseRef.update(updateMap);
      if (kDebugMode) {
        debugPrint('Saved slide ${currentSlideIndex.value}: ${reducedContents.length} items');
      }
    } catch (e) {
      debugPrint('Save error: $e');
    } finally {
      isSaving.value = false;
    }
  }

  // -----------------------------------------------------------------
  // Clear only drawing data
  // -----------------------------------------------------------------
  Future<void> clearCurrentSlideDrawing() async {
    if (!canDraw.value || whiteboard.value == null) return;

    drawingController.clear();

    final updatedSlides = List<Slide>.from(whiteboard.value!.slides);
    updatedSlides[currentSlideIndex.value] = updatedSlides[currentSlideIndex.value].copyWith(
      drawingData: <Map<String, dynamic>>[],
    );

    final now = DateTime.now();
    final updatedWb = whiteboard.value!.copyWith(
      slides: updatedSlides,
      timestamp: now,
      lastUpdatedBy: LastUpdatedBy(userId: sanitizeFirebaseKey(user.value?.id ?? '')),
    );
    whiteboard.value = updatedWb;

    isLocalChange.value = true;
    await databaseRef.update({
      'slides': updatedSlides.map((s) => s.toMap()).toList(),
      'timestamp': now.toIso8601String(),
      'lastUpdatedBy': {
        'userId': sanitizeFirebaseKey(user.value?.id ?? ''),
        'name': user.value?.name ?? '',
      },
    });

    if (kDebugMode) debugPrint('Cleared drawing data of slide $currentSlideIndex');
  }

  // -----------------------------------------------------------------
  void addNewSlide() {
    if (!canDraw.value || whiteboard.value == null) return;

    final newSlide = Slide(drawingData: <Map<String, dynamic>>[], backgroundUrl: '');
    final updated = List<Slide>.from(whiteboard.value!.slides)..add(newSlide);
    whiteboard.value = whiteboard.value!.copyWith(slides: updated);
    currentSlideIndex.value = updated.length - 1;
    drawingController.clear();
    saveToFirebase();
  }

  void deleteSlide(int index) {
    if (!canDraw.value || whiteboard.value == null || whiteboard.value!.slides.length <= 1) return;
    if (index < 0 || index >= whiteboard.value!.slides.length) return;

    isLocalChange.value = true;

    if (canDraw.value) {
      final List<Map<String, dynamic>> currentData = drawingController.getJsonList();
      final slides = List<Slide>.from(whiteboard.value!.slides);
      slides[currentSlideIndex.value] = slides[currentSlideIndex.value].copyWith(drawingData: currentData);
      whiteboard.value = whiteboard.value!.copyWith(slides: slides);
    }

    final updated = List<Slide>.from(whiteboard.value!.slides)..removeAt(index);
    whiteboard.value = whiteboard.value!.copyWith(slides: updated);

    if (currentSlideIndex.value > index) {
      currentSlideIndex.value--;
    } else if (currentSlideIndex.value >= updated.length) {
      currentSlideIndex.value = updated.length - 1;
    }

    loadSlide(currentSlideIndex.value);
    saveToFirebase();
    if (kDebugMode) debugPrint('Deleted slide $index');
  }

  // -----------------------------------------------------------------
  // FIXED: Save current slide BEFORE switching
  // -----------------------------------------------------------------
  void updateSlideIndex(int newIndex) {
    if (whiteboard.value == null || newIndex < 0 || newIndex >= whiteboard.value!.slides.length) return;

    isLocalChange.value = true;

    if (canDraw.value) {
      final List<Map<String, dynamic>> currentData = drawingController.getJsonList();
      final slides = List<Slide>.from(whiteboard.value!.slides);
      slides[currentSlideIndex.value] = slides[currentSlideIndex.value].copyWith(drawingData: currentData);
      whiteboard.value = whiteboard.value!.copyWith(slides: slides);
    }

    databaseRef.update({
      'currentSlideIndex': newIndex,
      'slides': whiteboard.value!.slides.map((s) => s.toMap()).toList(),
      'timestamp': DateTime.now().toIso8601String(),
      'lastUpdatedBy': {
        'userId': sanitizeFirebaseKey(user.value?.id ?? ''),
        'name': user.value?.name ?? '',
      },
    });

    currentSlideIndex.value = newIndex;
    loadSlide(newIndex);
  }

  // -----------------------------------------------------------------
  Future<void> addDraggableImage(BuildContext context) async {
    if (!canDraw.value || isSaving.value || whiteboard.value == null) return;
    isAddingImage.value = true;

    try {
      final XFile? file = await StorageService.getImage(
        source: ImageSource.gallery,
        context: context,
        disableCrop: false,
      );
      if (file == null) {
        isAddingImage.value = false;
        return;
      }

      final fileName = 'presentations/${activity.id}/img_${currentSlideIndex.value}_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final task = await StorageService.uploadFile(
        path: fileName,
        file: file,
        contentType: 'image/jpeg',
      );
      if (task == null) {
        isAddingImage.value = false;
        return;
      }

      final url = await FirebaseStorage.instance.ref(fileName).getDownloadURL();
      final uiImg = await getImage(url);
      final imgContent = ImageContent(uiImg, imageUrl: url);
      drawingController.setPaintContent(imgContent);

      debounceSave();
    } catch (e) {
      debugPrint('Draggable image upload error: $e');
    } finally {
      isAddingImage.value = false;
    }
  }

  // -----------------------------------------------------------------
  Future<void> setSlideBackground(BuildContext context) async {
    if (!isAdmin || isSaving.value || whiteboard.value == null) return;
    isAddingImage.value = true;

    try {
      final XFile? file = await StorageService.getImage(
        source: ImageSource.gallery,
        context: context,
        disableCrop: false,
      );
      if (file == null) {
        isAddingImage.value = false;
        return;
      }

      final fileName = 'presentations/${activity.id}/bg_${currentSlideIndex.value}_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final task = await StorageService.uploadFile(
        path: fileName,
        file: file,
        contentType: 'image/jpeg',
      );
      if (task == null) {
        isAddingImage.value = false;
        return;
      }

      final url = await FirebaseStorage.instance.ref(fileName).getDownloadURL();

      final updatedSlides = List<Slide>.from(whiteboard.value!.slides);
      updatedSlides[currentSlideIndex.value] = updatedSlides[currentSlideIndex.value].copyWith(backgroundUrl: url);

      final now = DateTime.now();
      final updatedWb = whiteboard.value!.copyWith(
        slides: updatedSlides,
        timestamp: now,
        lastUpdatedBy: LastUpdatedBy(userId: sanitizeFirebaseKey(user.value?.id ?? '')),
      );
      whiteboard.value = updatedWb;

      isLocalChange.value = true;
      await databaseRef.update({
        'slides': updatedSlides.map((s) => s.toMap()).toList(),
        'timestamp': now.toIso8601String(),
        'lastUpdatedBy': {
          'userId': sanitizeFirebaseKey(user.value?.id ?? ''),
          'name': user.value?.name ?? '',
        },
      });

      await loadSlide(currentSlideIndex.value);
      if (kDebugMode) debugPrint('Background set: $url');
    } catch (e) {
      debugPrint('Background upload error: $e');
    } finally {
      isAddingImage.value = false;
    }
  }

  // -----------------------------------------------------------------
  Future<void> removeSlideBackground() async {
    if (!isAdmin || whiteboard.value == null) return;

    final updatedSlides = List<Slide>.from(whiteboard.value!.slides);
    updatedSlides[currentSlideIndex.value] = updatedSlides[currentSlideIndex.value].copyWith(backgroundUrl: "");

    final now = DateTime.now();
    final updatedWb = whiteboard.value!.copyWith(
      slides: updatedSlides,
      timestamp: now,
      lastUpdatedBy: LastUpdatedBy(userId: sanitizeFirebaseKey(user.value?.id ?? '')),
    );
    whiteboard.value = updatedWb;
    currentBackgroundUrl.value = '';

    isLocalChange.value = true;
    await databaseRef.update({
      'slides': updatedSlides.map((s) => s.toMap()).toList(),
      'timestamp': now.toIso8601String(),
      'lastUpdatedBy': {
        'userId': sanitizeFirebaseKey(user.value?.id ?? ''),
        'name': user.value?.name ?? '',
      },
    });

    await loadSlide(currentSlideIndex.value);
    if (kDebugMode) debugPrint('Background removed');
  }

  // -----------------------------------------------------------------
  Future<ui.Image> getImage(String path) async {
    final c = Completer<ImageInfo>();
    final img = NetworkImage(path);
    img
        .resolve(const ImageConfiguration())
        .addListener(
          ImageStreamListener((info, _) => c.complete(info)),
        );
    final info = await c.future;
    return info.image;
  }

  // -----------------------------------------------------------------
  void debounceSave() {
    debounceTimer?.cancel();
    debounceTimer = Timer(const Duration(milliseconds: 800), () {
      saveToFirebase();
    });
  }

  void onDrawingChange() {
    print('history change');
    if (canDraw.value && !isSaving.value) {
      print('saving to Firebase');
      debounceSave();
    }
  }

  // -----------------------------------------------------------------
  // void listenToFirebaseChanges() {
  //   firebaseSubscription = databaseRef.onValue.listen((event) {
  //     if (isLocalChange.value) {
  //       isLocalChange.value = false;
  //       return;
  //     }
  //
  //     final data = _toMap(event.snapshot.value);
  //     if (data == null) return;
  //
  //     final newWhiteboard = Whiteboard.fromMap(activity.id, data);
  //     if (whiteboard.value == null) {
  //       whiteboard.value = newWhiteboard;
  //       loadSlide(currentSlideIndex.value);
  //       return;
  //     }
  //
  //     if (newWhiteboard.currentSlideIndex != currentSlideIndex.value || newWhiteboard.slides[currentSlideIndex.value].drawingData?.length != whiteboard.value!.slides[currentSlideIndex.value].drawingData?.length) {
  //       whiteboard.value = newWhiteboard;
  //       loadSlide(newWhiteboard.currentSlideIndex);
  //     } else {
  //       whiteboard.value = newWhiteboard;
  //     }
  //   });
  // }

  void listenToFirebaseChanges() {
    firebaseSubscription = databaseRef.onValue.listen((event) {
      if (isLocalChange.value) {
        isLocalChange.value = false;
        return;
      }

      final data = _toMap(event.snapshot.value);
      if (data == null) return;

      final newWhiteboard = Whiteboard.fromMap(activity.id, data);

      // Always update the model
      final oldSlide = whiteboard.value?.slides[safeIndex(currentSlideIndex.value, newWhiteboard.slides.length)];
      final newSlide = newWhiteboard.slides[safeIndex(newWhiteboard.currentSlideIndex, newWhiteboard.slides.length)];

      // Check if CURRENT slide changed in any way
      final bool slideIndexChanged = newWhiteboard.currentSlideIndex != currentSlideIndex.value;
      final bool currentSlideChanged = slideIndexChanged || oldSlide?.backgroundUrl != newSlide.backgroundUrl || !listEquals(oldSlide?.drawingData, newSlide.drawingData);

      if (slideIndexChanged) {
        currentSlideIndex.value = newWhiteboard.currentSlideIndex;
      }

      if (currentSlideChanged) {
        whiteboard.value = newWhiteboard;
        loadSlide(currentSlideIndex.value);
      } else {
        // Only update model if no visual change
        whiteboard.value = newWhiteboard;
      }
    });
  }

  void checkDrawingPermission() {
    canDraw.value = isAdmin || userDrawingAccess.contains(sanitizeFirebaseKey(user.value?.id ?? ''));
  }

  Future<void> grantDrawingAccess(String userId) async {
    final sanitized = sanitizeFirebaseKey(userId);
    if (!userDrawingAccess.contains(sanitized)) {
      userDrawingAccess.add(sanitized);
      isLocalChange.value = true;
      await databaseRef.child('userDrawingAccess').set(userDrawingAccess.toList());
    }
  }

  Future<void> revokeDrawingAccess(String userId) async {
    final sanitized = sanitizeFirebaseKey(userId);
    userDrawingAccess.remove(sanitized);
    isLocalChange.value = true;
    await databaseRef.child('userDrawingAccess').set(userDrawingAccess.toList());
  }

  int safeIndex(int index, int length) {
    if (index < 0) return 0;
    if (index >= length) return length - 1;
    return index;
  }
}
