import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/noticeboard/noticeboard_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

// AnnouncementTilePage Widget
class AnnouncementTilePage extends StatefulWidget {
  const AnnouncementTilePage({super.key});

  @override
  State<AnnouncementTilePage> createState() => _AnnouncementTilePageState();
}

class _AnnouncementTilePageState extends State<AnnouncementTilePage> {
  late AnnouncementTileController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(AnnouncementTileController());
  }

  @override
  void dispose() {
    Get.delete<AnnouncementTileController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoading.value) {
        return const SizedBox.shrink(); // Or a skeleton loader if preferred
      }
      if (controller.announcements.isEmpty) {
        return const SizedBox.shrink();
      }

      return Container(
        height: 100, // Slightly taller for better spacing
        margin: const EdgeInsets.symmetric(vertical: 8),
        padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
        decoration: BoxDecoration(
          // Modern Gradient Background
          gradient: const LinearGradient(
            colors: [Color(0xFF6A82FB), Color(0xFFFC5C7D)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF6A82FB).withOpacity(0.3),
              blurRadius: 15,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            // --- Icon Container ---
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.2),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white.withOpacity(0.3), width: 1.5),
              ),
              child: const Icon(Remix.megaphone_fill, color: Colors.white, size: 24),
            ),

            const SizedBox(width: 16),

            // --- Vertical Divider ---
            Container(
              width: 1,
              height: 50,
              color: Colors.white.withOpacity(0.3),
            ),

            const SizedBox(width: 16),

            // --- Carousel Content ---
            Expanded(
              child: CarouselSlider.builder(
                itemCount: controller.announcements.length,
                carouselController: controller.carouselController,
                itemBuilder: (context, index, realIndex) {
                  final announcement = controller.announcements[index];
                  return _buildAnnouncementItem(announcement);
                },
                options: CarouselOptions(
                  height: 80,
                  viewportFraction: 1.0,
                  autoPlay: true,
                  scrollPhysics: NeverScrollableScrollPhysics(),
                  autoPlayInterval: const Duration(seconds: 6),
                  autoPlayAnimationDuration: const Duration(milliseconds: 800),
                  autoPlayCurve: Curves.fastOutSlowIn,
                  scrollDirection: Axis.vertical, // Vertical scroll looks elegant for tickers
                ),
              ),
            ),

            // --- Navigation Controls ---
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _buildNavButton(
                  icon: Icons.keyboard_arrow_up_rounded,
                  onTap: () => controller.carouselController.previousPage(),
                ),
                const SizedBox(height: 4),
                _buildNavButton(
                  icon: Icons.keyboard_arrow_down_rounded,
                  onTap: () => controller.carouselController.nextPage(),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Widget _buildAnnouncementItem(NoticeBoardModel data) {
    // Format date efficiently
    String dateText = "";
    if (data.createdAt != null) {
      dateText = DateFormat('MMM dd, yyyy').format(data.createdAt!.toDate());
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                "NEW",
                style: TextStyle(
                  color: const Color(0xFFFC5C7D),
                  fontSize: 9,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              dateText,
              style: TextStyle(
                color: Colors.white.withOpacity(0.9),
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          data.title ?? 'No Title',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.3,
            shadows: [
              Shadow(
                offset: Offset(0, 1),
                blurRadius: 2,
                color: Colors.black12,
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          data.description ?? 'Tap to read more details...',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withOpacity(0.85),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  Widget _buildNavButton({required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: Colors.white, size: 16),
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
      final snapshot = await dbRefs.noticeboardRef
          .orderBy('created_at', descending: true)
          .limit(5) // Limit to 5 latest to keep performance high
          .get();
      announcements.assignAll(snapshot.docs.map((doc) => NoticeBoardModel.fromFirestore(doc)).toList());
    } catch (e) {
      errorMessage.value = AppHelper.translate('error_load_data');
      debugPrint('Error fetching announcements: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
