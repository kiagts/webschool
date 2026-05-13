import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';

import '../controllers/online_exam_event_list_controller.dart';
import 'online_exam_event_form_screen.dart';
import 'online_exam_list_screen.dart';

class OnlineExamEventListScreen extends StatefulWidget {
  const OnlineExamEventListScreen({super.key});

  @override
  State<OnlineExamEventListScreen> createState() => _OnlineExamEventListScreenState();
}

class _OnlineExamEventListScreenState extends State<OnlineExamEventListScreen> {
  late OnlineExamEventListController controller;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<OnlineExamEventListController>(tag: 'exam_list')) {
      controller = Get.find<OnlineExamEventListController>(tag: 'exam_list');
    } else {
      controller = Get.put(OnlineExamEventListController(context: context), tag: 'exam_list');
    }
    _searchTextController = TextEditingController();
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    controller.searchQuery.value = text;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      controller.updateDisplayItems();
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.isRegistered<OnlineExamEventListController>(tag: 'exam_list')) {
        Get.delete<OnlineExamEventListController>(tag: 'exam_list', force: true);
      }
    });
    super.dispose();
  }

  // --- Design Helpers ---
  Color _getStatusColor(String status) {
    switch (status.toUpperCase()) {
      case 'PUBLISHED':
        return Colors.green;
      case 'DRAFT':
        return Colors.grey.shade600;
      case 'ARCHIVED':
        return Colors.orange;
      case 'ONGOING':
        return Colors.blue;
      default:
        return Colors.purple;
    }
  }

  Color _getTypeColor(String type) {
    if (type.toUpperCase().contains('MID')) return Colors.indigo;
    if (type.toUpperCase().contains('FINAL')) return Colors.pink;
    return Colors.teal;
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
        title: const Text("Exam Events", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
              child: Row(
                children: [
                  Expanded(child: searchWidget()),
                  const SizedBox(width: 8),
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
        title: const Text("Exam Events", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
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
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 24, offset: const Offset(0, -4)),
                ],
              ),
              child: Column(
                children: [
                  // Desktop Header
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              "Online Exams Overview",
                              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              "Manage and organize exam events",
                              style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            SizedBox(width: 260, child: searchWidget()),
                            const SizedBox(width: 16),
                            topMenu(),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.3)),

                  // Main Content
                  Expanded(child: _buildMainContent(isDesktop: true)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- MODERN SEARCH WIDGET ---
  Widget searchWidget() => SizedBox(
    height: 40,
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: const TextStyle(fontSize: 13),
      decoration: InputDecoration(
        hintText: "Search event...",
        hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 13),
        prefixIcon: Icon(EvaIcons.searchOutline, size: 18, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        filled: true,
        fillColor: Theme.of(context).scaffoldBackgroundColor,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).dividerColor.withOpacity(0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Theme.of(context).primaryColor.withOpacity(0.5)),
        ),
        suffixIcon: _searchTextController.text.isNotEmpty
            ? IconButton(
                icon: Icon(EvaIcons.closeCircle, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                onPressed: () {
                  _searchTextController.clear();
                  controller.searchQuery.value = '';
                  controller.updateDisplayItems();
                },
              )
            : null,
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
        DynamicButton(
          onTap: () async {
            final result = await AppRoutes.pushGlobalScreen(child: const OnlineExamEventFormScreen());
            if (result != null) await controller.refreshData();
          },
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
          borderRadius: BorderRadius.circular(12),
          minimumSize: const Size(40, 40),
          builder: (isHovered) => Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(EvaIcons.plus, color: Colors.white, size: 18),
              if (!isMobile) ...[
                const SizedBox(width: 6),
                Text(
                  "New Event",
                  style: body?.copyWith(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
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
      if (controller.isLoading.value && controller.firstLoading.value) {
        return const Center(child: LoadingAnimationWidget());
      }

      if (controller.displayItems.isEmpty) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 40),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Theme.of(context).primaryColor.withOpacity(0.05),
                  shape: BoxShape.circle,
                ),
                child: Icon(EvaIcons.calendarOutline, size: 48, color: Theme.of(context).primaryColor.withOpacity(0.5)),
              ),
              const SizedBox(height: 16),
              Text(
                "No Exam Events found.",
                style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6)),
              ),
            ],
          ),
        );
      }

      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, 100),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isDesktop) _buildDesktopTableHeader(),

            ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.displayItems.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final event = controller.displayItems[index];
                return isDesktop ? _buildDesktopRow(event) : _buildMobileRow(event);
              },
            ),

            const SizedBox(height: 24),

            // INFINITE PAGINATION LOAD MORE BUTTON
            if (controller.hasMorePages.value)
              Center(
                child: DynamicButton(
                  onTap: controller.isLoading.value
                      ? null
                      : () {
                          SchedulerBinding.instance.addPostFrameCallback((_) {
                            controller.loadMore();
                          });
                        },
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (controller.isLoading.value)
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Theme.of(context).primaryColor),
                        )
                      else
                        Icon(EvaIcons.arrowDownwardOutline, size: 16, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 8),
                      Text(
                        controller.isLoading.value ? "Loading..." : "Load More",
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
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

  // --- DESKTOP TABLE HEADER ---
  Widget _buildDesktopTableHeader() {
    final style = TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), letterSpacing: 1.2);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
        children: [
          Expanded(flex: 3, child: Text('EVENT DETAILS', style: style)),
          Expanded(flex: 2, child: Text('DATES', style: style)),
          Expanded(flex: 1, child: Text('STATUS', style: style)),
          SizedBox(
            width: 140,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text('ACTIONS', style: style),
            ),
          ),
        ],
      ),
    );
  }

  // --- DESKTOP ROW ---
  Widget _buildDesktopRow(event) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final primary = Theme.of(context).primaryColor;
    final dateFormat = DateFormat('dd MMM yyyy');
    final statusColor = _getStatusColor(event.status);
    final typeColor = _getTypeColor(event.type);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
      ),
      child: Row(
        children: [
          // 1. EVENT DETAILS
          Expanded(
            flex: 3,
            child: Row(
              children: [
                _buildThumbnail(52),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 8,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: typeColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              event.type.toUpperCase(),
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: typeColor, letterSpacing: 0.5),
                            ),
                          ),
                          Text(
                            'Year: ${event.academicYear} • Sem ${event.semester}',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: onSurface.withOpacity(0.5)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 2. DATES
          Expanded(
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(EvaIcons.calendarOutline, size: 14, color: onSurface.withOpacity(0.4)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${dateFormat.format(event.startDate)}  -  ${dateFormat.format(event.endDate)}',
                      style: TextStyle(color: onSurface.withOpacity(0.8), fontSize: 12, fontWeight: FontWeight.w600),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. STATUS BADGE
          Expanded(
            flex: 1,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  event.status.toUpperCase(),
                  style: TextStyle(color: statusColor, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),

          // 4. ACTIONS
          SizedBox(
            width: 140,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildActionButton(
                  icon: EvaIcons.layersOutline,
                  color: primary,
                  tooltip: 'View Exams',
                  onTap: () {
                    AppRoutes.pushGlobalScreen(
                      child: OnlineExamListScreen(eventId: event.id, eventTitle: event.title),
                    );
                  },
                ),
                const SizedBox(width: 8),
                _buildActionButton(
                  icon: EvaIcons.editOutline,
                  color: Colors.orange,
                  tooltip: AppHelper.translate('edit').toTitleCase(),
                  onTap: () {
                    AppRoutes.pushGlobalScreen(child: OnlineExamEventFormScreen(eventId: event.id));
                  },
                ),
                const SizedBox(width: 8),
                _buildActionButton(
                  icon: EvaIcons.trashOutline,
                  color: Colors.redAccent,
                  tooltip: AppHelper.translate('delete').toTitleCase(),
                  onTap: () async {
                    await controller.deleteEvent(event.id, context);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- MOBILE ROW ---
  Widget _buildMobileRow(event) {
    final onSurface = Theme.of(context).colorScheme.onSurface;
    final primary = Theme.of(context).primaryColor;
    final dateFormat = DateFormat('dd MMM yyyy');
    final statusColor = _getStatusColor(event.status);
    final typeColor = _getTypeColor(event.type);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildThumbnail(52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(color: typeColor.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                          child: Text(
                            event.type.toUpperCase(),
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: typeColor),
                          ),
                        ),
                        Text(
                          'Year: ${event.academicYear} • Sem ${event.semester}',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: onSurface.withOpacity(0.5)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // Modern Soft Menu Popup
              Theme(
                data: Theme.of(context).copyWith(
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                ),
                child: PopupMenuButton<String>(
                  icon: Icon(EvaIcons.moreVerticalOutline, color: onSurface.withOpacity(0.4)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 4,
                  offset: const Offset(0, 30),
                  onSelected: (value) async {
                    if (value == 'exams') {
                      AppRoutes.pushGlobalScreen(
                        child: OnlineExamListScreen(eventId: event.id, eventTitle: event.title),
                      );
                    } else if (value == 'edit') {
                      AppRoutes.pushGlobalScreen(child: OnlineExamEventFormScreen(eventId: event.id));
                    } else if (value == 'delete') {
                      await controller.deleteEvent(event.id, context);
                    }
                  },
                  itemBuilder: (BuildContext context) => [
                    _buildPopupItem(EvaIcons.layersOutline, 'view_exams', primary),
                    _buildPopupItem(EvaIcons.editOutline, 'edit', Colors.orange),

                    // Soft Divider
                    PopupMenuItem<String>(
                      enabled: false,
                      height: 10,
                      padding: EdgeInsets.zero,
                      child: Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.05)),
                    ),

                    _buildPopupItem(EvaIcons.trashOutline, 'delete', Colors.redAccent),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Info Box Mobile
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Dates
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "DATES",
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: onSurface.withOpacity(0.4), letterSpacing: 1),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}',
                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                // Status
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      "STATUS",
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: onSurface.withOpacity(0.4), letterSpacing: 1),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        event.status.toUpperCase(),
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: statusColor),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- HELPER: THUMBNAIL (Soft Calendar Icon) ---
  Widget _buildThumbnail(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Center(
        child: Icon(EvaIcons.calendarOutline, color: Theme.of(context).primaryColor, size: size * 0.5),
      ),
    );
  }

  // --- HELPER: ACTION BUTTON (Untuk Desktop) ---
  Widget _buildActionButton({required IconData icon, required Color color, required String tooltip, required VoidCallback onTap}) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          hoverColor: color.withOpacity(0.15),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }

  // --- HELPER: POPUP ITEM ---
  PopupMenuItem<String> _buildPopupItem(IconData icon, String labelKey, Color iconColor) {
    return PopupMenuItem<String>(
      value: labelKey == 'view_exams' ? 'exams' : labelKey,
      child: Row(
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 12),
          Text(
            AppHelper.translate(labelKey).toTitleCase(),
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: iconColor == Colors.redAccent ? Colors.redAccent : null),
          ),
        ],
      ),
    );
  }
}
