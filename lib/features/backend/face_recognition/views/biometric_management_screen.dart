import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/user/user_face_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/biometric_list_controller.dart';

class BiometricManagementScreen extends StatefulWidget {
  const BiometricManagementScreen({super.key});

  @override
  State<BiometricManagementScreen> createState() => _BiometricManagementScreenState();
}

class _BiometricManagementScreenState extends State<BiometricManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  late BiometricListController controller;

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(BiometricListController(context: context));
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      controller.searchText.text = text;
      controller.refreshData();
    });
  }

  @override
  void dispose() {
    Get.delete<BiometricListController>();
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildMobileLayout(),
      desktopBuilder: (context, constraints) => _buildDesktopLayout(),
    );
  }

  // --- MOBILE LAYOUT ---
  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: const Text("Biometric Faces", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildStatisticsRow(isMobile: true),
                  const SizedBox(height: 16),
                  searchWidget(),
                  const SizedBox(height: 12),
                  Row(children: [Expanded(child: _buildYearDropdown())]),
                  const SizedBox(height: 12),
                  _buildFilterChipsGroup('Status', ['all', 'pending', 'confirmed', 'rejected'], controller.filterStatus),
                  const SizedBox(height: 8),
                  _buildFilterChipsGroup('Role', ['all', 'teacher', 'student', 'staff'], controller.filterRole),
                  const SizedBox(height: 16),
                  topMenu(isMobile: true),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(child: _buildMainContent()),
        ],
      ),
    );
  }

  // --- DESKTOP LAYOUT ---
  Widget _buildDesktopLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: const Text("Biometric Faces", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, kSpacing),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 24, offset: const Offset(0, -4)),
                ],
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text("Biometric Reviews", style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20)),
                                const SizedBox(height: 4),
                                Text("Manage and migrate facial recognition data", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13)),
                              ],
                            ),
                            Row(
                              children: [
                                SizedBox(width: 170, child: _buildYearDropdown()),
                                const SizedBox(width: 12),
                                SizedBox(width: 240, child: searchWidget()),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        _buildStatisticsRow(isMobile: false),
                        const SizedBox(height: 24),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(child: _buildFilterChipsGroup('Status Review', ['all', 'pending', 'confirmed', 'rejected'], controller.filterStatus)),
                            Expanded(child: _buildFilterChipsGroup('User Role', ['all', 'teacher', 'student', 'staff'], controller.filterRole)),
                            topMenu(),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Container(height: 1, width: double.infinity, color: Theme.of(context).dividerColor.withOpacity(0.05)),
                  Expanded(child: _buildMainContent(isDesktop: true)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildYearDropdown() {
    return Obx(
      () => Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
          borderRadius: BorderRadius.circular(12),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: controller.availableYears.contains(controller.filterYear.value) ? controller.filterYear.value : 'all',
            isExpanded: true,
            icon: Icon(EvaIcons.arrowDownOutline, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
            items: controller.availableYears
                .map(
                  (year) => DropdownMenuItem(
                    value: year,
                    child: Text(year == 'all' ? 'All Running Years' : year),
                  ),
                )
                .toList(),
            onChanged: (val) {
              if (val != null) controller.updateFilter(year: val);
            },
          ),
        ),
      ),
    );
  }

  // --- STATS ---
  Widget _buildStatisticsRow({bool isMobile = false}) {
    return Obx(() {
      if (isMobile) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _statCard("Total Registered", controller.totalFaces.value, Remix.fingerprint_line, Colors.blue, isMobile: true),
              const SizedBox(width: 12),
              _statCard("Pending Review", controller.totalPending.value, Remix.time_line, Colors.orange, isMobile: true),
              const SizedBox(width: 12),
              _statCard("Confirmed", controller.totalConfirmed.value, Remix.shield_check_line, Colors.green, isMobile: true),
              const SizedBox(width: 12),
              _statCard("Rejected", controller.totalRejected.value, Remix.close_circle_line, Colors.red, isMobile: true),
            ],
          ),
        );
      }
      return Row(
        children: [
          Expanded(child: _statCard("Total Registered", controller.totalFaces.value, Remix.fingerprint_line, Colors.blue, isMobile: false)),
          const SizedBox(width: 12),
          Expanded(child: _statCard("Pending Review", controller.totalPending.value, Remix.time_line, Colors.orange, isMobile: false)),
          const SizedBox(width: 12),
          Expanded(child: _statCard("Confirmed", controller.totalConfirmed.value, Remix.shield_check_line, Colors.green, isMobile: false)),
          const SizedBox(width: 12),
          Expanded(child: _statCard("Rejected", controller.totalRejected.value, Remix.close_circle_line, Colors.red, isMobile: false)),
        ],
      );
    });
  }

  Widget _statCard(String title, int count, IconData icon, Color color, {bool isMobile = false}) {
    return Container(
      width: isMobile ? 150 : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.6),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(count.toString(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- FILTERS ---
  Widget _buildFilterChipsGroup(String title, List<String> options, RxString currentRxValue) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        ),
        const SizedBox(height: 8),
        Obx(
          () => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: options.map((val) {
                bool isSelected = currentRxValue.value == val;
                Color primary = const Color(0xFFE56A63); // Soft color bawaan preferensi Teranos
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      if (title.contains('Status')) {
                        controller.updateFilter(status: val);
                      } else {
                        controller.updateFilter(role: val);
                      }
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected ? primary.withOpacity(0.1) : Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        AppHelper.translate(val).toTitleCase(),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                          color: isSelected ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget searchWidget() => TextField(
    controller: _searchTextController,
    onChanged: _onSearchTextChanged,
    style: const TextStyle(fontSize: 13),
    decoration: InputDecoration(
      hintText: "Search name...",
      hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 13),
      prefixIcon: Icon(EvaIcons.searchOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
      filled: true,
      fillColor: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.3)),
      ),
    ),
  );

  // --- BULK MENU ---
  Widget topMenu({bool isMobile = false}) {
    return Obx(() {
      if (controller.selectedFaces.isEmpty) return const SizedBox.shrink();

      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          DynamicButton(
            isLoading: controller.isBulkActionLoading.value,
            onTap: _showBulkApproveDialog,
            backgroundColor: Colors.green.shade600,
            hoverColor: Colors.green.shade700,
            borderRadius: BorderRadius.circular(12),
            minimumSize: const Size(40, 40),
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Remix.check_double_line, color: Colors.white, size: 16),
                if (!isMobile) ...[
                  const SizedBox(width: 8),
                  Text(
                    'Approve (${controller.selectedFaces.length})',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ],
            ),
          ),
          DynamicButton(
            isLoading: controller.isBulkActionLoading.value,
            onTap: _showMigrateDialog,
            backgroundColor: Colors.blueAccent,
            hoverColor: Colors.blueAccent.shade700,
            borderRadius: BorderRadius.circular(12),
            minimumSize: const Size(40, 40),
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Remix.arrow_right_up_line, color: Colors.white, size: 16),
                if (!isMobile) ...[
                  const SizedBox(width: 8),
                  const Text(
                    'Migrate',
                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ],
            ),
          ),
          DynamicButton(
            isLoading: controller.isBulkActionLoading.value,
            onTap: _showBulkDeleteDialog,
            backgroundColor: Colors.redAccent.withOpacity(0.1),
            hoverColor: Colors.redAccent.withOpacity(0.2),
            borderRadius: BorderRadius.circular(12),
            minimumSize: const Size(40, 40),
            builder: (isHovered) => Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Remix.delete_bin_line, color: Colors.redAccent, size: 16),
                if (!isMobile) ...[
                  const SizedBox(width: 8),
                  const Text(
                    'Delete',
                    style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                ],
              ],
            ),
          ),
        ],
      );
    });
  }

  // --- LIST CONTENT ---
  Widget _buildMainContent({bool isDesktop = false}) {
    return Obx(() {
      if (controller.firstLoading.value) return const SizedBox(height: 300, child: Center(child: LoadingAnimationWidget()));

      if (controller.items.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 60),
              Icon(Icons.face_retouching_natural_sharp, size: 56, color: Theme.of(context).dividerColor.withOpacity(0.2)),
              const SizedBox(height: 16),
              Text(
                "Belum ada data biometrik yang ditemukan.",
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontWeight: FontWeight.w500),
              ),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.all(kSpacing),
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) => _buildCompactFaceRow(controller.items[index]),
            ),
            if (controller.hasMorePages.value)
              Padding(
                padding: const EdgeInsets.only(top: 24),
                child: DynamicButton(
                  onTap: () => controller.loadMore(),
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(20),
                  builder: (isHovered) => Text(
                    "Muat Lebih Banyak",
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  Widget _buildCompactFaceRow(UserFaceModel face) {
    return Obx(() {
      final isSelected = controller.selectedFaces.contains(face.userId);
      final theme = Theme.of(context);

      return AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? theme.primaryColor.withOpacity(0.05) : theme.scaffoldBackgroundColor.withOpacity(0.4),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSelected ? theme.primaryColor.withOpacity(0.3) : Colors.transparent),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: Checkbox(
                value: isSelected,
                onChanged: (v) => controller.toggleSelection(face.userId!),
                activeColor: theme.primaryColor,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                side: BorderSide(color: theme.dividerColor.withOpacity(0.3), width: 1.5),
              ),
            ),
            const SizedBox(width: 14),
            ImageWidget(
              imageUrl: face.faceImageUrl ?? '',
              width: 48,
              height: 48,
              initial: AppHelper.getInitials(face.name),
              borderRadius: 48,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    face.name ?? 'Unknown',
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Text(
                        AppHelper.translate(face.role ?? '').toTitleCase(),
                        style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w600),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text('•', style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.3))),
                      ),
                      Text(
                        face.runningYear ?? 'N/A',
                        style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 12),
                      _buildStatusBadge(face.status),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: Icon(EvaIcons.moreVerticalOutline, size: 20, color: theme.colorScheme.onSurface.withOpacity(0.4)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              color: theme.cardColor,
              elevation: 4,
              onSelected: (val) {
                if (val == 'details') _showFaceDetailsBottomSheet(face);
                if (val == 'approve') controller.updateFaceStatus(face, FaceStatus.confirmed);
                if (val == 'reject') controller.updateFaceStatus(face, FaceStatus.rejected);
                if (val == 'delete') _showSingleDeleteDialog(face);
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                  value: 'details',
                  child: Row(
                    children: [
                      Icon(Remix.eye_line, color: Colors.blue, size: 18),
                      SizedBox(width: 12),
                      Text('View Details', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                if (face.status != FaceStatus.confirmed)
                  const PopupMenuItem(
                    value: 'approve',
                    child: Row(
                      children: [
                        Icon(Remix.check_line, color: Colors.green, size: 18),
                        SizedBox(width: 12),
                        Text('Approve', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                if (face.status != FaceStatus.rejected)
                  const PopupMenuItem(
                    value: 'reject',
                    child: Row(
                      children: [
                        Icon(Remix.close_line, color: Colors.orange, size: 18),
                        SizedBox(width: 12),
                        Text('Reject', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Remix.delete_bin_line, color: Colors.redAccent, size: 18),
                      SizedBox(width: 12),
                      Text(
                        'Delete Data',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.redAccent),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    });
  }

  Widget _buildStatusBadge(FaceStatus status) {
    Color color;
    String text;
    if (status == FaceStatus.confirmed) {
      color = Colors.green;
      text = "Verified";
    } else if (status == FaceStatus.rejected) {
      color = Colors.redAccent;
      text = "Rejected";
    } else {
      color = Colors.orange;
      text = "Pending";
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
      child: Text(
        text,
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }

  // ===========================================================================
  // 🔹 DIALOGS (Navigasi Standar Flutter - Tanpa GetX)
  // ===========================================================================

  void _showSingleDeleteDialog(UserFaceModel face) {
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Face Data', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text('Hapus biometrik ${face.name} secara permanen?', style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(),
            child: Text('Batal', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.of(ctx, rootNavigator: true).pop();
              await controller.deleteData(face);
              controller.refreshData();
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _showBulkApproveDialog() {
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Approve Selected', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text('Setujui status wajah untuk ${controller.selectedFaces.length} user yang dipilih?', style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(),
            child: Text('Batal', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green.shade600,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              Navigator.of(ctx, rootNavigator: true).pop();
              controller.bulkUpdateStatus(FaceStatus.confirmed);
            },
            child: const Text(
              'Approve',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _showBulkDeleteDialog() {
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Delete Selected',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.redAccent),
        ),
        content: Text('Anda akan menghapus ${controller.selectedFaces.length} data wajah secara permanen. Lanjutkan?', style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(),
            child: Text('Batal', style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () {
              Navigator.of(ctx, rootNavigator: true).pop();
              controller.bulkDeleteSelected();
            },
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _showMigrateDialog() {
    final List<String> targetYears = controller.availableYears.where((y) => y != 'all').toList();
    String selectedYear = targetYears.isNotEmpty ? targetYears.first : '2024-2025';

    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              backgroundColor: Theme.of(context).cardColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Text("Migrasi Tahun Ajaran", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Pindahkan ${controller.selectedFaces.length} data biometrik ke tahun ajaran baru (tanpa perlu rekam ulang).", style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6))),
                  const SizedBox(height: 20),
                  Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Theme.of(context).scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: selectedYear,
                        isExpanded: true,
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
                        items: targetYears.map((year) => DropdownMenuItem(value: year, child: Text(year))).toList(),
                        onChanged: (val) {
                          if (val != null) setState(() => selectedYear = val);
                        },
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(),
                  child: Text("Batal", style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    Navigator.of(ctx, rootNavigator: true).pop();
                    controller.bulkMigrateYear(selectedYear);
                  },
                  child: const Text(
                    "Migrasi",
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // 🔹 SOFT DESIGN BOTTOM SHEET
  void _showFaceDetailsBottomSheet(UserFaceModel face) {
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.65,
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 14, bottom: 20),
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: theme.dividerColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: theme.primaryColor.withOpacity(0.1), width: 4),
                          boxShadow: [BoxShadow(color: theme.primaryColor.withOpacity(0.1), blurRadius: 24, spreadRadius: 4)],
                        ),
                        child: ClipOval(
                          child: PhotoViewerImage(
                            placeholder: (p0, p1) {
                              return const LoadingAnimationWidget();
                            },
                            imageUrl: face.faceImageUrl ?? '',
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(face.name ?? 'Unknown User', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text("${AppHelper.translate(face.role ?? '').toTitleCase()} • ${face.runningYear ?? 'N/A'}", style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurface.withOpacity(0.5))),
                      const SizedBox(height: 12),
                      _buildStatusBadge(face.status),
                      const SizedBox(height: 32),

                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: theme.cardColor,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 16, offset: const Offset(0, 4))],
                        ),
                        child: Column(
                          children: [
                            _buildSoftDetailRow("User ID", face.userId ?? '-', theme),
                            const SizedBox(height: 16),
                            _buildSoftDetailRow("Status Model", face.embedding != null ? "Active (192-D)" : "Invalid", theme),
                            const SizedBox(height: 16),
                            _buildSoftDetailRow("Registered", face.registeredAt != null ? AppHelper.dateFormat(timestamp: face.registeredAt, format: 'dd MMM yyyy, HH:mm') : '-', theme),
                            const SizedBox(height: 16),
                            _buildSoftDetailRow("Last Updated", face.updatedAt != null ? AppHelper.dateFormat(timestamp: face.updatedAt, format: 'dd MMM yyyy, HH:mm') : '-', theme),
                          ],
                        ),
                      ),
                      const SizedBox(height: 40),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSoftDetailRow(String label, String value, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface.withOpacity(0.4)),
          ),
          Text(
            value,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: theme.colorScheme.onSurface.withOpacity(0.8)),
          ),
        ],
      ),
    );
  }
}
