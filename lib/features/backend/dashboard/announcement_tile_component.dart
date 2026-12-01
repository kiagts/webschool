import 'package:carousel_slider/carousel_slider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/noticeboard/noticeboard_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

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
          constraints: const BoxConstraints(maxWidth: 800),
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
                  height: 110, // Sangat compact
                  viewportFraction: 1.0,
                  autoPlay: true,
                  autoPlayInterval: const Duration(seconds: 7),
                  autoPlayAnimationDuration: const Duration(milliseconds: 800),
                  autoPlayCurve: Curves.fastOutSlowIn,
                  onPageChanged: (index, reason) {
                    controller.currentIndex.value = index;
                  },
                ),
              ),
              const SizedBox(height: 10),

              // Ultra-minimal dot indicators
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: controller.announcements.asMap().entries.map((entry) {
                  return Obx(() {
                    final isActive = controller.currentIndex.value == entry.key;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: isActive ? 14.0 : 6.0,
                      height: 6.0,
                      margin: const EdgeInsets.symmetric(horizontal: 3.0),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        color: isActive ? const Color(0xFF6C91F2) : Theme.of(context).dividerColor.withOpacity(0.2),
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
    final theme = Theme.of(context);
    final hasImage = data.image != null && data.image!.isNotEmpty;

    String dateText = "";
    if (data.createdAt != null) {
      dateText = DateFormat('MMM dd, yyyy').format(data.createdAt!.toDate());
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2.0, vertical: 2.0),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [BoxShadow(color: theme.shadowColor.withOpacity(0.015), blurRadius: 12, offset: const Offset(0, 4))],
        border: Border.all(color: theme.dividerColor.withOpacity(0.04), width: 1.0),
      ),
      child: Row(
        children: [
          // 1. Image Thumbnail
          Container(
            width: 90,
            height: double.infinity,
            padding: const EdgeInsets.all(8.0),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: hasImage
                  ? Image.network(
                      data.image!,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => _buildGradientThumbnail(),
                    )
                  : _buildGradientThumbnail(),
            ),
          ),

          // 2. Text Content
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF6C91F2).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          data.status?.toUpperCase() ?? "NEW",
                          style: const TextStyle(color: Color(0xFF6C91F2), fontSize: 8, fontWeight: FontWeight.w600, letterSpacing: 0.5),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        dateText,
                        style: TextStyle(color: theme.disabledColor, fontSize: 10, fontWeight: FontWeight.w400),
                      ),
                    ],
                  ),
                  const Spacer(),
                  Text(
                    data.title ?? 'No Title',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: -0.2),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    data.description ?? 'Tap to read more details...',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: theme.disabledColor, fontSize: 11, fontWeight: FontWeight.w400, height: 1.3),
                  ),
                ],
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.only(right: 16.0),
            child: Icon(Remix.arrow_right_s_line, size: 16, color: theme.disabledColor.withOpacity(0.5)),
          ),
        ],
      ),
    );
  }

  Widget _buildGradientThumbnail() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF6C91F2), Color(0xFF51C790)], // Soft Blue to Soft Mint
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Icon(Remix.megaphone_fill, color: Colors.white.withOpacity(0.8), size: 24),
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

// --- PROFESSIONAL DETAIL MODAL (COMPACT) ---
class _AnnouncementDetailModal extends StatelessWidget {
  final NoticeBoardModel data;

  const _AnnouncementDetailModal({required this.data});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final formattedDate = data.createdAt != null ? DateFormat('EEEE, MMM dd, yyyy • hh:mm a').format(data.createdAt!.toDate()) : '';
    final hasImage = data.image != null && data.image!.isNotEmpty;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(20),
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(
          maxWidth: 500,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: theme.dividerColor.withOpacity(0.04)),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 30, offset: const Offset(0, 10))],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header Image/Gradient
            Stack(
              children: [
                Container(
                  height: 160,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                    gradient: hasImage
                        ? null
                        : const LinearGradient(
                            colors: [Color(0xFF6C91F2), Color(0xFF51C790)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                    image: hasImage ? DecorationImage(image: NetworkImage(data.image!), fit: BoxFit.cover) : null,
                  ),
                  child: hasImage ? null : Center(child: Icon(Remix.megaphone_fill, color: Colors.white.withOpacity(0.3), size: 40)),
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
                        decoration: BoxDecoration(color: Colors.black.withOpacity(0.3), shape: BoxShape.circle),
                        child: const Icon(Remix.close_line, color: Colors.white, size: 16),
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
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: const Color(0xFF6C91F2).withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            data.status?.toUpperCase() ?? "ANNOUNCEMENT",
                            style: const TextStyle(color: Color(0xFF6C91F2), fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 0.5),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            formattedDate,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: theme.disabledColor, fontSize: 11, fontWeight: FontWeight.w400),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      data.title ?? 'No Title',
                      style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 16, fontWeight: FontWeight.w600, height: 1.3),
                    ),
                    const SizedBox(height: 12),
                    Divider(color: theme.dividerColor.withOpacity(0.05), height: 1),
                    const SizedBox(height: 12),
                    Text(
                      data.description ?? 'No details available.',
                      style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.8), fontSize: 13, fontWeight: FontWeight.w400, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),

            // Footer
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    backgroundColor: theme.scaffoldBackgroundColor,
                    foregroundColor: theme.colorScheme.onSurface,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: theme.dividerColor.withOpacity(0.05)),
                    ),
                  ),
                  child: Text(AppHelper.translate("got_it"), style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12)),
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
