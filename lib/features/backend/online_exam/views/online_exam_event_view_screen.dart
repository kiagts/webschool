// online_exam_event_view_screen.dart
import 'dart:async';

import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/utils/services/academy_service.dart';

import '../controllers/online_exam_event_view_controller.dart';

class OnlineExamEventViewScreen extends StatefulWidget {
  const OnlineExamEventViewScreen({super.key});

  @override
  State<OnlineExamEventViewScreen> createState() => _OnlineExamEventViewScreenState();
}

class _OnlineExamEventViewScreenState extends State<OnlineExamEventViewScreen> {
  late OnlineExamEventViewController controller;
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  // State untuk kontrol search animasi di mobile
  final RxBool _isSearchExpanded = false.obs;

  @override
  void initState() {
    super.initState();
    controller = Get.put(OnlineExamEventViewController(context: context));
    _searchTextController = TextEditingController();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchTextController.dispose();
    Get.delete<OnlineExamEventViewController>();
    super.dispose();
  }

  void _onSearchTextChanged(String text) {
    _debounceTimer?.cancel();
    controller.searchQuery.value = text;
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      controller.updateDisplayItems();
    });
  }

  int _getCrossAxisCount(BuildContext context, bool isMobile) {
    double width = MediaQuery.of(context).size.width;
    if (!isMobile && width >= 1100) return 3;
    if (width >= 650) return 2;
    return 1;
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'ONGOING':
        return const Color(0xFF34D399); // Soft Mint
      case 'UPCOMING':
        return const Color(0xFFFBBF24); // Soft Amber
      case 'FINISHED':
        return const Color(0xFF9CA3AF); // Soft Gray
      default:
        return const Color(0xFF818CF8); // Soft Indigo
    }
  }

  Color _getTypeColor(String type) {
    final t = type.toUpperCase();
    if (t.contains('MID') || t.contains('UTS')) return const Color(0xFF818CF8);
    if (t.contains('FINAL') || t.contains('UAS')) return const Color(0xFFE56A63);
    if (t.contains('TRY')) return const Color(0xFF38BDF8);
    return const Color(0xFFA78BFA);
  }

  void _showClassesBottomSheet(BuildContext context, List<String> classIds) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.5,
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: theme.dividerColor.withOpacity(0.3), borderRadius: BorderRadius.circular(10)),
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Icon(EvaIcons.inboxOutline, color: theme.colorScheme.primary, size: 18),
                  const SizedBox(width: 10),
                  Text(AppHelper.translate("participating_classes"), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600, fontSize: 14)),
                ],
              ),
              const SizedBox(height: 16),
              Divider(color: theme.dividerColor.withOpacity(0.06), height: 1),
              Expanded(
                child: classIds.isEmpty
                    ? Center(
                        child: Text(AppHelper.translate("no_classes_assigned"), style: TextStyle(color: theme.disabledColor, fontSize: 12)),
                      )
                    : FutureBuilder<List<ClassroomModel>>(
                        future: AcademyService.getClassroomByListId(classIds),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: LoadingAnimationWidget());
                          if (snapshot.hasError) {
                            return Center(
                              child: Text(AppHelper.translate("failed_to_load_classes"), style: TextStyle(color: theme.colorScheme.error, fontSize: 12)),
                            );
                          }
                          List<ClassroomModel> classes = snapshot.data ?? [];
                          classes.sort((a, b) {
                            int codeCompare = (a.code ?? '').toLowerCase().compareTo((b.code ?? '').toLowerCase());
                            if (codeCompare != 0) return codeCompare;
                            return (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase());
                          });

                          return ListView.separated(
                            physics: const BouncingScrollPhysics(),
                            padding: const EdgeInsets.only(bottom: 30, top: 16),
                            itemCount: classes.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: theme.cardColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(color: theme.primaryColor.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
                                      child: Icon(EvaIcons.inboxOutline, size: 14, color: theme.primaryColor),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(classes[index].name ?? 'Unknown Class', style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w500, fontSize: 12)),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bool isMobile = !ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackgroundColor,
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          border: isMobile ? null : Border.all(color: theme.dividerColor.withOpacity(0.06)),
          boxShadow: isMobile ? [] : [BoxShadow(color: theme.shadowColor.withOpacity(0.02), blurRadius: 15, offset: const Offset(0, -2))],
        ),
        child: ClipRRect(
          borderRadius: isMobile ? BorderRadius.zero : const BorderRadius.vertical(top: Radius.circular(24)),
          child: Container(
            color: theme.cardColor,
            child: RefreshIndicator(
              onRefresh: controller.fetchStudentEvents,
              color: theme.primaryColor,
              backgroundColor: theme.cardColor,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(isMobile ? 16 : 24, 16, isMobile ? 16 : 24, 20),
                      child: isMobile ? _buildMobileHeader() : _buildDesktopHeader(),
                    ),
                  ),
                  Obx(() {
                    if (controller.isLoading.value) {
                      return const SliverToBoxAdapter(
                        child: Padding(padding: EdgeInsets.all(40), child: LoadingAnimationWidget()),
                      );
                    }

                    if (controller.displayItems.isEmpty) {
                      return SliverToBoxAdapter(child: _buildEmptyState());
                    }

                    return SliverPadding(
                      padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 24),
                      sliver: SliverToBoxAdapter(
                        child: MasonryGridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(), // Scroll di-handle CustomScrollView
                          crossAxisCount: _getCrossAxisCount(context, isMobile),
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 16,
                          padding: EdgeInsets.zero,
                          itemCount: controller.displayItems.length,
                          itemBuilder: (context, index) {
                            return _buildModernListCard(controller.displayItems[index]);
                          },
                        ),
                      ),
                    );
                  }),
                  const SliverToBoxAdapter(child: SizedBox(height: 40)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // === HEADERS ===

  Widget _buildDesktopHeader() {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppHelper.translate('exam_events').toTitleCase(),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
              ),
              const SizedBox(height: 4),
              Text(AppHelper.translate("view_scheduled_exam_events"), style: TextStyle(fontSize: 12, color: theme.disabledColor)),
            ],
          ),
        ),
        Row(
          children: [
            SizedBox(
              height: 38,
              width: 240,
              child: TextField(
                controller: _searchTextController,
                onChanged: _onSearchTextChanged,
                decoration: AppDecoration.customInputDecoration(
                  context,
                  prefixIcon: Icon(EvaIcons.searchOutline, size: 16, color: theme.disabledColor),
                  suffixIcon: (_searchTextController.text.isNotEmpty)
                      ? InkWell(
                          onTap: () {
                            _searchTextController.clear();
                            controller.searchQuery.value = '';
                            controller.updateDisplayItems();
                          },
                          child: Icon(EvaIcons.closeCircle, size: 14, color: theme.disabledColor),
                        )
                      : null,
                  hintText: AppHelper.translate('search_exams').toSentenceCase(),
                ),
                style: TextStyle(color: theme.colorScheme.onSurface, fontSize: 12),
              ),
            ),
            const SizedBox(width: 12),
            InkWell(
              onTap: controller.fetchStudentEvents,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 38,
                width: 38,
                decoration: BoxDecoration(
                  color: theme.primaryColor.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.primaryColor.withOpacity(0.2)),
                ),
                child: Icon(EvaIcons.refreshOutline, color: theme.primaryColor, size: 18),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileHeader() {
    final theme = Theme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;

    return SizedBox(
      height: 42,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.centerLeft,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      AppHelper.translate('exam_events').toTitleCase(),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                    ),
                    const SizedBox(height: 2),
                    Text(AppHelper.translate("available_exams"), style: TextStyle(fontSize: 11, color: theme.disabledColor)),
                  ],
                ),
              ),
              Row(
                children: [
                  _buildHeaderCircleIconButton(
                    icon: EvaIcons.searchOutline,
                    isActive: controller.searchQuery.value.isNotEmpty,
                    onTap: () => _isSearchExpanded.value = true,
                  ),
                  const SizedBox(width: 4),
                  _buildHeaderCircleIconButton(
                    icon: EvaIcons.refreshOutline,
                    isActive: false,
                    onTap: controller.fetchStudentEvents,
                  ),
                ],
              ),
            ],
          ),

          // Sliding Floating Search
          Obx(() {
            final isExpanded = _isSearchExpanded.value;
            return AnimatedPositioned(
              duration: const Duration(milliseconds: 350),
              curve: Curves.fastOutSlowIn,
              top: 0,
              bottom: 0,
              left: isExpanded ? 0 : screenWidth,
              right: isExpanded ? 0 : -screenWidth,
              child: Container(
                decoration: BoxDecoration(
                  color: theme.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.primaryColor.withOpacity(0.3)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Icon(EvaIcons.searchOutline, size: 16, color: theme.primaryColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: IgnorePointer(
                        ignoring: !isExpanded,
                        child: TextField(
                          controller: _searchTextController,
                          onChanged: _onSearchTextChanged,
                          decoration: InputDecoration(
                            hintText: AppHelper.translate('search_here').toSentenceCase(),
                            border: InputBorder.none,
                            isDense: true,
                            hintStyle: TextStyle(fontSize: 12, color: theme.disabledColor),
                          ),
                          style: TextStyle(fontSize: 12, color: theme.colorScheme.onSurface),
                        ),
                      ),
                    ),
                    if (_searchTextController.text.isNotEmpty)
                      InkWell(
                        onTap: () {
                          _searchTextController.clear();
                          controller.searchQuery.value = '';
                          controller.updateDisplayItems();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(4.0),
                          child: Icon(EvaIcons.closeCircle, size: 16, color: theme.disabledColor),
                        ),
                      ),
                    const SizedBox(width: 8),
                    InkWell(
                      onTap: () {
                        _isSearchExpanded.value = false;
                        FocusScope.of(context).unfocus();
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(4.0),
                        child: Text(
                          AppHelper.translate('cancel'),
                          style: TextStyle(color: theme.primaryColor, fontWeight: FontWeight.w600, fontSize: 12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildHeaderCircleIconButton({required IconData icon, required bool isActive, required VoidCallback onTap}) {
    final theme = Theme.of(context);
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.center,
      children: [
        IconButton(
          onPressed: onTap,
          icon: Icon(icon, color: theme.colorScheme.onSurface, size: 22),
          splashRadius: 20,
          padding: const EdgeInsets.all(6),
          constraints: const BoxConstraints(),
        ),
        if (isActive)
          Positioned(
            top: 4,
            right: 4,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: Colors.redAccent,
                shape: BoxShape.circle,
                border: Border.all(color: theme.scaffoldBackgroundColor, width: 1.5),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState() {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(EvaIcons.calendarOutline, size: 48, color: theme.disabledColor.withOpacity(0.3)),
            const SizedBox(height: 12),
            Text(
              AppHelper.translate("no_exams_scheduled"),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: theme.disabledColor),
            ),
          ],
        ),
      ),
    );
  }

  // === CARD DESIGNS ===

  Widget _buildModernListCard(event) {
    final theme = Theme.of(context);
    final monthFormat = DateFormat('MMM');
    final dayFormat = DateFormat('dd');
    final timeStatus = controller.getEventTimeStatus(event);
    final statusColor = _getStatusColor(timeStatus);
    final typeColor = _getTypeColor(event.type);

    return Container(
      decoration: BoxDecoration(
        color: theme.scaffoldBackgroundColor.withOpacity(0.5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            hoverColor: theme.cardColor.withOpacity(0.4),
            onTap: () => context.push('${AppUrl.onlineExamEvent}/${event.id}'),
            child: Stack(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Date Strip Kiri
                      Container(
                        width: 70,
                        decoration: BoxDecoration(
                          color: theme.primaryColor.withOpacity(0.03),
                          border: Border(right: BorderSide(color: theme.dividerColor.withOpacity(0.04))),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              monthFormat.format(event.startDate).toUpperCase(),
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: statusColor, letterSpacing: 0.5),
                            ),
                            Text(
                              dayFormat.format(event.startDate),
                              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: statusColor, height: 1.2),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Icon(EvaIcons.arrowDownwardOutline, size: 14, color: theme.disabledColor.withOpacity(0.3)),
                            ),
                            Text(
                              monthFormat.format(event.endDate).toUpperCase(),
                              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Colors.redAccent, letterSpacing: 0.5),
                            ),
                            Text(
                              dayFormat.format(event.endDate),
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.redAccent, height: 1.2),
                            ),
                          ],
                        ),
                      ),
                      // Details Kanan
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                event.title,
                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: theme.colorScheme.onSurface.withOpacity(0.9), height: 1.3),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  // Badge Tipe Ujian
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(color: typeColor.withOpacity(0.08), borderRadius: BorderRadius.circular(6)),
                                    child: Text(
                                      event.type.toUpperCase(),
                                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: typeColor),
                                    ),
                                  ),
                                  // Badge Kelas
                                  if (event.targetClassIds != null && event.targetClassIds.isNotEmpty)
                                    InkWell(
                                      borderRadius: BorderRadius.circular(6),
                                      onTap: () => _showClassesBottomSheet(context, event.targetClassIds),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: theme.primaryColor.withOpacity(0.04),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: theme.primaryColor.withOpacity(0.1)),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(EvaIcons.inboxOutline, size: 10, color: theme.primaryColor),
                                            const SizedBox(width: 4),
                                            Text(
                                              '${event.targetClassIds.length} Classes',
                                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: theme.primaryColor),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  // Badge Akademik
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: theme.cardColor,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: theme.dividerColor.withOpacity(0.05)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(EvaIcons.bookOpenOutline, size: 10, color: theme.disabledColor),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${event.academicYear} • Sem ${event.semester}',
                                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w500, color: theme.disabledColor),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Corner Badge Status
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(12)),
                    ),
                    child: Text(
                      timeStatus.toUpperCase(),
                      style: TextStyle(fontSize: 8, fontWeight: FontWeight.w700, color: statusColor, letterSpacing: 0.5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
