import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/noticeboard/noticeboard_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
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
      if (controller.isLoading.value || controller.announcements.isEmpty) {
        return const SizedBox.shrink();
      }

      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800), // Keeps desktop looking tidy
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CarouselSlider.builder(
                itemCount: controller.announcements.length,
                carouselController: controller.carouselController,
                itemBuilder: (context, index, realIndex) {
                  final announcement = controller.announcements[index];
                  return GestureDetector(
                    onTap: () => _showDetailModal(context, announcement),
                    child: _buildCompactCard(announcement, context),
                  );
                },
                options: CarouselOptions(
                  height: 125, // Very compact height
                  viewportFraction: 1.0, // Fills the whole width
                  autoPlay: true,
                  autoPlayInterval: const Duration(seconds: 7),
                  autoPlayAnimationDuration: const Duration(milliseconds: 800),
                  autoPlayCurve: Curves.fastOutSlowIn,
                  onPageChanged: (index, reason) {
                    controller.currentIndex.value = index;
                  },
                ),
              ),
              const SizedBox(height: 12),

              // Ultra-minimal dot indicators
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: controller.announcements.asMap().entries.map((entry) {
                  return Obx(() {
                    final isActive = controller.currentIndex.value == entry.key;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: isActive ? 16.0 : 6.0,
                      height: 6.0,
                      margin: const EdgeInsets.symmetric(horizontal: 3.0),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: isActive ? Theme.of(context).colorScheme.primary : Theme.of(context).dividerColor.withOpacity(0.3),
                      ),
                    );
                  });
                }).toList(),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildCompactCard(NoticeBoardModel data, BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF262837) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1A202C);
    final subtitleColor = isDark ? Colors.white60 : const Color(0xFF718096);

    final hasImage = data.image != null && data.image!.isNotEmpty;

    String dateText = "";
    if (data.createdAt != null) {
      dateText = DateFormat('MMM dd, yyyy').format(data.createdAt!.toDate());
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: isDark ? Border.all(color: Colors.white10) : null,
      ),
      child: Row(
        children: [
          // 1. Image Thumbnail (Left)
          Container(
            width: 110,
            height: double.infinity,
            padding: const EdgeInsets.all(8.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: hasImage
                  ? Image.network(
                      data.image!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => _buildGradientThumbnail(),
                    )
                  : _buildGradientThumbnail(),
            ),
          ),

          // 2. Text Content (Right)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 14, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Badges & Date
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          data.status?.toUpperCase() ?? "NEW",
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        dateText,
                        style: TextStyle(
                          color: subtitleColor,
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),

                  // Title
                  Text(
                    data.title ?? 'No Title',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: textColor,
                      fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 14,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),

                  // Description Snippet
                  Text(
                    data.description ?? 'Tap to read more details...',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: subtitleColor,
                      fontSize: ResponsiveBuilder.isDesktop(context) ? 13 : 12,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. Tiny Action Icon
          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Icon(
              Icons.arrow_forward_ios_rounded,
              size: 12,
              color: subtitleColor.withOpacity(0.5),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGradientThumbnail() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF6A82FB), Color(0xFFFC5C7D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(Remix.megaphone_fill, color: Colors.white.withOpacity(0.8), size: 28),
      ),
    );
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
}

// --- PROFESSIONAL DETAIL MODAL ---
class _AnnouncementDetailModal extends StatelessWidget {
  final NoticeBoardModel data;

  const _AnnouncementDetailModal({required this.data});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1E1E2C) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF2D3748);
    final secondaryText = isDark ? Colors.white60 : const Color(0xFF718096);

    final formattedDate = data.createdAt != null ? DateFormat('EEEE, MMM dd, yyyy • hh:mm a').format(data.createdAt!.toDate()) : '';
    final hasImage = data.image != null && data.image!.isNotEmpty;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(
          maxWidth: 500, // Kept compact for desktop too
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 30,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Image/Gradient
            Stack(
              children: [
                Container(
                  height: 180, // Slightly more compact header
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                    gradient: hasImage
                        ? null
                        : const LinearGradient(
                            colors: [Color(0xFF6A82FB), Color(0xFFFC5C7D)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                    image: hasImage
                        ? DecorationImage(
                            image: NetworkImage(data.image!),
                            fit: BoxFit.cover,
                          )
                        : null,
                  ),
                  child: hasImage
                      ? null
                      : Center(
                          child: Icon(Remix.megaphone_fill, color: Colors.white.withOpacity(0.3), size: 50),
                        ),
                ),
                Positioned(
                  top: 12,
                  right: 12,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.of(context).pop(),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.4),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close, color: Colors.white, size: 18),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Content Body
            Flexible(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            data.status?.toUpperCase() ?? "ANNOUNCEMENT",
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            formattedDate,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: secondaryText,
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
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
                    Text(
                      data.description ?? 'No details available.',
                      style: TextStyle(
                        color: textColor.withOpacity(0.9),
                        fontSize: 15,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Footer
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    backgroundColor: isDark ? const Color(0xFF35384B) : const Color(0xFFF1F5F9),
                    foregroundColor: isDark ? Colors.white : const Color(0xFF1A202C),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text("Got it", style: TextStyle(fontWeight: FontWeight.bold)),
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
  final currentIndex = 0.obs;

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
