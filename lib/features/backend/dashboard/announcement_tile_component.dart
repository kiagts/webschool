import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/noticeboard/noticeboard_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'dashboard_utils.dart';

// AnnouncementTilePage Widget
class AnnouncementTilePage extends StatefulWidget {
  const AnnouncementTilePage({
    super.key,
  });

  @override
  State<AnnouncementTilePage> createState() => _AnnouncementTilePageState();
}

class _AnnouncementTilePageState extends State<AnnouncementTilePage> {
  late AnnouncementTileController controller;

  @override
  void initState() {
    // TODO: implement initState
    super.initState();
    controller = Get.put(AnnouncementTileController());
  }

  @override
  void dispose() {
    // TODO: implement dispose
    super.dispose();
    Get.delete<AnnouncementTileController>();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => controller.announcements.isEmpty
          ? SizedBox()
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 5),
              decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(10)),
              height: 80,
              child: Obx(() {
                return Row(
                  children: [
                    Icon(Remix.megaphone_line, color: Colors.white, size: 28),
                    const SizedBox(width: 15),
                    Expanded(
                      child: buildCarousel(controller.announcements, controller.carouselController),
                    ),
                    const SizedBox(width: 10),
                    buildCarouselControls(controller.carouselController),
                  ],
                );
              }),
            ),
    );
  }
}

// AnnouncementTileController
class AnnouncementTileController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = RxBool(true);
  final errorMessage = RxnString();
  final announcements = RxList<NoticeBoardModel>([]);
  final carouselController = CarouselSliderController();

  @override
  void onInit() {
    super.onInit();
    fetchAnnouncements();
  }

  Future<void> fetchAnnouncements() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final snapshot = await dbRefs.noticeboardRef.orderBy('created_at', descending: true).get();
      announcements.assignAll(snapshot.docs.map((doc) => NoticeBoardModel.fromFirestore(doc)).toList());
    } catch (e) {
      errorMessage.value = AppHelper.translate('error_load_data');
      debugPrint('Error fetching announcements: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
