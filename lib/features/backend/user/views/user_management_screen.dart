import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/user/views/user_bulk_import_screen.dart';
import 'package:skulhub/features/backend/user/views/user_form_screen.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/features/backend/user/views/parent_profile_screen.dart';
import 'package:skulhub/features/backend/user/views/student_profile_screen.dart';
import 'package:skulhub/features/backend/user/views/teacher_profile_screen.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

import '../controllers/user_list_controller.dart';

class UserManagementScreen extends StatefulWidget {
  const UserManagementScreen({super.key});

  @override
  State<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends State<UserManagementScreen> {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;
  final RxString _selectedFilter = 'all'.obs;
  late UserListController controller;

  @override
  void initState() {
    super.initState();
    _searchTextController = TextEditingController();
    controller = Get.put(UserListController(initialFilter: _selectedFilter.value, context: context));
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
    Get.delete<UserListController>();
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    super.dispose();
  }

  void _updateFilter(String filter) {
    if (_selectedFilter.value != filter) {
      _selectedFilter.value = filter;
      controller.updateFilter(filter);
    }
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
        title: Text(AppHelper.translate("user_management"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)), // Diperhalus ukurannya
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
                  const SizedBox(height: 12), // Compact spacing
                  Row(
                    children: [
                      Expanded(child: searchWidget()),
                      const SizedBox(width: 8),
                      topMenu(isMobile: true),
                    ],
                  ),
                  const SizedBox(height: 12), // Compact spacing
                  _buildFilterChips(),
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
        title: Text(AppHelper.translate("user_management"), style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)), // Diperhalus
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
                borderRadius: BorderRadius.circular(16), // Radius diturunkan untuk kesan compact modern
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.015), blurRadius: 20, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  // Desktop Header
                  Padding(
                    padding: const EdgeInsets.all(20), // Compact padding
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppHelper.translate("users_overview"),
                                  style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 18), // Font weight lebih soft, ukuran proporsional
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  AppHelper.translate("manage_all_students_teachers_parents_staff"),
                                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12), // Ukuran diperhalus
                                ),
                              ],
                            ),
                            Row(
                              children: [
                                SizedBox(width: 240, child: searchWidget()), // Sedikit lebih compact
                                const SizedBox(width: 12),
                                topMenu(),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        _buildStatisticsRow(isMobile: false),
                        const SizedBox(height: 16),
                        _buildFilterChips(),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
                  Expanded(child: _buildMainContent(isDesktop: true)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- KARTU STATISTIK ---
  Widget _buildStatisticsRow({bool isMobile = false}) {
    return Obx(() {
      int total = controller.totalTeachers.value + controller.totalStudents.value + controller.totalParents.value + controller.totalStaff.value;

      if (isMobile) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: [
              _statCard("Total Users", total, EvaIcons.peopleOutline, Colors.blue, isMobile: true),
              const SizedBox(width: 8),
              _statCard("Teachers", controller.totalTeachers.value, EvaIcons.briefcaseOutline, Colors.purple, isMobile: true),
              const SizedBox(width: 8),
              _statCard("Students", controller.totalStudents.value, EvaIcons.bookOpenOutline, Colors.orange, isMobile: true),
              const SizedBox(width: 8),
              _statCard("Parents", controller.totalParents.value, EvaIcons.heartOutline, Colors.green, isMobile: true),
              const SizedBox(width: 8),
              _statCard("Staff / TU", controller.totalStaff.value, EvaIcons.shieldOutline, Colors.teal, isMobile: true),
            ],
          ),
        );
      }

      return Row(
        children: [
          Expanded(child: _statCard("Total Users", total, EvaIcons.peopleOutline, Colors.blue, isMobile: false)),
          const SizedBox(width: 10),
          Expanded(child: _statCard("Teachers", controller.totalTeachers.value, EvaIcons.briefcaseOutline, Colors.purple, isMobile: false)),
          const SizedBox(width: 10),
          Expanded(child: _statCard("Students", controller.totalStudents.value, EvaIcons.bookOpenOutline, Colors.orange, isMobile: false)),
          const SizedBox(width: 10),
          Expanded(child: _statCard("Parents", controller.totalParents.value, EvaIcons.heartOutline, Colors.green, isMobile: false)),
          const SizedBox(width: 10),
          Expanded(child: _statCard("Staff", controller.totalStaff.value, EvaIcons.shieldOutline, Colors.teal, isMobile: false)),
        ],
      );
    });
  }

  Widget _statCard(String title, int count, IconData icon, Color color, {bool isMobile = false}) {
    return Container(
      width: isMobile ? 140 : null, // Lebih compact untuk mobile
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12), // Padding direduksi agar proporsional
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(10), // Radius lebih soft
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.05)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6), // Padding icon direduksi
            decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w500), // Diturunkan dari bold ke w500
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(count.toString(), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)), // Dari w900 (terlalu kaku) menjadi w700
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- FILTER CHIPS ---
  Widget _buildFilterChips() {
    return Obx(
      () => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: [
            _buildFilterChip('all', AppHelper.translate("all_users")),
            _buildFilterChip('teacher', 'Teachers'),
            _buildFilterChip('student', 'Students'),
            _buildFilterChip('parent', 'Parents'),
            _buildFilterChip('staff', 'Staff / TU'),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    bool isSelected = _selectedFilter.value == value;
    Color primary = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _updateFilter(value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8), // Sedikit lebih rapat
            decoration: BoxDecoration(
              color: isSelected ? primary : Theme.of(context).scaffoldBackgroundColor,
              borderRadius: BorderRadius.circular(10), // Lebih kotak minimalis dibanding 20 (pill)
              border: Border.all(color: isSelected ? primary : Theme.of(context).dividerColor.withOpacity(0.1)),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500, // Hindari full bold
                color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- SEARCH WIDGET ---
  Widget searchWidget() => SizedBox(
    height: 45,
    child: TextField(
      controller: _searchTextController,
      // Hapus setState dari onChanged, cukup panggil fungsi debounce
      onChanged: _onSearchTextChanged,
      style: AppDecoration.inputTextStyle(context)?.copyWith(fontSize: 12),
      decoration:
          AppDecoration.customInputDecoration(
            context,
            hintText: "Search name, ID...",
            bgColor: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: 10,
            prefixIcon: Icon(EvaIcons.searchOutline, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),

            // Gunakan ValueListenableBuilder untuk mendengarkan perubahan dari controller
            suffixIcon: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _searchTextController,
              builder: (context, value, child) {
                return value.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(EvaIcons.closeCircle, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                        onPressed: () {
                          _searchTextController.clear();
                          controller.searchText.clear();
                          controller.refreshData();
                        },
                      )
                    : const SizedBox.shrink();
              },
            ),
          ).copyWith(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
            hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 12),
          ),
    ),
  );

  // --- TOP MENU BUTTONS ---
  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodySmall;
    return Wrap(
      spacing: 8,
      children: [
        Obx(
          () => controller.selectedUsers.isNotEmpty
              ? DynamicButton(
                  isLoading: controller.isBulkDeleting.value,
                  onTap: () => _showBulkDeleteDialog(),
                  backgroundColor: Colors.redAccent,
                  hoverColor: Colors.redAccent.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(8),
                  minimumSize: const Size(36, 45),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Remix.delete_bin_4_line, color: Colors.white, size: 16),
                      if (!isMobile) ...[
                        const SizedBox(width: 6),
                        Text(
                          '${controller.selectedUsers.length} Selected',
                          style: body?.copyWith(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),

        DynamicButton(
          onTap: () async {
            final result = await AppRoutes.pushGlobalScreen(child: const UserBulkImportScreen());
            if (result != null) await controller.refreshData();
          },
          backgroundColor: Colors.teal,
          hoverColor: Colors.teal.withOpacity(0.8),
          borderRadius: BorderRadius.circular(8),
          minimumSize: const Size(36, 45),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.uploadOutline, color: Colors.white, size: 16),
              if (!isMobile) ...[
                const SizedBox(width: 6),
                Text(
                  AppHelper.translate("import_label"),
                  style: body?.copyWith(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),

        DynamicButton(
          onTap: () async {
            final result = await AppRoutes.pushGlobalScreen(child: const UserFormScreen());
            if (result != null) await controller.refreshData();
          },
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
          borderRadius: BorderRadius.circular(8),
          minimumSize: const Size(36, 45),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white, size: 16),
              if (!isMobile) ...[
                const SizedBox(width: 6),
                Text(
                  AppHelper.translate("add_user"),
                  style: body?.copyWith(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // --- MAIN CONTENT AREA ---
  Widget _buildMainContent({bool isDesktop = false}) {
    return Obx(() {
      if (controller.firstLoading.value) {
        return SizedBox(height: 300, child: const Center(child: LoadingAnimationWidget()));
      }

      if (controller.items.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Icon(EvaIcons.peopleOutline, size: 42, color: Theme.of(context).dividerColor),
              const SizedBox(height: 12),
              Text(AppHelper.translate("no_users_found"), style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 12)),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: const EdgeInsets.all(20), // Compact layout
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: controller.items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 6), // Jarak antar item dirapatkan
              itemBuilder: (context, index) {
                final user = controller.items[index];
                return _buildCompactUserRow(user);
              },
            ),
            const SizedBox(height: 20),

            if (controller.hasMorePages.value)
              Center(
                child: DynamicButton(
                  onTap: controller.isLoading.value ? null : () => controller.loadMore(),
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(16),
                  minimumSize: const Size(120, 45),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (controller.isLoading.value)
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: LoadingAnimationWidget(),
                        )
                      else
                        Icon(EvaIcons.arrowDownwardOutline, size: 16, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 6),
                      Text(
                        controller.isLoading.value ? "Loading..." : "Load More",
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      );
    });
  }

  // --- COMPACT USER ROW ---
  Widget _buildCompactUserRow(UserModel user) {
    return Obx(() {
      final isSelected = controller.selectedUsers.contains(user.id);
      final canSelect = controller.selectedUsers.length < controller.maxSelection || isSelected;

      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), // Padding yang lebih tipis
        decoration: BoxDecoration(
          color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.04) : Theme.of(context).scaffoldBackgroundColor, // Background selection lebih soft
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? Theme.of(context).primaryColor.withOpacity(0.2) : Theme.of(context).dividerColor.withOpacity(0.04)),
        ),
        child: Row(
          children: [
            // Checkbox
            SizedBox(
              width: 20,
              height: 20,
              child: Checkbox(
                value: isSelected,
                onChanged: canSelect ? (v) => controller.toggleSelection(user.id!) : null,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                side: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.3), width: 1.2),
                activeColor: Theme.of(context).primaryColor,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
              ),
            ),
            const SizedBox(width: 12),
            ImageWidget(
              imageUrl: user.image ?? '',
              width: 36, // Ukuran avatar dirampingkan
              height: 36,
              initial: AppHelper.getInitials(user.name),
              bgColor: AppHelper.getBgImageColor(user.id),
              borderRadius: 36,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.name ?? 'Unknown',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13), // Bold diturunkan ke w600
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      Text(
                        AppHelper.translate(user.role ?? '').toTitleCase(),
                        style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: user.status == UserStatus.active ? Colors.green.withOpacity(0.08) : Colors.red.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          user.status == UserStatus.active ? 'Active' : 'Inactive',
                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: user.status == UserStatus.active ? Colors.green : Colors.red),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // PopUp Menu
            PopupMenuButton<String>(
              icon: Icon(EvaIcons.moreVerticalOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 4,
              offset: const Offset(0, 40),
              onSelected: (value) {
                if (value == 'view') {
                  if (user.role == 'student') AppRoutes.pushGlobalScreen(child: StudentProfileScreen(userData: user));
                  if (user.role == 'teacher') AppRoutes.pushGlobalScreen(child: TeacherProfileScreen(userData: user));
                  if (user.role == 'parent') AppRoutes.pushGlobalScreen(child: ParentProfileScreen(userData: user));
                } else if (value == 'edit') {
                  AppRoutes.pushGlobalScreen(child: UserFormScreen(user: user)).then((r) {
                    if (r != null) controller.refreshData();
                  });
                } else if (value == 'delete') {
                  AppDialog.show(
                    context: context,
                    title: AppHelper.translate("delete_user"),
                    content: 'Are you sure you want to delete ${user.name}?',
                    confirmText: 'Delete',
                    cancelText: 'Cancel',
                    onConfirm: () async {
                      await controller.deleteData(data: user, context: context);
                      controller.refreshData();
                    },
                  );
                }
              },
              itemBuilder: (BuildContext context) {
                bool showViewProfile = user.role == 'student' || user.role == 'teacher' || user.role == 'parent';

                return [
                  if (showViewProfile)
                    PopupMenuItem<String>(
                      value: 'view',
                      child: Row(
                        children: [
                          Icon(EvaIcons.eyeOutline, size: 16, color: Theme.of(context).primaryColor),
                          const SizedBox(width: 10),
                          Text(AppHelper.translate("view_profile"), style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12)),
                        ],
                      ),
                    ),
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: Row(
                      children: [
                        const Icon(EvaIcons.editOutline, size: 16, color: Colors.orange),
                        const SizedBox(width: 10),
                        Text(AppHelper.translate("edit"), style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12)),
                      ],
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: Row(
                      children: [
                        const Icon(EvaIcons.trashOutline, size: 16, color: Colors.redAccent),
                        const SizedBox(width: 10),
                        Text(
                          AppHelper.translate("delete_label"),
                          style: TextStyle(fontWeight: FontWeight.w500, fontSize: 12, color: Colors.redAccent),
                        ),
                      ],
                    ),
                  ),
                ];
              },
            ),
          ],
        ),
      );
    });
  }

  void _showBulkDeleteDialog() {
    AppDialog.show(
      context: context,
      title: AppHelper.translate("delete_selected"),
      content: 'Are you sure you want to delete ${controller.selectedUsers.length} users?',
      confirmText: 'Delete',
      cancelText: 'Cancel',
      onConfirm: () async {
        await controller.bulkDeleteSelected(context);
      },
    );
  }
}
