import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

import '../controllers/online_exam_event_detail_controller.dart';

class OnlineExamEventDetailScreen extends StatefulWidget {
  final String eventId;
  const OnlineExamEventDetailScreen({super.key, required this.eventId});

  @override
  State<OnlineExamEventDetailScreen> createState() => _OnlineExamEventDetailScreenState();
}

class _OnlineExamEventDetailScreenState extends State<OnlineExamEventDetailScreen> {
  late OnlineExamEventDetailController controller;
  final dateFormat = DateFormat('dd MMM yyyy');

  @override
  void initState() {
    super.initState();
    controller = Get.put(OnlineExamEventDetailController(context: context, eventId: widget.eventId));
  }

  @override
  void dispose() {
    Get.delete<OnlineExamEventDetailController>();
    super.dispose();
  }

  void _showSubjectFilterBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Filter Subjects", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => Navigator.pop(context),
                        child: Icon(EvaIcons.closeCircleOutline, color: Theme.of(context).disabledColor),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: Obx(
                    () => ListView.builder(
                      shrinkWrap: true,
                      physics: const BouncingScrollPhysics(),
                      itemCount: controller.availableSubjects.length,
                      itemBuilder: (context, index) {
                        final subject = controller.availableSubjects[index];
                        final isSelected = controller.selectedSubjectFilter.value == subject;

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                          title: Text(
                            subject,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                              color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).textTheme.bodyLarge?.color,
                            ),
                          ),
                          trailing: isSelected ? Icon(EvaIcons.checkmarkCircle2, color: Theme.of(context).primaryColor) : null,
                          onTap: () {
                            controller.selectSubjectFilter(subject);
                            Navigator.pop(context);
                          },
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          elevation: 0,
          scrolledUnderElevation: 0,
          toolbarHeight: 70,
          title: Obx(() {
            final event = controller.event.value;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(event?.title ?? "Event Details", style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                if (event != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    "${dateFormat.format(event.startDate)} - ${dateFormat.format(event.endDate)}",
                    style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, fontWeight: FontWeight.normal),
                  ),
                ],
              ],
            );
          }),
          actions: [
            Obx(() {
              final hasFilter = controller.selectedSubjectFilter.value != 'All Subjects';
              return Padding(
                padding: const EdgeInsets.only(right: 12.0),
                child: Center(
                  child: Stack(
                    children: [
                      IconButton(
                        icon: const Icon(EvaIcons.funnelOutline),
                        onPressed: () => _showSubjectFilterBottomSheet(context),
                      ),
                      if (hasFilter)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: Theme.of(context).primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Theme.of(context).scaffoldBackgroundColor, width: 2),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ],
          bottom: TabBar(
            dividerColor: Colors.transparent,
            indicatorSize: TabBarIndicatorSize.label,
            indicatorWeight: 3,
            indicatorColor: Theme.of(context).primaryColor,
            labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            unselectedLabelColor: Theme.of(context).disabledColor,
            tabs: const [
              Tab(text: "Today"),
              Tab(text: "Upcoming"),
              Tab(text: "Completed"),
            ],
          ),
        ),
        body: Obx(() {
          if (controller.isLoading.value) {
            return const Center(child: LoadingAnimationWidget());
          }

          if (controller.event.value == null) {
            return const Center(child: Text("Event not found"));
          }

          return TabBarView(
            physics: const BouncingScrollPhysics(),
            children: [
              _ExamTabContent(exams: controller.activeExams, controller: controller, emptyMsg: "No active exams today."),
              _ExamTabContent(exams: controller.upcomingExams, controller: controller, emptyMsg: "No upcoming exams."),
              _ExamTabContent(exams: controller.completedExams, controller: controller, emptyMsg: "No completed exams."),
            ],
          );
        }),
      ),
    );
  }
}

class _ExamTabContent extends StatefulWidget {
  final List<OnlineExamModel> exams;
  final OnlineExamEventDetailController controller;
  final String emptyMsg;

  const _ExamTabContent({required this.exams, required this.controller, required this.emptyMsg});

  @override
  State<_ExamTabContent> createState() => _ExamTabContentState();
}

class _ExamTabContentState extends State<_ExamTabContent> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true; // Prevents rebuilding lists when swiping tabs

  @override
  Widget build(BuildContext context) {
    super.build(context);

    if (widget.exams.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Theme.of(context).disabledColor.withOpacity(0.05),
                shape: BoxShape.circle,
              ),
              child: Icon(EvaIcons.inboxOutline, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
            ),
            const SizedBox(height: 16),
            Text(widget.emptyMsg, style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 15)),
          ],
        ),
      );
    }

    if (ResponsiveBuilder.isMobile(context)) {
      return ListView.separated(
        padding: const EdgeInsets.all(kSpacing),
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        itemCount: widget.exams.length,
        separatorBuilder: (_, __) => const SizedBox(height: 16),
        itemBuilder: (context, index) => _buildModernCard(context, widget.exams[index]),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.all(20),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        mainAxisExtent: 220,
      ),
      itemCount: widget.exams.length,
      itemBuilder: (context, index) => _buildModernCard(context, widget.exams[index]),
    );
  }

  Widget _buildModernCard(BuildContext context, OnlineExamModel exam) {
    final relevantClassIds = widget.controller.getRelevantClassIds(exam);
    final subjectName = widget.controller.getSubjectName(exam.subjectId);

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  subjectName,
                  style: TextStyle(
                    color: Theme.of(context).primaryColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    letterSpacing: 0.5,
                  ),
                ),
                Row(
                  children: [
                    Icon(EvaIcons.clockOutline, size: 14, color: Theme.of(context).disabledColor),
                    const SizedBox(width: 4),
                    Text(
                      "${exam.durationMinutes}m",
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor),
                    ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 14),

            Text(
              exam.title,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, height: 1.3),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),

            const SizedBox(height: 12),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(EvaIcons.peopleOutline, size: 16, color: Theme.of(context).disabledColor),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.controller.getClassNames(relevantClassIds),
                    style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor, height: 1.4),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20), // Replaced Spacer with fixed space for stability

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Questions",
                      style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "${exam.numberOfQuestions ?? exam.questions?.length ?? 0}",
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),

                // NEW ROUTING: Goes to Details Gateway Screen!
                FilledButton.icon(
                  onPressed: () {
                    context.push('${AppUrl.onlineExamEvent}/${widget.controller.eventId}/exam-details/${exam.id}');
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                    foregroundColor: Theme.of(context).primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    elevation: 0,
                  ),
                  icon: const Icon(EvaIcons.fileTextOutline, size: 18),
                  label: const Text(
                    "Details",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
