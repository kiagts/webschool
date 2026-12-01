import 'package:carousel_slider/carousel_slider.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/polling/polling_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class PollingTileComponent extends StatefulWidget {
  const PollingTileComponent({super.key});

  @override
  State<PollingTileComponent> createState() => _PollingTileComponentState();
}

class _PollingTileComponentState extends State<PollingTileComponent> {
  late PollingTileController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(PollingTileController());
  }

  @override
  void dispose() {
    Get.delete<PollingTileController>();
    super.dispose();
  }

  Color _getStatusColor(PollingStatus? status) {
    switch (status) {
      case PollingStatus.active:
        return const Color(0xFF10B981); // Emerald Green
      case PollingStatus.completed:
        return const Color(0xFF6366F1); // Indigo
      case PollingStatus.cancelled:
        return const Color(0xFFEF4444); // Red
      case PollingStatus.draft:
        return const Color(0xFFF59E0B); // Amber
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (controller.isLoading.value || controller.pollings.isEmpty) {
        return const SizedBox.shrink();
      }

      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CarouselSlider.builder(
                itemCount: controller.pollings.length,
                carouselController: controller.carouselController,
                itemBuilder: (context, index, realIndex) {
                  final polling = controller.pollings[index];
                  return GestureDetector(
                    onTap: () => _showDetailModal(context, polling),
                    child: _buildPollingCard(polling, context),
                  );
                },
                options: CarouselOptions(
                  height: 125, // Sedikit lebih luas untuk menampung preview kandidat
                  viewportFraction: 1.0,
                  autoPlay: controller.pollings.length > 1,
                  autoPlayInterval: const Duration(seconds: 8),
                  autoPlayAnimationDuration: const Duration(milliseconds: 800),
                  autoPlayCurve: Curves.fastOutSlowIn,
                  onPageChanged: (index, reason) {
                    controller.currentIndex.value = index;
                  },
                ),
              ),
              if (controller.pollings.length > 1) ...[
                const SizedBox(height: 10),
                // Indicator dots dengan aksen polling
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: controller.pollings.asMap().entries.map((entry) {
                    return Obx(() {
                      final isActive = controller.currentIndex.value == entry.key;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: isActive ? 16.0 : 6.0,
                        height: 6.0,
                        margin: const EdgeInsets.symmetric(horizontal: 3.0),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          color: isActive ? const Color(0xFF6366F1) : Theme.of(context).dividerColor.withOpacity(0.2),
                        ),
                      );
                    });
                  }).toList(),
                ),
              ],
            ],
          ),
        ),
      );
    });
  }

  Widget _buildPollingCard(PollingModel data, BuildContext context) {
    final theme = Theme.of(context);
    final statusColor = _getStatusColor(data.status);
    final statusText = PollingModel.pollingStatusString(data.status)?.toUpperCase() ?? "POLLING";
    final options = data.options ?? [];

    String dateInfo = "";
    if (data.endDate != null) {
      dateInfo = "Hingga ${DateFormat('dd MMM yyyy').format(data.endDate!.toDate())}";
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2.0, vertical: 2.0),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF6366F1).withOpacity(0.12), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withOpacity(0.03),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Aksen visual background subtle
          Positioned(
            right: -20,
            bottom: -20,
            child: Icon(
              Remix.checkbox_circle_line,
              size: 110,
              color: theme.dividerColor.withOpacity(0.03),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // 1. Voting Icon & Option Badge Box
                ImageWidget(imageUrl: data.bannerImage, height: double.infinity, width: 78),
                const SizedBox(width: 14),

                // 2. Info Content & Candidate Preview
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Header Badge: Status & Date
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2.5),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: statusColor,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  statusText,
                                  style: TextStyle(
                                    color: statusColor,
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (dateInfo.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                dateInfo,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: theme.disabledColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Title
                      Text(
                        data.title ?? 'Pemilihan / Polling',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: theme.colorScheme.onSurface,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Candidate Mini Chips Preview
                      if (options.isNotEmpty)
                        SizedBox(
                          height: 22,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: options.length > 2 ? 3 : options.length,
                            separatorBuilder: (context, index) => const SizedBox(width: 6),
                            itemBuilder: (context, index) {
                              if (index == 2 && options.length > 2) {
                                return Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: theme.scaffoldBackgroundColor,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: theme.dividerColor.withOpacity(0.08)),
                                  ),
                                  child: Center(
                                    child: Text(
                                      "+${options.length - 2} lainnya",
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        color: theme.disabledColor,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                );
                              }
                              final opt = options[index];
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF6366F1).withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFF6366F1).withOpacity(0.15)),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Remix.checkbox_circle_fill, size: 10, color: const Color(0xFF6366F1).withOpacity(0.8)),
                                    const SizedBox(width: 4),
                                    Text(
                                      opt.name ?? 'Kandidat ${index + 1}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w500,
                                        color: theme.colorScheme.onSurface.withOpacity(0.85),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        )
                      else
                        Text(
                          data.description?.isNotEmpty == true ? data.description! : "Ketuk untuk memberikan suara Anda...",
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: theme.disabledColor,
                            fontSize: 11,
                            fontWeight: FontWeight.w400,
                          ),
                        ),
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                // 3. CTA Action Button (Vote / Beri Suara)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF6366F1).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF6366F1).withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Text(
                        "Vote",
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF6366F1),
                        ),
                      ),
                      SizedBox(width: 2),
                      Icon(Remix.arrow_right_s_line, size: 14, color: Color(0xFF6366F1)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showDetailModal(BuildContext context, PollingModel data) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return _PollingDetailModal(data: data);
      },
    );
  }
}

