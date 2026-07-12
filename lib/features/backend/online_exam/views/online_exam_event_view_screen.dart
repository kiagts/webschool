import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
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

  // Pastel Color Palette Harmony matching PackageListPage
  final Color _bgScaffold = const Color(0xFFF8F9FA);
  final Color _tableHeaderBg = const Color(0xFFF1F4F8);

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

  int _getCrossAxisCount(BuildContext context) {
    double width = MediaQuery.of(context).size.width;
    if (width >= 1100) return 3;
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
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.5,
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing, kSpacing, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Icon(EvaIcons.inboxOutline, color: Theme.of(context).primaryColor, size: 20),
                  const SizedBox(width: 10),
                  Text(
                    "Participating Classes",
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Divider(color: Theme.of(context).dividerColor.withOpacity(0.1)),
              Expanded(
                child: classIds.isEmpty
                    ? Center(
                        child: Text(
                          "No classes assigned to this event.",
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
                        ),
                      )
                    : FutureBuilder<List<ClassroomModel>>(
                        future: AcademyService.getClassroomByListId(classIds),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: LoadingAnimationWidget());
                          }
                          if (snapshot.hasError) {
                            return Center(
                              child: Text(
                                "Failed to load classes.",
                                style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 13),
                              ),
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
                            padding: const EdgeInsets.only(bottom: 30, top: 8),
                            itemCount: classes.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final classroom = classes[index];
                              return Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).cardColor,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04)),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: Theme.of(context).primaryColor.withOpacity(0.06),
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(EvaIcons.inboxOutline, size: 14, color: Theme.of(context).primaryColor),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        classroom.name ?? 'Unknown Class',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w500,
                                          fontSize: 13,
                                        ),
                                      ),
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
    final bool isMobile = MediaQuery.of(context).size.width < 800;

    return Scaffold(
      backgroundColor: Colors.transparent, // Fluid integration with BackendWrapper
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: 20),

          // === HEADER & SEARCH AREA ===
          isMobile ? _buildMobileHeader() : _buildDesktopHeader(),
          const SizedBox(height: 20),

          // === MAIN CARD LIST CONTAINER ===
          Expanded(
            child: Obx(() {
              if (controller.isLoading.value) {
                return const LoadingAnimationWidget();
              }

              return Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200, width: 1.5),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: controller.displayItems.isEmpty
                      ? Center(
                          child: Text(
                            'No exams scheduled',
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade400),
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: controller.fetchStudentEvents,
                          color: Theme.of(context).primaryColor,
                          backgroundColor: Colors.white,
                          child: MasonryGridView.count(
                            crossAxisCount: _getCrossAxisCount(context),
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(16),
                            itemCount: controller.displayItems.length,
                            itemBuilder: (context, index) {
                              return _buildModernListCard(controller.displayItems[index]);
                            },
                          ),
                        ),
                ),
              );
            }),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildDesktopHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Online Exam Events',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.black87),
            ),
            const SizedBox(height: 2),
            Text('View and manage scheduled exam events', style: TextStyle(fontSize: 12, color: Colors.grey.shade500)),
          ],
        ),
        Row(
          children: [
            _buildSearchField(width: 240),
            const SizedBox(width: 12),
            _buildRefreshButton(),
          ],
        ),
      ],
    );
  }

  Widget _buildMobileHeader() {
    return Row(
      children: [
        Expanded(child: _buildSearchField()),
        const SizedBox(width: 12),
        _buildRefreshButton(),
      ],
    );
  }

  Widget _buildSearchField({double? width}) {
    return SizedBox(
      width: width,
      height: 40,
      child: TextField(
        controller: _searchTextController,
        onChanged: _onSearchTextChanged,
        style: const TextStyle(fontSize: 13, color: Colors.black87),
        decoration:
            AppDecoration.customInputDecoration(
              context,
              hintText: AppHelper.translate('search_exams').toSentenceCase(),
              prefixIcon: Icon(EvaIcons.searchOutline, size: 16, color: Colors.grey.shade400),
              borderRadius: 8,
              bgColor: Colors.white,
            ).copyWith(
              isDense: true,
              suffixIcon: _searchTextController.text.isNotEmpty
                  ? IconButton(
                      icon: Icon(EvaIcons.closeCircle, size: 16, color: Colors.grey.shade400),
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
  }

  Widget _buildRefreshButton() {
    return SizedBox(
      height: 40,
      width: 40,
      child: Material(
        color: _tableHeaderBg,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: controller.fetchStudentEvents,
          child: Icon(EvaIcons.refreshOutline, color: Theme.of(context).primaryColor, size: 18),
        ),
      ),
    );
  }

  Widget _buildModernListCard(event) {
    final monthFormat = DateFormat('MMM');
    final dayFormat = DateFormat('dd');
    final timeStatus = controller.getEventTimeStatus(event);
    final statusColor = _getStatusColor(timeStatus);
    final typeColor = _getTypeColor(event.type);

    return Container(
      decoration: BoxDecoration(
        color: _bgScaffold,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => context.push('${AppUrl.onlineExamEvent}/${event.id}'),
            child: Stack(
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        width: 65,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50.withOpacity(0.5),
                          border: Border(right: BorderSide(color: Colors.grey.shade200)),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              monthFormat.format(event.startDate).toUpperCase(),
                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: statusColor, letterSpacing: 0.5),
                            ),
                            Text(
                              dayFormat.format(event.startDate),
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: statusColor, height: 1.2),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Icon(EvaIcons.arrowDownwardOutline, size: 12, color: Colors.grey.shade300),
                            ),
                            Text(
                              monthFormat.format(event.endDate).toUpperCase(),
                              style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: Colors.redAccent, letterSpacing: 0.5),
                            ),
                            Text(
                              dayFormat.format(event.endDate),
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Colors.redAccent, height: 1.2),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 16, 12, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                event.title,
                                style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: Colors.black87, height: 1.3),
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                    decoration: BoxDecoration(color: typeColor.withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
                                    child: Text(
                                      event.type.toUpperCase(),
                                      style: TextStyle(fontSize: 9, fontWeight: FontWeight.w600, color: typeColor),
                                    ),
                                  ),
                                  if (event.targetClassIds != null && event.targetClassIds.isNotEmpty)
                                    InkWell(
                                      borderRadius: BorderRadius.circular(4),
                                      onTap: () => _showClassesBottomSheet(context, event.targetClassIds),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context).primaryColor.withOpacity(0.04),
                                          borderRadius: BorderRadius.circular(4),
                                          border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.1)),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(EvaIcons.inboxOutline, size: 10, color: Theme.of(context).primaryColor),
                                            const SizedBox(width: 4),
                                            Text(
                                              '${event.targetClassIds.length} Classes',
                                              style: TextStyle(fontSize: 9, fontWeight: FontWeight.w500, color: Theme.of(context).primaryColor),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(color: Colors.grey.shade200),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(EvaIcons.bookOpenOutline, size: 10, color: Colors.grey.shade500),
                                        const SizedBox(width: 4),
                                        Text(
                                          '${event.academicYear} • Sem ${event.semester}',
                                          style: TextStyle(fontSize: 9, fontWeight: FontWeight.w500, color: Colors.grey.shade600),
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
                Positioned(
                  top: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.08),
                      borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(8)),
                    ),
                    child: Text(
                      timeStatus.toUpperCase(),
                      style: TextStyle(fontSize: 8, fontWeight: FontWeight.w600, color: statusColor, letterSpacing: 0.3),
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
