import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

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
        return const Color(0xFF23C16B);
      case 'DRAFT':
        return Colors.grey.shade600;
      case 'ARCHIVED':
        return const Color(0xFFF6C23E);
      case 'ONGOING':
        return const Color(0xFF5B8DEF);
      default:
        return const Color(0xFFE56A63);
    }
  }

  Color _getTypeColor(String type) {
    if (type.toUpperCase().contains('MID')) return const Color(0xFF5B8DEF);
    if (type.toUpperCase().contains('FINAL')) return const Color(0xFFE56A63);
    return const Color(0xFF23C16B);
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildLayout(isMobile: true),
      desktopBuilder: (context, constraints) => _buildLayout(isMobile: false),
    );
  }

  // --- UNIFIED LAYOUT ---
  Widget _buildLayout({required bool isMobile}) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color scaffoldBg = Theme.of(context).scaffoldBackgroundColor;
    final Color cardBg = Theme.of(context).cardColor;
    final Color primaryColor = Theme.of(context).primaryColor;
    final Color borderColor = isDark ? Colors.white10 : Colors.grey.shade200;
    final Color textMain = isDark ? Colors.white : Colors.black87;
    final Color textSub = isDark ? Colors.white70 : Colors.grey.shade600;

    return Scaffold(
      backgroundColor: scaffoldBg,
      appBar: AppBar(
        title: Text(
          AppHelper.translate("exam_events_overview"),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: textSub, letterSpacing: 1.5),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        iconTheme: IconThemeData(color: textMain),
        centerTitle: true,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200), // Max Width Wrapper 1200
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isMobile ? 0 : 24),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: borderColor, width: 1),
              boxShadow: [
                if (!isMobile && !isDark) BoxShadow(color: primaryColor.withOpacity(0.05), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Stack(
                children: [
                  CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.all(isMobile ? 16 : 24),
                          child: isMobile
                              ? Column(
                                  children: [
                                    searchWidget(isDark, borderColor),
                                    const SizedBox(height: 12),
                                    SizedBox(width: double.infinity, child: topMenu(isMobile: true)),
                                  ],
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          AppHelper.translate("event_list"),
                                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16, color: textMain),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(AppHelper.translate("manage_exam_events"), style: TextStyle(color: textSub, fontSize: 12)),
                                      ],
                                    ),
                                    Row(
                                      children: [
                                        SizedBox(width: 240, child: searchWidget(isDark, borderColor)),
                                        const SizedBox(width: 12),
                                        topMenu(),
                                      ],
                                    ),
                                  ],
                                ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Divider(height: 1, thickness: 1, color: borderColor),
                      ),
                      SliverToBoxAdapter(child: _buildMainContent(isDesktop: !isMobile)),
                    ],
                  ),

                  // Loading Overlay
                  Obx(() {
                    if (controller.isLoading.value && controller.firstLoading.value) {
                      return Container(
                        color: cardBg.withOpacity(0.8),
                        child: const Center(child: CupertinoActivityIndicator()),
                      );
                    }
                    return const SizedBox.shrink();
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- MODERN SEARCH WIDGET ---
  Widget searchWidget(bool isDark, Color borderColor) => SizedBox(
    height: 40,
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: AppDecoration.inputTextStyle(context)?.copyWith(fontSize: 12),
      decoration:
          AppDecoration.customInputDecoration(
            context,
            hintText: "Search event...",
            bgColor: isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF9FAFB),
            borderRadius: 8,
            prefixIcon: Icon(Remix.search_line, size: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
            suffixIcon: ValueListenableBuilder<TextEditingValue>(
              valueListenable: _searchTextController,
              builder: (context, value, child) {
                return value.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(Remix.close_circle_fill, size: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
                        onPressed: () {
                          _searchTextController.clear();
                          controller.searchQuery.value = '';
                          controller.updateDisplayItems();
                        },
                      )
                    : const SizedBox.shrink();
              },
            ),
          ).copyWith(
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
            hintStyle: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), fontSize: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: borderColor),
            ),
          ),
    ),
  );

  // --- TOP MENU BUTTONS ---
  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;

    return DynamicButton(
      onTap: () async {
        final result = await AppRoutes.pushGlobalScreen(child: const OnlineExamEventFormScreen());
        if (result != null) await controller.refreshData();
      },
      backgroundColor: primary,
      hoverColor: primary.withOpacity(0.85),
      borderRadius: BorderRadius.circular(8),
      minimumSize: const Size(40, 40),
      builder: (isHovered) => Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Remix.add_line, color: Colors.white, size: 16),
          if (!isMobile) ...[
            const SizedBox(width: 6),
            Text(
              AppHelper.translate("new_event"),
              style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ],
      ),
    );
  }

  // --- MAIN CONTENT AREA ---
  Widget _buildMainContent({bool isDesktop = false}) {
    return Obx(() {
      if (controller.displayItems.isEmpty && !controller.firstLoading.value) {
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const SizedBox(height: 80),
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.05), shape: BoxShape.circle),
                child: Icon(Remix.calendar_event_line, size: 48, color: Theme.of(context).primaryColor.withOpacity(0.4)),
              ),
              const SizedBox(height: 16),
              Text(
                AppHelper.translate("no_exam_events_found"),
                style: TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
            ],
          ),
        );
      }

      return Padding(
        padding: EdgeInsets.fromLTRB(isDesktop ? 24 : 16, 0, isDesktop ? 24 : 16, 100),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (isDesktop && controller.displayItems.isNotEmpty) _buildDesktopTableHeader(),

            ListView.separated(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: controller.displayItems.length,
              separatorBuilder: (context, index) => const SizedBox(height: 8),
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
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(8),
                  minimumSize: const Size(120, 40),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (controller.isLoading.value) LoadingAnimationWidget() else Icon(Remix.arrow_down_line, size: 16, color: Theme.of(context).primaryColor),
                      const SizedBox(width: 6),
                      Text(
                        controller.isLoading.value ? "Loading..." : "Load More",
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).primaryColor),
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
    final style = TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4), letterSpacing: 1.2);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Row(
        children: [
          Expanded(flex: 3, child: Text(AppHelper.translate("event_details"), style: style)),
          Expanded(flex: 2, child: Text(AppHelper.translate("dates_label"), style: style)),
          Expanded(flex: 1, child: Text(AppHelper.translate("status_label"), style: style)),
          SizedBox(
            width: 120,
            child: Align(
              alignment: Alignment.centerRight,
              child: Text(AppHelper.translate("actions_label"), style: style),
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
    final borderColor = Theme.of(context).brightness == Brightness.dark ? Colors.white10 : Colors.grey.shade200;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          // 1. EVENT DETAILS
          Expanded(
            flex: 3,
            child: Row(
              children: [
                _buildThumbnail(42),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: onSurface),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: typeColor.withOpacity(0.08),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              event.type.toUpperCase(),
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: typeColor, letterSpacing: 0.5),
                            ),
                          ),
                          Text(
                            'Year: ${event.academicYear} • Sem ${event.semester}',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: onSurface.withOpacity(0.5)),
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
                  Icon(Remix.calendar_event_line, size: 14, color: onSurface.withOpacity(0.4)),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      '${dateFormat.format(event.startDate)}  -  ${dateFormat.format(event.endDate)}',
                      style: TextStyle(color: onSurface.withOpacity(0.8), fontSize: 11, fontWeight: FontWeight.w500),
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  event.status.toUpperCase(),
                  style: TextStyle(color: statusColor, fontSize: 9, fontWeight: FontWeight.w700, letterSpacing: 0.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),

          // 4. ACTIONS
          SizedBox(
            width: 120,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                _buildActionButton(
                  icon: Remix.stack_line,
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
                  icon: Remix.edit_2_line,
                  color: const Color(0xFFF6C23E),
                  tooltip: AppHelper.translate('edit').toTitleCase(),
                  onTap: () {
                    AppRoutes.pushGlobalScreen(child: OnlineExamEventFormScreen(eventId: event.id));
                  },
                ),
                const SizedBox(width: 8),
                _buildActionButton(
                  icon: Remix.delete_bin_line,
                  color: const Color(0xFFE56A63),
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
    final borderColor = Theme.of(context).brightness == Brightness.dark ? Colors.white10 : Colors.grey.shade200;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildThumbnail(42),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: onSurface),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(color: typeColor.withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
                          child: Text(
                            event.type.toUpperCase(),
                            style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: typeColor, letterSpacing: 0.5),
                          ),
                        ),
                        Text(
                          'Year: ${event.academicYear} • Sem ${event.semester}',
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: onSurface.withOpacity(0.5)),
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
                  icon: Icon(Remix.more_2_fill, color: onSurface.withOpacity(0.4), size: 18),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
                    _buildPopupItem(Remix.stack_line, 'view_exams', primary),
                    _buildPopupItem(Remix.edit_2_line, 'edit', const Color(0xFFF6C23E)),
                    PopupMenuItem<String>(
                      enabled: false,
                      height: 10,
                      padding: EdgeInsets.zero,
                      child: Divider(height: 1, thickness: 1, color: borderColor),
                    ),
                    _buildPopupItem(Remix.delete_bin_line, 'delete', const Color(0xFFE56A63)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Info Box Mobile
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppHelper.translate("dates_label"),
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: onSurface.withOpacity(0.4), letterSpacing: 1),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: onSurface),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      AppHelper.translate("status_label"),
                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: onSurface.withOpacity(0.4), letterSpacing: 1),
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: statusColor.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        event.status.toUpperCase(),
                        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: statusColor, letterSpacing: 0.5),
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

  // --- HELPER: THUMBNAIL ---
  Widget _buildThumbnail(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: Icon(Remix.calendar_event_line, color: Theme.of(context).primaryColor, size: size * 0.45),
      ),
    );
  }

  // --- HELPER: ACTION BUTTON ---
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
            padding: const EdgeInsets.all(6),
            child: Icon(icon, size: 16, color: color),
          ),
        ),
      ),
    );
  }

  // --- HELPER: POPUP ITEM ---
  PopupMenuItem<String> _buildPopupItem(IconData icon, String labelKey, Color iconColor) {
    return PopupMenuItem<String>(
      value: labelKey == 'view_exams' ? 'exams' : labelKey,
      height: 40,
      child: Row(
        children: [
          Icon(icon, size: 16, color: iconColor),
          const SizedBox(width: 10),
          Text(
            AppHelper.translate(labelKey).toTitleCase(),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: iconColor),
          ),
        ],
      ),
    );
  }
}
