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
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/package/drawing_board/flutter_drawing_board.dart';
import 'package:skulhub/package/drawing_board/paint_contents.dart';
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
  RxList<Map<String, dynamic>> slides = <Map<String, dynamic>>[].obs;
  RxBool canDraw = false.obs;
  RxString presentationTimestamp = ''.obs;
  Rx<Map<String, String>?> lastUpdatedBy = Rx<Map<String, String>?>(null);
  RxList<Map<String, dynamic>> accessedBy = <Map<String, dynamic>>[].obs;
  final ImagePicker picker = ImagePicker();
  RxBool presentationExists = false.obs;
  RxBool firstLoading = true.obs;
  final errorValue = RxString('');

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

  Future<void> _setUserIdAndName() async {
    // No need to set userId and userName separately as they are accessed via user.value
  }

  Future<void> loadPresentationData() async {
    try {
      final snapshot = await databaseRef.get();
      if (!snapshot.exists) {
        presentationExists.value = false;
        if (kDebugMode) {
          debugPrint('Presentation ${activity.id} not found in Firebase.');
        }
        return;
      }

      presentationExists.value = true;
      final data = snapshot.value;
      if (data is! Map) {
        errorValue.value = 'Invalid data format: Expected a Map';
        debugPrint('Error: Snapshot value is not a Map');
        presentationExists.value = false;
        return;
      }

      adminUserId.value = sanitizeFirebaseKey(data['adminUserId']?.toString() ?? user.value?.id ?? 'unknown');
      adminName.value = data['adminName']?.toString() ?? user.value?.name ?? 'Unknown User';
      currentSlideIndex.value = int.tryParse(data['currentSlideIndex']?.toString() ?? '0') ?? 0;
      userDrawingAccess.value = (data['userDrawingAccess'] is List) ? (data['userDrawingAccess'] as List).map((e) => e.toString()).toList() : [];
      presentationTimestamp.value = data['timestamp']?.toString() ?? '';
      lastUpdatedBy.value = (data['lastUpdatedBy'] is Map)
          ? {
              'userId': sanitizeFirebaseKey(data['lastUpdatedBy']['userId']?.toString() ?? ''),
              'name': data['lastUpdatedBy']['name']?.toString() ?? '',
            }
          : null;

      accessedBy.value = (data['accessedBy'] is List)
          ? (data['accessedBy'] as List).map((entry) {
              if (entry is Map) {
                return {
                  'userId': sanitizeFirebaseKey(entry['userId']?.toString() ?? 'unknown'),
                  'name': entry['name']?.toString() ?? 'Unknown User',
                  'timestamp': entry['timestamp']?.toString() ?? '',
                  'isActive': entry['isActive'] is bool ? entry['isActive'] : false,
                };
              }
              return {
                'userId': 'unknown',
                'name': 'Unknown User',
                'timestamp': '',
                'isActive': false,
              };
            }).toList()
          : [];

      final slidesData = data['slides'];
      if (slidesData is List && slidesData.isNotEmpty) {
        slides.value = slidesData.map((e) {
          if (e is Map) {
            return {'drawingJson': e['drawingJson']};
          }
          return {'drawingJson': null};
        }).toList();
      } else {
        slides.value = [
          {'drawingJson': null},
        ];
        if (user.value?.id == adminUserId.value) await saveToFirebase();
      }

      await loadSlide(currentSlideIndex.value);
      if (kDebugMode) {
        debugPrint('Initial load for user ${user.value?.id}: slides length ${slides.length}, index ${currentSlideIndex.value}');
      }
    } catch (e) {
      errorValue.value = 'Error loading presentation data: $e';
      debugPrint('Error loading presentation data: $e');
      presentationExists.value = false;
    }
  }

  Future<void> logAccess({bool markActive = false}) async {
    try {
      final currentTime = DateTime.now().toIso8601String();
      final accessEntry = {'userId': sanitizeFirebaseKey(user.value?.id ?? 'unknown'), 'name': user.value?.name ?? 'Unknown User', 'timestamp': currentTime, 'isActive': markActive};

      accessedBy.removeWhere((entry) => entry['userId'] == user.value?.id);
      accessedBy.add(accessEntry);
      accessedBy.refresh();

      await databaseRef
          .child('accessedBy')
          .set(
            accessedBy
                .map(
                  (e) => {
                    'userId': sanitizeFirebaseKey(e['userId']?.toString() ?? 'unknown'),
                    'name': e['name']?.toString() ?? 'Unknown User',
                    'timestamp': e['timestamp']?.toString() ?? currentTime,
                    'isActive': e['isActive'] is bool ? e['isActive'] : false,
                  },
                )
                .toList(),
          );

      if (kDebugMode) {
        debugPrint('Access logged for ${user.value?.name} (${user.value?.id}), active: $markActive, accessedBy: ${accessedBy.length} users');
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('Error logging access for ${user.value?.name} (${user.value?.id}): $e');
      }
    }
  }

  void markUserInactive() async {
    final existingIndex = accessedBy.indexWhere((entry) => entry['userId'] == user.value?.id);
    if (existingIndex != -1) {
      accessedBy[existingIndex]['isActive'] = false;
      accessedBy[existingIndex]['timestamp'] = DateTime.now().toIso8601String();
      accessedBy.refresh();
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
      if (kDebugMode) {
        debugPrint('Marked ${user.value?.name} (${user.value?.id}) as inactive');
      }
    }
  }

  Future<void> loadSlide(int index) async {
    if (index >= slides.length || index < 0) {
      if (kDebugMode) {
        debugPrint('Invalid slide index $index for user ${user.value?.id}, slides length: ${slides.length}');
      }
      return;
    }
    drawingController.clear();
    final slide = slides[index];
    if (slide['drawingJson'] != null) {
      try {
        final jsonData = slide['drawingJson'];
        if (jsonData is String && jsonData.isNotEmpty) {
          final List<dynamic> jsonList = jsonDecode(jsonData);
          final List<PaintContent> contents = await convertJsonToContents(jsonList);
          drawingController.addContents(contents);
        } else {
          if (kDebugMode) {
            debugPrint('Slide $index for user ${user.value?.id} has invalid or empty drawingJson');
          }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error decoding JSON for slide $index: $e');
        }
      }
    } else {
      if (kDebugMode) {
        debugPrint('Slide $index for user ${user.value?.id} is empty');
      }
    }
    currentSlideIndex.value = index;
  }

  void listenToFirebaseChanges() {
    firebaseSubscription = databaseRef.onValue.listen(
      (event) async {
        if (event.snapshot.exists && !isLocalChange.value) {
          final data = event.snapshot.value;
          if (data is! Map) {
            debugPrint('Error: Firebase snapshot value is not a Map');
            return;
          }

          adminUserId.value = sanitizeFirebaseKey(data['adminUserId']?.toString() ?? user.value?.id ?? 'unknown');
          adminName.value = data['adminName']?.toString() ?? user.value?.name ?? 'Unknown User';
          currentSlideIndex.value = int.tryParse(data['currentSlideIndex']?.toString() ?? '0') ?? 0;
          userDrawingAccess.value = (data['userDrawingAccess'] is List) ? (data['userDrawingAccess'] as List).map((e) => e.toString()).toList() : [];
          presentationTimestamp.value = data['timestamp']?.toString() ?? '';
          lastUpdatedBy.value = (data['lastUpdatedBy'] is Map)
              ? {
                  'userId': sanitizeFirebaseKey(data['lastUpdatedBy']['userId']?.toString() ?? ''),
                  'name': data['lastUpdatedBy']['name']?.toString() ?? '',
                }
              : null;

          accessedBy.value = (data['accessedBy'] is List)
              ? (data['accessedBy'] as List).map((entry) {
                  if (entry is Map) {
                    return {
                      'userId': sanitizeFirebaseKey(entry['userId']?.toString() ?? 'unknown'),
                      'name': entry['name']?.toString() ?? 'Unknown User',
                      'timestamp': entry['timestamp']?.toString() ?? '',
                      'isActive': entry['isActive'] is bool ? entry['isActive'] : false,
                    };
                  }
                  return {
                    'userId': 'unknown',
                    'name': 'Unknown User',
                    'timestamp': '',
                    'isActive': false,
                  };
                }).toList()
              : [];

          final slidesData = data['slides'];
          if (slidesData is List && slidesData.isNotEmpty) {
            slides.value = slidesData.map((e) {
              if (e is Map) {
                return {'drawingJson': e['drawingJson']};
              }
              return {'drawingJson': null};
            }).toList();
            await loadSlide(currentSlideIndex.value);
          } else {
            slides.value = [
              {'drawingJson': null},
            ];
          }

          checkDrawingPermission();
          if (kDebugMode) {
            debugPrint('Firebase update: User ${user.value?.id} loaded slide ${currentSlideIndex.value}, slides length: ${slides.length}');
          }
        }
        isLocalChange.value = false;
      },
      onError: (error) {
        debugPrint('Error listening to Firebase changes: $error');
      },
    );
  }

  void checkDrawingPermission() {
    canDraw.value = userDrawingAccess.isEmpty ? user.value?.id == adminUserId.value : userDrawingAccess.contains(user.value?.id ?? '');
    if (kDebugMode) {
      debugPrint('Drawing permission checked: canDraw = ${canDraw.value} for user ${user.value?.id}');
    }
  }

  Future<void> grantDrawingAccess(String targetUserId) async {
    if ((user.value?.id != adminUserId.value && user.value?.role != 'admin') || userDrawingAccess.contains(targetUserId)) return;

    await databaseRef.update({
      'userDrawingAccess': [sanitizeFirebaseKey(targetUserId)],
      'timestamp': DateTime.now().toIso8601String(),
      'lastUpdatedBy': {
        'userId': sanitizeFirebaseKey(user.value?.id ?? ''),
        'name': user.value?.name ?? '',
      },
    });
    if (kDebugMode) {
      debugPrint('Granted drawing access to $targetUserId by Admin');
    }
  }

  Future<void> revokeDrawingAccess(String targetUserId) async {
    if ((user.value?.id != adminUserId.value && user.value?.role != 'admin') || !userDrawingAccess.contains(targetUserId)) return;

    await databaseRef.update({
      'userDrawingAccess': [],
      'timestamp': DateTime.now().toIso8601String(),
      'lastUpdatedBy': {
        'userId': sanitizeFirebaseKey(user.value?.id ?? ''),
        'name': user.value?.name ?? '',
      },
    });
    if (kDebugMode) {
      debugPrint('Revoked drawing access from $targetUserId by Admin');
    }
  }

  Future<List<PaintContent>> convertJsonToContents(List<dynamic> jsonList) async {
    final List<PaintContent> contents = [];
    for (final json in jsonList) {
      if (json is! Map) {
        if (kDebugMode) {
          debugPrint('Invalid JSON entry: Expected a Map, got ${json.runtimeType}');
        }
        continue;
      }

      // Convert Map<dynamic, dynamic> to Map<String, dynamic>
      final Map<String, dynamic> jsonMap = json.map((key, value) => MapEntry(key.toString(), value));

      final type = jsonMap['type']?.toString();
      if (type == null) {
        if (kDebugMode) {
          debugPrint('Missing type in JSON entry');
        }
        continue;
      }

      try {
        switch (type) {
          case 'StraightLine':
            contents.add(StraightLine.fromJson(jsonMap));
            break;
          case 'SimpleLine':
            contents.add(SimpleLine.fromJson(jsonMap));
            break;
          case 'SmoothLine':
            contents.add(SmoothLine.fromJson(jsonMap));
            break;
          case 'Eraser':
            contents.add(Eraser.fromJson(jsonMap));
            break;
          case 'Triangle':
            contents.add(Triangle.fromJson(jsonMap));
            break;
          case 'Rectangle':
            contents.add(Rectangle.fromJson(jsonMap));
            break;
          case 'Circle':
            contents.add(Circle.fromJson(jsonMap));
            break;
          case 'ImageContent':
            final imageContent = ImageContent.fromJson(jsonMap);
            final image = await getImage(imageContent.imageUrl);
            contents.add(
              ImageContent.data(
                startPoint: imageContent.startPoint,
                size: imageContent.size,
                image: image,
                imageUrl: imageContent.imageUrl,
                paint: imageContent.paint,
              ),
            );
            break;
          case 'TextContent':
            contents.add(TextContent.fromJson(jsonMap));
            break;
          default:
            if (kDebugMode) {
              debugPrint('Unknown content type: $type');
            }
        }
      } catch (e) {
        if (kDebugMode) {
          debugPrint('Error processing JSON entry of type $type: $e');
        }
      }
    }
    return contents;
  }

  void onDrawingChange() {
    isDrawing.value = drawingController.getJsonList().isNotEmpty && !isSaving.value && !isAddingImage.value;
    if (canDraw.value) debounceSave();
  }

  void debounceSave() {
    debounceTimer?.cancel();
    debounceTimer = Timer(const Duration(milliseconds: 50), saveToFirebase);
  }

  Future<void> saveToFirebase() async {
    if (!canDraw.value) return;

    isSaving.value = true;
    isLocalChange.value = true;
    isDrawing.value = false;

    try {
      final jsonData = jsonEncode(drawingController.getJsonList());
      slides[currentSlideIndex.value]['drawingJson'] = jsonData;
      slides.refresh();
      presentationTimestamp.value = DateTime.now().toIso8601String();
      lastUpdatedBy.value = {
        'userId': sanitizeFirebaseKey(user.value?.id ?? ''),
        'name': user.value?.name ?? '',
      };

      final updateData = {
        'adminUserId': sanitizeFirebaseKey(adminUserId.value ?? ''),
        'adminName': adminName.value ?? '',
        'currentSlideIndex': currentSlideIndex.value,
        'userDrawingAccess': userDrawingAccess.map((id) => sanitizeFirebaseKey(id)).toList(),
        'timestamp': presentationTimestamp.value,
        'lastUpdatedBy': {
          'userId': sanitizeFirebaseKey(lastUpdatedBy.value?['userId'] ?? ''),
          'name': lastUpdatedBy.value?['name'] ?? '',
        },
        'accessedBy': accessedBy
            .map(
              (e) => {
                'userId': sanitizeFirebaseKey(e['userId']?.toString() ?? 'unknown'),
                'name': e['name']?.toString() ?? 'Unknown User',
                'timestamp': e['timestamp']?.toString() ?? '',
                'isActive': e['isActive'] is bool ? e['isActive'] : false,
              },
            )
            .toList(),
        'slides': slides.map((slide) => {'drawingJson': slide['drawingJson']}).toList(),
      };

      void validateKeys(Map<String, dynamic> map, String path) {
        for (var entry in map.entries) {
          if (entry.key.contains(RegExp(r'[.#$/\[\]]'))) {
            throw Exception('Invalid key found: ${entry.key} at $path');
          }
          if (entry.value is Map) {
            validateKeys(entry.value as Map<String, dynamic>, '$path/${entry.key}');
          } else if (entry.value is List) {
            for (var i = 0; i < (entry.value as List).length; i++) {
              if ((entry.value as List)[i] is Map) {
                validateKeys((entry.value as List)[i] as Map<String, dynamic>, '$path/${entry.key}[$i]');
              }
            }
          }
        }
      }

      validateKeys(updateData, 'root');

      await databaseRef.update(updateData);
      if (kDebugMode) {
        debugPrint('Saved to Firebase successfully');
      }
    } catch (e) {
      debugPrint('Error saving presentation: $e');
    } finally {
      isSaving.value = false;
    }
  }

  void addNewSlide() {
    if (!canDraw.value || isSaving.value || isDrawing.value || isAddingImage.value) return;
    slides.add({'drawingJson': null});
    slides.refresh();
    currentSlideIndex.value = slides.length - 1;
    drawingController.clear();
    saveToFirebase();
  }

  void deleteSlide(int index) {
    if (!canDraw.value || isSaving.value || isDrawing.value || isAddingImage.value || slides.length <= 1) return;
    if (index < 0 || index >= slides.length) return;

    isLocalChange.value = true;

    if (index != currentSlideIndex.value && drawingController.getJsonList().isNotEmpty) {
      slides[currentSlideIndex.value]['drawingJson'] = jsonEncode(drawingController.getJsonList());
    }

    slides.removeAt(index);
    slides.refresh();

    if (currentSlideIndex.value > index) {
      currentSlideIndex.value--;
    } else if (currentSlideIndex.value >= slides.length) {
      currentSlideIndex.value = slides.length - 1;
    }

    loadSlide(currentSlideIndex.value);
    saveToFirebase();

    if (kDebugMode) {
      debugPrint('Slide $index deleted. New currentSlideIndex: ${currentSlideIndex.value}');
    }
  }

  void updateSlideIndex(int newIndex) {
    if (newIndex < 0 || newIndex >= slides.length || isSaving.value || isDrawing.value || isAddingImage.value) return;

    if (canDraw.value && drawingController.getJsonList().isNotEmpty) {
      slides[currentSlideIndex.value]['drawingJson'] = jsonEncode(drawingController.getJsonList());
      slides.refresh();
      databaseRef.update({
        'currentSlideIndex': newIndex,
        'timestamp': DateTime.now().toIso8601String(),
        'lastUpdatedBy': {
          'userId': sanitizeFirebaseKey(user.value?.id ?? ''),
          'name': user.value?.name ?? '',
        },
      });
    }

    currentSlideIndex.value = newIndex;
    loadSlide(newIndex);
  }

  Future<void> pickCropAndUploadImage(BuildContext context) async {
    if (!canDraw.value || isSaving.value) return;
    isAddingImage.value = true;

    try {
      final XFile? image = await StorageService.getImage(
        source: ImageSource.gallery,
        context: context,
        disableCrop: false,
      );

      if (image == null) {
        isAddingImage.value = false;
        return;
      }

      final String fileName = 'presentations/${activity.id}/slide_${currentSlideIndex.value}_${DateTime.now().millisecondsSinceEpoch}.jpg';

      final TaskSnapshot? uploadTask = await StorageService.uploadFile(
        path: fileName,
        file: image,
        contentType: 'image/jpeg',
      );

      if (uploadTask == null) {
        isAddingImage.value = false;
        return;
      }

      final String downloadUrl = await FirebaseStorage.instance.ref(fileName).getDownloadURL();

      final ui.Image uiImage = await getImage(downloadUrl);
      final imageContent = ImageContent(uiImage, imageUrl: downloadUrl);
      drawingController.setPaintContent(imageContent);

      if (kDebugMode) {
        debugPrint('Image uploaded to Firebase Storage: $downloadUrl');
        debugPrint('Image added to drawing board');
      }

      debounceSave();
    } catch (e) {
      print(e);
    } finally {
      isAddingImage.value = false;
    }
  }

  Future<ui.Image> getImage(String path) async {
    final Completer<ImageInfo> completer = Completer<ImageInfo>();
    final NetworkImage img = NetworkImage(path);
    img
        .resolve(ImageConfiguration.empty)
        .addListener(
          ImageStreamListener((ImageInfo info, _) {
            completer.complete(info);
          }),
        );
    final ImageInfo imageInfo = await completer.future;
    return imageInfo.image;
  }
}