// --- POLLING DETAIL MODAL ---
class _PollingDetailModal extends StatelessWidget {
  final PollingModel data;

  const _PollingDetailModal({required this.data});

  Color _getStatusColor(PollingStatus? status) {
    switch (status) {
      case PollingStatus.active:
        return const Color(0xFF10B981);
      case PollingStatus.completed:
        return const Color(0xFF6366F1);
      case PollingStatus.cancelled:
        return const Color(0xFFEF4444);
      case PollingStatus.draft:
        return const Color(0xFFF59E0B);
      default:
        return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasImage = data.bannerImage != null && data.bannerImage!.isNotEmpty;
    final statusColor = _getStatusColor(data.status);
    final statusStr = PollingModel.pollingStatusString(data.status)?.toUpperCase() ?? "POLLING";

    String dateRange = "";
    if (data.startDate != null && data.endDate != null) {
      dateRange = "${DateFormat('dd MMM').format(data.startDate!.toDate())} - ${DateFormat('dd MMM yyyy').format(data.endDate!.toDate())}";
    } else if (data.createdAt != null) {
      dateRange = DateFormat('EEEE, MMM dd, yyyy').format(data.createdAt!.toDate());
    }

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
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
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
                  height: 160,
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                    gradient: hasImage
                        ? null
                        : const LinearGradient(
                            colors: [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                    image: hasImage ? DecorationImage(image: NetworkImage(data.bannerImage!), fit: BoxFit.cover) : null,
                  ),
                  child: hasImage
                      ? null
                      : Center(
                          child: Icon(
                            Remix.survey_fill,
                            color: Colors.white.withOpacity(0.35),
                            size: 48,
                          ),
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
                          color: Colors.black.withOpacity(0.3),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Remix.close_line, color: Colors.white, size: 16),
                      ),
                    ),
                  ),
                ),
              ],
            ),

            // Modal Content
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
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            statusStr,
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            dateRange,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: theme.disabledColor,
                              fontSize: 11,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      data.title ?? 'No Title',
                      style: TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Divider(color: theme.dividerColor.withOpacity(0.05), height: 1),
                    const SizedBox(height: 12),
                    Text(
                      data.description?.isNotEmpty == true ? data.description! : 'Tidak ada deskripsi tambahan untuk pemilihan ini.',
                      style: TextStyle(
                        color: theme.colorScheme.onSurface.withOpacity(0.8),
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        height: 1.5,
                      ),
                    ),

                    // Candidates Preview List
                    if (data.options != null && data.options!.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Text(
                        "KANDIDAT / PILIHAN (${data.options!.length})",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: theme.disabledColor,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: data.options!.map((opt) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: theme.scaffoldBackgroundColor,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Remix.user_3_line,
                                  size: 13,
                                  color: theme.colorScheme.onSurface.withOpacity(0.6),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  opt.name,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: theme.colorScheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Modal Footer Buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Row(
                children: [
                  Expanded(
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
                      child: Text(AppHelper.translate("close"), style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12)),
                    ),
                  ),
                  if (data.id != null) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          final pollingId = data.id;
                          Navigator.of(context).pop();
                          if (pollingId != null && context.mounted) {
                            context.push('/polling/$pollingId');
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF6366F1),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(AppHelper.translate("open_polling"), style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
                            SizedBox(width: 4),
                            Icon(Remix.arrow_right_s_line, size: 14),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// --- POLLING TILE CONTROLLER ---
class PollingTileController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = RxBool(true);
  final errorMessage = RxnString();
  final pollings = RxList<PollingModel>([]);
  final carouselController = CarouselSliderController();
  final currentIndex = 0.obs;

  @override
  void onInit() {
    super.onInit();
    fetchPollings();
  }

  Future<void> fetchPollings() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      final snapshot = await dbRefs.pollingRef.where('status', whereIn: ['active', 'completed']).orderBy('created_at', descending: true).get();

      List<PollingModel> items = snapshot.docs.map((doc) => PollingModel.fromFirestore(doc)).toList();

      pollings.assignAll(items);
    } catch (e) {
      errorMessage.value = AppHelper.translate('error_load_data');
      debugPrint('Error fetching pollings for tile: $e');
    } finally {
      isLoading.value = false;
    }
  }
}
