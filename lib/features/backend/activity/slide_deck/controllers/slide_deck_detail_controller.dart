import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/slide_deck_theme.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';

class SlideDeckDetailController extends GetxController {
  final Activity activity;

  SlideDeckDetailController({required this.activity});

  final UserController userController = Get.find<UserController>();
  final Rxn<Activity> activityRx = Rxn<Activity>();
  final FirestoreReferences _firestoreRef = FirestoreReferences.instance;
  final author = Rxn<UserModel>();
  final themes = RxList<SlideDeckTheme>();
  final RxBool isLoading = false.obs;
  final RxBool firstLoading = true.obs;
  final RxInt currentSlideIndex = 0.obs;
  final isFullscreen = RxBool(false);

  @override
  void onReady() {
    super.onReady();
    debugPrint('load slide deck ${activity.id}');
    if (activity.id.isNotEmpty) {
      loadDetails();
      _getSlideThemes();
    }
  }

  Future<void> _getSlideThemes() async {
    try {
      QuerySnapshot querySnapshot = await _firestoreRef.slideDeckRef.get();
      themes.value = querySnapshot.docs.map<SlideDeckTheme>((document) {
        return SlideDeckTheme.fromFirestore(document);
      }).toList();
    } catch (e) {
      debugPrint('Error loading slide themes: $e');
    }
  }

  Future<void> loadDetails() async {
    isLoading.value = true;
    try {
      debugPrint('load activity id ${activity.id}');
      if (activity.type != ActivityType.slideDeck) {
        debugPrint('Invalid activity type: ${activity.type}');
        return;
      }
      activityRx.value = activity;
      author.value = await UserService.getUserById(activity.userId);
    } catch (e) {
      debugPrint('Error loading activity details: $e');
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }
}
