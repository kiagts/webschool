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
        return const SizedBox.shrink();
      }
      if (controller.announcements.isEmpty) {
        return const SizedBox.shrink();
      }

      return Container(
        height: 100,
        padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
        decoration: BoxDecoration(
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
                  return GestureDetector(
                    onTap: () => _showDetailModal(context, announcement),
                    child: _buildAnnouncementItem(announcement),
                  );
                },
                options: CarouselOptions(
                  height: 80,
                  viewportFraction: 1.0,
                  autoPlay: true,
                  scrollPhysics: const NeverScrollableScrollPhysics(),
                  autoPlayInterval: const Duration(seconds: 6),
                  autoPlayAnimationDuration: const Duration(milliseconds: 800),
                  autoPlayCurve: Curves.fastOutSlowIn,
                  scrollDirection: Axis.vertical,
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

  void _showDetailModal(BuildContext context, NoticeBoardModel data) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return _AnnouncementDetailModal(data: data);
      },
    );
  }

  Widget _buildAnnouncementItem(NoticeBoardModel data) {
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
              child: const Text(
                "NEW",
                style: TextStyle(
                  color: Color(0xFFFC5C7D),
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
        Row(
          children: [
            Expanded(
              child: Text(
                data.description ?? 'Tap to read more details...',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.85),
                  fontSize: 12,
                ),
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 10, color: Colors.white.withOpacity(0.7)),
          ],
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

// --- NEW COMPONENT: PROFESSIONAL DETAIL MODAL ---
class _AnnouncementDetailModal extends StatelessWidget {
  final NoticeBoardModel data;

  const _AnnouncementDetailModal({required this.data});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF262837) : Colors.white;
    final textColor = isDark ? Colors.white : Colors.black87;
    final secondaryText = isDark ? Colors.white70 : Colors.black54;

    final formattedDate = data.createdAt != null ? DateFormat('EEEE, MMM dd, yyyy • hh:mm a').format(data.createdAt!.toDate()) : '';

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(
          maxWidth: 600,
          maxHeight: MediaQuery.of(context).size.height * 0.80, // Increased height limit
        ),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.25),
              blurRadius: 25,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // --- 1. Header (Image or Gradient) ---
            Stack(
              children: [
                Container(
                  height: 200,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                    gradient: (data.image == null || data.image!.isEmpty)
                        ? const LinearGradient(
                            colors: [Color(0xFF6A82FB), Color(0xFFFC5C7D)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : null,
                    image: (data.image != null && data.image!.isNotEmpty)
                        ? DecorationImage(
                            image: NetworkImage(data.image!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: (data.image == null || data.image!.isEmpty)
                      ? Center(
                          child: Icon(Remix.megaphone_fill, color: Colors.white.withOpacity(0.5), size: 60),
                        )
                      : null,
                ),

                // Close Button
                Positioned(
                  top: 12,
                  right: 12,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.3),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close, color: Colors.white, size: 20),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // --- 2. Content Body (Scrollable) ---
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // --- FIXED OVERFLOW ISSUE HERE ---
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: const Color(0xFF6A82FB).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text(
                            "ANNOUNCEMENT",
                            style: TextStyle(
                              color: Color(0xFF6A82FB),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Wrap the date row in Flexible to prevent overflow
                        Flexible(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Remix.time_line, size: 14, color: secondaryText),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  formattedDate,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis, // Truncate if too long
                                  style: TextStyle(
                                    color: secondaryText,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Title
                    Text(
                      data.title ?? 'No Title',
                      style: TextStyle(
                        color: textColor,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        height: 1.3,
                      ),
                    ),

                    const SizedBox(height: 16),
                    Divider(color: secondaryText.withOpacity(0.1), height: 1),
                    const SizedBox(height: 16),

                    // Description (Full Text, Scrolls due to SingleChildScrollView)
                    Text(
                      data.description ?? 'No details available.',
                      style: TextStyle(
                        color: textColor.withOpacity(0.9),
                        fontSize: 15,
                        height: 1.6,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // --- 3. Footer ---
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isDark ? const Color(0xFF35384B) : const Color(0xFFF5F7FA),
                    foregroundColor: isDark ? Colors.white : Colors.black87,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text("Dismiss", style: TextStyle(fontWeight: FontWeight.w600)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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
      final snapshot = await dbRefs.noticeboardRef.orderBy('created_at', descending: true).limit(5).get();
      announcements.assignAll(snapshot.docs.map((doc) => NoticeBoardModel.fromFirestore(doc)).toList());
    } catch (e) {
      errorMessage.value = AppHelper.translate('error_load_data');
      debugPrint('Error fetching announcements: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
