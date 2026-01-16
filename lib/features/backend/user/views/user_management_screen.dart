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
    _searchTextController.addListener(() {
      _onSearchTextChanged(_searchTextController.text);
    });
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
      mobileBuilder: (context, constraints) => mobileBuilder(),
      desktopBuilder: (context, constraints) => desktopBuilder(),
    );
  }

  Widget mobileBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(width: 180, child: searchWidget()),
              topMenu(isMobile: true),
            ],
          ),
        ),
        _buildFilterChips(),

        Obx(
          () => controller.firstLoading.value
              ? SizedBox(height: 200, child: LoadingAnimationWidget())
              : controller.items.isEmpty
              ? SizedBox(
                  height: 200,
                  child: Center(
                    child: Text(
                      AppHelper.translate('no_users_found').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                )
              : Column(
                  children: [
                    _buildUserList(),
                    _buildPaginationControls(),
                    SafeArea(top: false, child: SizedBox.shrink()),
                  ],
                ),
        ),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(width: 240, child: searchWidget()),
              topMenu(),
            ],
          ),
        ),
        _buildFilterChips(),
        Expanded(
          child: Obx(
            () => controller.firstLoading.value
                ? LoadingAnimationWidget()
                : controller.items.isEmpty
                ? Center(
                    child: Text(
                      AppHelper.translate('no_users_found').toSentenceCase(),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.all(kSpacing),
                          child: _buildUserList(),
                        ),
                      ),
                      _buildPaginationControls(),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChips() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: kSpacing / 2),
      child: Obx(
        () => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _buildFilterChip('all', 'All'),
              _buildFilterChip('teacher', 'Teacher'),
              _buildFilterChip('student', 'Student'),
              _buildFilterChip('parent', 'Parent'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: FilterChip(
        backgroundColor: Theme.of(context).cardColor,
        showCheckmark: false,
        selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
        labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
          fontSize: 13,
          color: _selectedFilter.value == value ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
        label: Text(label.toSentenceCase()),
        selected: _selectedFilter.value == value,
        onSelected: (selected) {
          if (selected) _updateFilter(value);
        },
      ),
    );
  }

  Widget searchWidget() => SizedBox(
    height: 38,
    child: TextField(
      controller: _searchTextController,
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        bgColor: Theme.of(context).canvasColor,
        hintText: AppHelper.translate('search_here').toSentenceCase(),
        borderRadius: 30,
        prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        suffixIcon: IconButton(
          onPressed: () {
            _searchTextController.clear();
            controller.searchText.clear();
            controller.refreshData();
          },
          icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        ),
      ),
    ),
  );

  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodyMedium;
    return Wrap(
      spacing: kSpacing,
      children: [
        DynamicButton(
          onTap: () async {
            final result = await AppRoutes.pushGlobalScreen(child: const UserFormScreen());
            if (result != null) await controller.refreshData();
          },
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white),
              if (!isMobile) ...[
                const SizedBox(width: 4),
                Text(AppHelper.translate('add_new').toTitleCase(), style: body?.copyWith(color: Colors.white, fontSize: 13)),
              ],
            ],
          ),
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
        ),
        DynamicButton(
          onTap: () async {
            final result = await AppRoutes.pushGlobalScreen(child: const UserBulkImportScreen());
            if (result != null) await controller.refreshData();
          },
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Remix.file_excel_2_line, color: Colors.white),
              if (!isMobile) ...[
                const SizedBox(width: 4),
                Text(AppHelper.translate('bulk_import').toTitleCase(), style: body?.copyWith(color: Colors.white, fontSize: 13)),
              ],
            ],
          ),
          backgroundColor: Colors.blueAccent,
          hoverColor: Colors.blueAccent.withOpacity(0.8),
        ),

        Obx(
          () => controller.selectedUsers.isNotEmpty
              ? DynamicButton(
                  isLoading: controller.isBulkDeleting.value,
                  onTap: () => _showBulkDeleteDialog(),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Remix.delete_bin_4_line, color: Colors.white),
                      const SizedBox(width: 4),
                      Text(
                        '${controller.selectedUsers.length} ${AppHelper.translate('selected').toTitleCase()}',
                        style: body?.copyWith(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  backgroundColor: Colors.redAccent,
                  hoverColor: Colors.redAccent.withOpacity(0.8),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }

  Widget _buildUserList() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: controller.items.asMap().entries.map((entry) {
        final index = entry.key;
        final user = entry.value;
        final isSelected = controller.selectedUsers.contains(user.id);
        final canSelect = controller.selectedUsers.length < controller.maxSelection || isSelected;
        return Container(
          key: ValueKey(user.id),
          margin: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: kSpacing / 2),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(5),
            border: Border.all(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Checkbox(
                value: isSelected,
                onChanged: canSelect ? (v) => controller.toggleSelection(user.id!) : null,
                side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
              ImageWidget(
                imageUrl: user.image ?? '',
                width: 45,
                height: 45,
                initial: AppHelper.getInitials(user.name),
                bgColor: AppHelper.getBgImageColor(user.id),
                borderRadius: 45,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.name ?? AppHelper.translate('unknown'),

                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        color: user.status == UserStatus.active ? Colors.green.withOpacity(0.1) : Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: user.status == UserStatus.active ? Colors.green : Colors.red,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            user.status == UserStatus.active ? Icons.check_circle : Icons.cancel_outlined,
                            size: 14,
                            color: user.status == UserStatus.active ? Colors.green : Colors.red,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            AppHelper.translate(user.role ?? '').toSentenceCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w400, color: user.status == UserStatus.active ? Colors.green : Colors.red, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                onSelected: (value) {
                  if (value == 'view') {
                    if (user.role == 'student') {
                      AppRoutes.pushGlobalScreen(child: StudentProfileScreen(userData: user));
                    } else if (user.role == 'teacher') {
                      AppRoutes.pushGlobalScreen(child: TeacherProfileScreen(userData: user));
                    } else if (user.role == 'parent') {
                      AppRoutes.pushGlobalScreen(child: ParentProfileScreen(userData: user));
                    }
                  } else if (value == 'edit') {
                    AppRoutes.pushGlobalScreen(child: UserFormScreen(user: user)).then((result) {
                      if (result != null) controller.refreshData();
                    });
                  } else if (value == 'delete') {
                    AppDialog.show(
                      context: context,
                      title: AppHelper.translate('delete_confirmation').toSentenceCase(),
                      content: AppHelper.translate('delete_item_confirmation').toSentenceCase(),
                      confirmText: AppHelper.translate('yes').toSentenceCase(),
                      cancelText: AppHelper.translate('cancel').toSentenceCase(),
                      onConfirm: () async {
                        await controller.deleteData(data: user, context: context);
                        await controller.refreshData();
                      },
                    );
                  }
                },
                itemBuilder: (context) {
                  final currentUser = Get.find<UserController>().userData.value;
                  List<PopupMenuItem<String>> items = [];
                  if (['student', 'teacher', 'parent'].contains(user.role)) {
                    items.add(
                      PopupMenuItem(
                        value: 'view',
                        child: Row(
                          children: [
                            const Icon(Remix.user_6_line, size: 20, color: Colors.blue),
                            const SizedBox(width: 8),
                            Text(AppHelper.translate('view_profile').toSentenceCase()),
                          ],
                        ),
                      ),
                    );
                  }
                  if (currentUser?.role == 'admin') {
                    items.addAll([
                      PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            const Icon(Remix.pencil_line, size: 20, color: Colors.orange),
                            const SizedBox(width: 8),
                            Text(AppHelper.translate('edit_user').toSentenceCase()),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            const Icon(Remix.delete_bin_4_line, size: 20, color: Colors.red),
                            const SizedBox(width: 8),
                            Text(AppHelper.translate('delete_user').toSentenceCase()),
                          ],
                        ),
                      ),
                    ]);
                  }
                  return items;
                },
                icon: Icon(EvaIcons.moreVertical, size: 22, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPaginationControls() {
    return Obx(
      () => Padding(
        padding: const EdgeInsets.symmetric(horizontal: kSpacing),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Page ${controller.currentPage.value} of ${controller.totalPages.value} (${controller.totalItems.value})',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
            ),

            Row(
              children: [
                IconButton(
                  icon: const Icon(EvaIcons.arrowLeftOutline),
                  onPressed: controller.currentPage.value > 1 ? controller.previousPage : null,
                ),
                IconButton(
                  icon: const Icon(EvaIcons.arrowRightOutline),
                  onPressed: controller.hasMorePages.value ? controller.nextPage : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showBulkDeleteDialog() {
    AppDialog.show(
      context: context,
      title: AppHelper.translate('delete_selected').toTitleCase(),
      content: AppHelper.translate('bulk_delete_confirmation', args: [controller.selectedUsers.length.toString()]).toSentenceCase(),
      confirmText: AppHelper.translate('delete').toTitleCase(),
      cancelText: AppHelper.translate('cancel').toTitleCase(),
      onConfirm: () async {
        await controller.bulkDeleteSelected(context);
      },
    );
  }
}
