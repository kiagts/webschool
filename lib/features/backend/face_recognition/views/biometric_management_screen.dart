import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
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
import 'package:skulhub/utils/ui/app_modal.dart';

import '../controllers/biometric_list_controller.dart';
import '../components/classroom_picker_dialog.dart';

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
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      controller.searchText.text = text;
      controller.applyFilters();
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

  // ===========================================================================
  // 🔹 MOBILE LAYOUT
  // ===========================================================================
  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Text(AppHelper.translate("biometric_faces"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
      ),
      body: NestedScrollView(
        physics: const BouncingScrollPhysics(),
        headerSliverBuilder: (context, innerBoxIsScrolled) {
          return [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(kSpacing, 12, kSpacing, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildStatisticsRow(isMobile: true),
                    const SizedBox(height: 16),
                    searchWidget(),
                    const SizedBox(height: 12),
                    Row(children: [Expanded(child: _buildYearDropdown())]),
                    const SizedBox(height: 12),
                    _buildRoleAndClassFilter(),
                  ],
                ),
              ),
            ),
          ];
        },
        body: Column(
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(kSpacing, 8, kSpacing, 12),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                border: Border(
                  bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.05), width: 1.5),
                ),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.01), blurRadius: 4, offset: const Offset(0, 2)),
                ],
              ),
              child: Obx(
                () => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildStatusFilter(),
                    if (controller.selectedFaces.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      topMenu(isMobile: true),
                    ],
                  ],
                ),
              ),
            ),
            Expanded(child: _buildMainContent(isDesktop: false)),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // 🔹 DESKTOP LAYOUT
  // ===========================================================================
  Widget _buildDesktopLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(AppHelper.translate("biometric_faces"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 24, offset: const Offset(0, -4))],
              ),
              child: NestedScrollView(
                physics: const BouncingScrollPhysics(),
                headerSliverBuilder: (context, innerBoxIsScrolled) {
                  return [
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(AppHelper.translate("biometric_reviews"), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20)),
                                    const SizedBox(height: 4),
                                    Text(AppHelper.translate("manage_face_records"), style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13)),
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
                            _buildRoleAndClassFilter(),
                          ],
                        ),
                      ),
                    ),
                  ];
                },
                body: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        border: Border(
                          bottom: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.05), width: 1.5),
                        ),
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.01), blurRadius: 4, offset: const Offset(0, 2))],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(child: _buildStatusFilter()),
                          topMenu(),
                        ],
                      ),
                    ),
                    Expanded(child: _buildMainContent(isDesktop: true)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- YEAR FILTER ---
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
            items: controller.availableYears.map((year) => DropdownMenuItem(value: year, child: Text(year == 'all' ? AppHelper.translate("face_year_all") : '${AppHelper.translate("face_year")}: $year'))).toList(),
            onChanged: (val) {
              if (val != null) controller.updateFilter(year: val);
            },
          ),
        ),
      ),
    );
  }

  // --- SCROLLABLE FILTER (ROLE & CLASS) ---
  Widget _buildRoleAndClassFilter() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Updated _buildFilterChipsGroup usage with boolean `isStatusFilter`
        _buildFilterChipsGroup(AppHelper.translate("role"), false, ['all', 'student', 'teacher', 'staff'], controller.filterRole),
        Obx(() {
          if (controller.filterRole.value == 'student') {
            return Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Row(
                children: [
                  InkWell(
                    onTap: () => AppModal.show(
                      context: context,
                      builder: (ctx) => ClassroomPickerDialog(
                        selectedClassroom: controller.selectedClassroom,
                        onClassroomSelected: (c) => controller.updateFilter(classroom: c),
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: controller.selectedClassroom.value != null ? Theme.of(context).primaryColor.withOpacity(0.1) : Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: controller.selectedClassroom.value != null ? Theme.of(context).primaryColor.withOpacity(0.3) : Colors.transparent),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Remix.building_2_line, size: 14, color: controller.selectedClassroom.value != null ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                          const SizedBox(width: 8),
                          Text(
                            controller.selectedClassroom.value?.name ?? AppHelper.translate("filter_by_class"),
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: controller.selectedClassroom.value != null ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (controller.selectedClassroom.value != null)
                    IconButton(
                      icon: const Icon(EvaIcons.closeCircle, size: 18, color: Colors.redAccent),
                      onPressed: () => controller.updateFilter(clearClass: true),
                    ),
                ],
              ),
            );
          }
          return const SizedBox.shrink();
        }),
      ],
    );
  }

  // --- STICKY FILTER (STATUS WAJAH) ---
  Widget _buildStatusFilter() {
    return _buildFilterChipsGroup(AppHelper.translate("face_status"), true, ['all', 'pending', 'confirmed', 'rejected', 'unregistered'], controller.filterStatus);
  }

  // Parameter isStatus ditambahkan untuk mencegah rusaknya logika filter jika terjemahan judul berbeda
  Widget _buildFilterChipsGroup(String titleLabel, bool isStatusFilter, List<String> options, RxString currentRxValue) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          titleLabel,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        ),
        const SizedBox(height: 8),
        Obx(
          () => SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: options.map((val) {
                bool isSelected = currentRxValue.value == val;
                Color primary = const Color(0xFFE56A63);
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      if (isStatusFilter) {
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
                        val == 'unregistered' ? AppHelper.translate("unregistered_status") : AppHelper.translate(val).toTitleCase(),
                        style: TextStyle(fontSize: 11, fontWeight: isSelected ? FontWeight.bold : FontWeight.w600, color: isSelected ? primary : Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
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

  // --- STATS ---
  Widget _buildStatisticsRow({bool isMobile = false}) {
    return Obx(() {
      if (isMobile) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _statCard(AppHelper.translate("total_submitted"), controller.totalFaces.value, Remix.fingerprint_line, Colors.blue, isMobile: true),
              const SizedBox(width: 12),
              _statCard(AppHelper.translate("pending"), controller.totalPending.value, Remix.time_line, Colors.orange, isMobile: true),
              const SizedBox(width: 12),
              _statCard(AppHelper.translate("confirmed"), controller.totalConfirmed.value, Remix.shield_check_line, Colors.green, isMobile: true),
            ],
          ),
        );
      }
      return Row(
        children: [
          Expanded(child: _statCard(AppHelper.translate("total_submitted"), controller.totalFaces.value, Remix.fingerprint_line, Colors.blue, isMobile: false)),
          const SizedBox(width: 12),
          Expanded(child: _statCard(AppHelper.translate("pending_review"), controller.totalPending.value, Remix.time_line, Colors.orange, isMobile: false)),
          const SizedBox(width: 12),
          Expanded(child: _statCard(AppHelper.translate("confirmed"), controller.totalConfirmed.value, Remix.shield_check_line, Colors.green, isMobile: false)),
          const SizedBox(width: 12),
          Expanded(child: _statCard(AppHelper.translate("rejected"), controller.totalRejected.value, Remix.close_circle_line, Colors.red, isMobile: false)),
        ],
      );
    });
  }

  Widget _statCard(String title, int count, IconData icon, Color color, {bool isMobile = false}) {
    return Container(
      width: isMobile ? 150 : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.6), borderRadius: BorderRadius.circular(16)),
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

  Widget searchWidget() => TextField(
    controller: _searchTextController,
    onChanged: _onSearchTextChanged,
    style: const TextStyle(fontSize: 13),
    decoration: InputDecoration(
      hintText: AppHelper.translate("search_name_hint"),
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

  Widget topMenu({bool isMobile = false}) {
    return Obx(() {
      if (controller.selectedFaces.isEmpty) return const SizedBox.shrink();

      final selectedItems = controller.items.where((e) => controller.selectedFaces.contains(e.userId));

      // Hitung yang butuh persetujuan (status bukan confirmed & punya data wajah)
      final needApprovalCount = selectedItems.where((e) => e.currentStatus != FaceStatus.confirmed.name && e.faceData != null).length;

      // Hitung yang memiliki data wajah (untuk Migrate dan Delete)
      final hasFaceDataCount = selectedItems.where((e) => e.faceData != null).length;

      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (needApprovalCount > 0)
            DynamicButton(
              isLoading: controller.isBulkActionLoading.value,
              onTap: () => _showBulkApproveDialog(needApprovalCount),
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
                      '${AppHelper.translate("approve_count")} ($needApprovalCount)',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ],
                ],
              ),
            ),

          if (hasFaceDataCount > 0)
            DynamicButton(
              isLoading: controller.isBulkActionLoading.value,
              onTap: () => _showBulkMigrateDialog(hasFaceDataCount),
              backgroundColor: Colors.blueAccent,
              hoverColor: Colors.blueAccent.shade700,
              borderRadius: BorderRadius.circular(12),
              minimumSize: const Size(40, 40),
              builder: (isHovered) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Remix.calendar_event_line, color: Colors.white, size: 16),
                  if (!isMobile) ...[
                    const SizedBox(width: 8),
                    Text(
                      AppHelper.translate("migrate_year"),
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ],
                ],
              ),
            ),

          if (hasFaceDataCount > 0)
            DynamicButton(
              isLoading: controller.isBulkActionLoading.value,
              onTap: () => _showBulkDeleteDialog(hasFaceDataCount),
              backgroundColor: Colors.redAccent,
              hoverColor: Colors.redAccent.shade700,
              borderRadius: BorderRadius.circular(12),
              minimumSize: const Size(40, 40),
              builder: (isHovered) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Remix.delete_bin_line, color: Colors.white, size: 16),
                  if (!isMobile) ...[
                    const SizedBox(width: 8),
                    Text(
                      AppHelper.translate("delete"),
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ],
                ],
              ),
            ),
        ],
      );
    });
  }

  // ===========================================================================
  // 🔹 LIST CONTENT (Instant Client-Side Render)
  // ===========================================================================
  Widget _buildMainContent({bool isDesktop = false}) {
    return Obx(() {
      if (controller.firstLoading.value) return const Center(child: LoadingAnimationWidget());

      if (controller.items.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.face_retouching_natural_sharp, size: 56, color: Theme.of(context).dividerColor.withOpacity(0.2)),
              const SizedBox(height: 16),
              Text(
                AppHelper.translate("no_data_found_filter"),
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontWeight: FontWeight.w500),
              ),
            ],
          ),
        );
      }

      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        itemCount: controller.items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          return _buildCompactFaceRow(controller.items[index]);
        },
      );
    });
  }

  // ===========================================================================
  // 🔹 UX DIPERBARUI: BARIS DATA (COMPACT)
  // ===========================================================================
  Widget _buildCompactFaceRow(UserBiometricItem item) {
    return Obx(() {
      final isSelected = controller.selectedFaces.contains(item.userId);
      final theme = Theme.of(context);
      final canBeSelected = item.faceData != null;

      // Deteksi jika layar sempit (Mobile)
      final bool isMobile = MediaQuery.of(context).size.width < 600;
      final double avatarSize = isMobile ? 35.0 : 48.0; // Foto ukuran 35x35 di mobile

      final String displayImage = (item.faceData?.faceImageUrl?.isNotEmpty == true)
          ? item.faceData!.faceImageUrl!
          : (item.imageUrl?.isNotEmpty == true)
          ? item.imageUrl!
          : '';

      return AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 10 : 14, vertical: 12), // Padding lebih tipis
        decoration: BoxDecoration(
          color: isSelected ? theme.primaryColor.withOpacity(0.05) : theme.scaffoldBackgroundColor.withOpacity(0.4),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isSelected ? theme.primaryColor.withOpacity(0.3) : Colors.transparent),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start, // Rata Atas agar foto & checkbox tidak lari
          children: [
            // 🔹 1. CHECKBOX SANGAT KOMPAK
            if (canBeSelected)
              Container(
                margin: const EdgeInsets.only(top: 2), // Penyesuaian agar lurus teks
                width: 20,
                height: 20,
                child: Transform.scale(
                  scale: 0.9,
                  child: Checkbox(
                    value: isSelected,
                    onChanged: (v) => controller.toggleSelection(item.userId),
                    activeColor: theme.primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    side: BorderSide(color: theme.dividerColor.withOpacity(0.4), width: 1.5),
                    // Menghilangkan padding material agar tidak memakan space
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    visualDensity: const VisualDensity(horizontal: -4, vertical: -4),
                  ),
                ),
              )
            else
              const SizedBox(width: 20, height: 20),

            SizedBox(width: isMobile ? 10 : 14),

            // 🔹 2. AVATAR / FOTO (35x35 di HP)
            Container(
              margin: const EdgeInsets.only(top: 2),
              child: ImageWidget(
                imageUrl: displayImage,
                width: avatarSize,
                height: avatarSize,
                borderRadius: avatarSize,
                initial: AppHelper.getInitials(item.name),
                bgColor: AppHelper.getBgImageColor(item.userId),
              ),
            ),

            SizedBox(width: isMobile ? 10 : 14),

            // 🔹 3. KONTEN NAMA, MORE BUTTON, DAN INFO BAWAH
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- BARIS 1: NAMA & TOMBOL MORE ---
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          item.name,
                          style: TextStyle(fontWeight: FontWeight.w700, fontSize: isMobile ? 13 : 14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      // TOMBOL MENU MORE KECIL DI SAMPING NAMA
                      SizedBox(
                        width: 24,
                        height: 20, // Membatasi tinggi agar tidak membuang ruang
                        child: PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          icon: Icon(EvaIcons.moreVerticalOutline, size: 20, color: theme.colorScheme.onSurface.withOpacity(0.4)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          color: theme.cardColor,
                          elevation: 4,
                          onSelected: (val) {
                            if (val == 'register') controller.registerFaceForAdmin(item, context);
                            if (val == 'details') _showFaceDetailsBottomSheet(item);
                            if (val == 'approve') controller.updateFaceStatus(item, FaceStatus.confirmed);
                            if (val == 'reject') controller.updateFaceStatus(item, FaceStatus.rejected);
                            if (val == 'delete') _showSingleDeleteDialog(item);
                          },
                          itemBuilder: (ctx) => [
                            PopupMenuItem(
                              value: 'register',
                              child: Row(
                                children: [
                                  const Icon(Remix.camera_lens_line, color: Colors.blueAccent, size: 18),
                                  const SizedBox(width: 12),
                                  Text(AppHelper.translate("record_face"), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                            PopupMenuDivider(color: Theme.of(context).dividerColor),
                            PopupMenuItem(
                              value: 'details',
                              child: Row(
                                children: [
                                  const Icon(Remix.eye_line, color: Colors.blue, size: 18),
                                  const SizedBox(width: 12),
                                  Text(AppHelper.translate("view_details"), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                            if (item.currentStatus == 'unregistered')
                              PopupMenuItem(
                                enabled: false,
                                child: Text(AppHelper.translate("empty_face_data"), style: const TextStyle(fontSize: 12, color: Colors.grey)),
                              )
                            else ...[
                              if (item.faceData?.status != FaceStatus.confirmed)
                                PopupMenuItem(
                                  value: 'approve',
                                  child: Row(
                                    children: [
                                      const Icon(Remix.check_line, color: Colors.green, size: 18),
                                      const SizedBox(width: 12),
                                      Text(AppHelper.translate("approve"), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                              if (item.faceData?.status != FaceStatus.rejected)
                                PopupMenuItem(
                                  value: 'reject',
                                  child: Row(
                                    children: [
                                      const Icon(Remix.close_line, color: Colors.orange, size: 18),
                                      const SizedBox(width: 12),
                                      Text(AppHelper.translate("reject"), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    const Icon(Remix.delete_bin_line, color: Colors.redAccent, size: 18),
                                    const SizedBox(width: 12),
                                    Text(
                                      AppHelper.translate("delete_face_data"),
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.redAccent),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 6),

                  // --- BARIS 2: WRAP SEMUA INFORMASI TAMBAHAN ---
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      // BADGE STATUS SEKARANG DI SINI
                      _buildStatusBadge(item.currentStatus),

                      Text(
                        AppHelper.translate(item.role).toTitleCase(),
                        style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w600),
                      ),

                      if (item.className != null) ...[
                        Text('•', style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.3), fontSize: 10)),
                        Text(
                          item.className!,
                          style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w600),
                        ),
                      ],

                      if (item.faceData?.runningYear != null) ...[
                        Text('•', style: TextStyle(color: theme.colorScheme.onSurface.withOpacity(0.3), fontSize: 10)),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Remix.calendar_event_line, size: 11, color: theme.colorScheme.onSurface.withOpacity(0.4)),
                            const SizedBox(width: 4),
                            Text(
                              item.faceData!.runningYear!,
                              style: TextStyle(fontSize: 11, color: theme.colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _buildStatusBadge(String status) {
    Color color;
    String text;

    if (status == FaceStatus.confirmed.name) {
      color = Colors.green;
      text = AppHelper.translate("verified");
    } else if (status == FaceStatus.rejected.name) {
      color = Colors.redAccent;
      text = AppHelper.translate("rejected");
    } else if (status == FaceStatus.pending.name) {
      color = Colors.orange;
      text = AppHelper.translate("pending");
    } else {
      color = Colors.grey.shade600;
      text = AppHelper.translate("unregistered_status");
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), // Dibuat lebih tipis
      decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
      child: Text(
        text,
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }

  // ===========================================================================
  // 🔹 DIALOGS & BOTTOM SHEETS
  // ===========================================================================

  void _showSingleDeleteDialog(UserBiometricItem item) {
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(AppHelper.translate("delete_face_data"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text(
          AppHelper.translate("delete_face_confirmation", args: [item.name]),
          style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(),
            child: Text(AppHelper.translate("cancel"), style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              Navigator.of(ctx, rootNavigator: true).pop();
              await controller.deleteData(item);
              controller.refreshData();
            },
            child: Text(
              AppHelper.translate("delete_btn"),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _showBulkApproveDialog(int count) {
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(AppHelper.translate("approve_selected"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Text(
          AppHelper.translate("approve_confirmation", args: [count.toString()]),
          style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(),
            child: Text(AppHelper.translate("cancel"), style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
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
            child: Text(
              AppHelper.translate("approve_count"),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _showFaceDetailsBottomSheet(UserBiometricItem item) {
    final theme = Theme.of(context);
    final String fallbackApiImage = 'https://ui-avatars.com/api/?name=${Uri.encodeComponent(item.name)}&background=E56A63&color=fff&bold=true&size=256';

    final String displayImage = (item.faceData?.faceImageUrl?.isNotEmpty == true)
        ? item.faceData!.faceImageUrl!
        : (item.imageUrl?.isNotEmpty == true)
        ? item.imageUrl!
        : fallbackApiImage;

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
                decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.15), borderRadius: BorderRadius.circular(10)),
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
                          child: PhotoViewerImage(placeholder: (p0, p1) => const LoadingAnimationWidget(), imageUrl: displayImage, fit: BoxFit.cover),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(item.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Text("${AppHelper.translate(item.role).toTitleCase()}${item.className != null ? ' • ${item.className}' : ''}", style: TextStyle(fontSize: 13, color: theme.colorScheme.onSurface.withOpacity(0.5))),
                      const SizedBox(height: 12),
                      _buildStatusBadge(item.currentStatus),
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
                            _buildSoftDetailRow(AppHelper.translate("model_status"), item.currentStatus == 'unregistered' ? AppHelper.translate("empty") : (item.faceData?.embedding != null ? AppHelper.translate("active_192d") : AppHelper.translate("invalid")), theme),
                            const SizedBox(height: 16),
                            _buildSoftDetailRow(AppHelper.translate("face_data_year"), item.faceData?.runningYear ?? 'N/A', theme),
                            const SizedBox(height: 16),
                            _buildSoftDetailRow(AppHelper.translate("registered"), item.faceData?.registeredAt != null ? AppHelper.dateFormat(timestamp: item.faceData!.registeredAt, format: 'dd MMM yyyy, HH:mm') : '-', theme),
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
      decoration: BoxDecoration(color: theme.scaffoldBackgroundColor.withOpacity(0.4), borderRadius: BorderRadius.circular(12)),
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

  void _showBulkMigrateDialog(int count) {
    // Ambil tahun ajaran aktif sebagai default, atau ambil tahun pertama dari list jika null
    final activeSchoolYear = controller.settingCtrl.schoolSetting.value?.runningYear;
    final validYears = controller.availableYears.where((y) => y != 'all').toList();
    String selectedTargetYear = validYears.contains(activeSchoolYear) ? activeSchoolYear! : validYears.first;

    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            backgroundColor: Theme.of(context).cardColor,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Text(AppHelper.translate("migrate_academic_year"), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("migrate_confirmation", args: [count.toString()]),
                  style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      isExpanded: true,
                      value: selectedTargetYear,
                      dropdownColor: Theme.of(context).cardColor,
                      items: validYears.map((year) => DropdownMenuItem(value: year, child: Text(year))).toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => selectedTargetYear = val);
                      },
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(),
                child: Text(AppHelper.translate("cancel"), style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blueAccent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () {
                  Navigator.of(ctx, rootNavigator: true).pop();
                  controller.bulkUpdateRunningYear(selectedTargetYear);
                },
                child: Text(
                  AppHelper.translate("migrate_btn"),
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // 🔹 DIALOG DELETE MASSAL
  void _showBulkDeleteDialog(int count) {
    showDialog(
      context: context,
      useRootNavigator: true,
      builder: (ctx) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          AppHelper.translate("bulk_delete"),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.redAccent),
        ),
        content: Text(
          AppHelper.translate("bulk_delete_confirmation", args: [count.toString()]),
          style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx, rootNavigator: true).pop(),
            child: Text(AppHelper.translate("cancel"), style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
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
            child: Text(
              AppHelper.translate("delete_btn"),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}
