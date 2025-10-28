import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/task_submission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import '../controllers/task_management_controller.dart';
import 'task_review_screen.dart';

class TaskManagementScreen extends StatefulWidget {
  final Activity activity;
  final String classroomId;
  final String programId;

  const TaskManagementScreen({
    super.key,
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<TaskManagementScreen> createState() => _TaskManagementScreenState();
}

class _TaskManagementScreenState extends State<TaskManagementScreen> {
  final UserController userController = Get.find<UserController>();
  late final TaskManagementController controller;
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showTitleInAppBar = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      TaskManagementController(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
      ),
      tag: widget.activity.id,
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    _showTitleInAppBar.value = _scrollController.offset > 50;
  }

  void _showDeleteSubmissionDialog(TaskSubmission submission) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text(
          'Confirm Deletion',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        content: Text(
          'Are you sure you want to delete the submission?',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(
              'Cancel',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await controller.deleteSubmission(submission, context);
            },
            child: Text(
              'Delete',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  void _navigateToReviewScreen(TaskSubmission submission) {
    AppRoutes.pushScreen(
      context: context,
      child: TaskReviewScreen(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
        submission: submission,
        onSubmissionUpdated: (updatedSubmission) {
          final index = controller.submissions.indexWhere((s) => s.id == updatedSubmission.id);
          if (index != -1) {
            controller.submissions[index] = updatedSubmission;
            controller.submissions.refresh();
          }
        },
      ),
    );
  }

  @override
  void dispose() {
    Get.delete<TaskManagementController>(tag: widget.activity.id);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _showTitleInAppBar.dispose();
    super.dispose();
  }

  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return 'Not set';
    final dateTime = timestamp.toDate();
    return DateFormat('dd MMM yyyy, hh:mm a').format(dateTime);
  }

  UserModel? _getStudent(String userId) {
    return controller.students.firstWhereOrNull((s) => s.id == userId);
  }

  // Helper method to calculate scores and percentage
  String _getSubmissionScoreText(TaskSubmission submission) {
    final totalRubricScore = widget.activity.taskRubric?.fold<int>(0, (sum, item) => sum + (item['score'] as int)) ?? 0;
    final submissionScore = submission.rubrics?.fold<int>(0, (sum, item) => sum + (item['score'] as int)) ?? 0;
    final percentage = totalRubricScore > 0 ? (submissionScore / totalRubricScore * 100).round() : 0;
    final isPassing = percentage >= (widget.activity.taskPassingGrade ?? 0);
    return '$submissionScore/$totalRubricScore ($percentage% - ${isPassing ? 'Passed' : 'Failed'})';
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        backgroundColor: Theme.of(context).cardColor,
        body: CustomScrollView(
          controller: _scrollController,
          slivers: [
            SliverAppBar(
              pinned: true,
              centerTitle: false,
              titleSpacing: 0,
              toolbarHeight: 45,
              automaticallyImplyLeading: false,
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: kSpacing),
                  child: IconButton(
                    icon: Icon(
                      EvaIcons.close,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                    onPressed: () => AppRoutes.goBack(context: context),
                  ),
                ),
              ],
              title: ValueListenableBuilder<bool>(
                valueListenable: _showTitleInAppBar,
                builder: (context, showTitle, _) {
                  return showTitle
                      ? Padding(
                          padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                          child: Text(
                            widget.activity.title,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        )
                      : const SizedBox.shrink();
                },
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.activity.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 22 : 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      widget.activity.briefDescription ?? '',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    SizedBox(height: kSpacing * 2),
                    Text(
                      AppHelper.translate('task_info').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: kSpacing / 2),
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                        ),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Column(
                        children: [
                          IntrinsicHeight(
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 1,
                                  child: Padding(
                                    padding: const EdgeInsets.all(kSpacing),
                                    child: RichText(
                                      text: TextSpan(
                                        children: [
                                          TextSpan(
                                            text: ' ${AppHelper.translate('start_date').toTitleCase()} : ',
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          TextSpan(
                                            text: _formatTimestamp(
                                              widget.activity.classSchedules![widget.classroomId]!['startTime'],
                                            ),
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                VerticalDivider(
                                  width: 1,
                                  thickness: 1,
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                ),
                                Expanded(
                                  flex: 1,
                                  child: Padding(
                                    padding: const EdgeInsets.all(kSpacing),
                                    child: RichText(
                                      text: TextSpan(
                                        children: [
                                          TextSpan(
                                            text: ' ${AppHelper.translate('end_date').toTitleCase()} : ',
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          TextSpan(
                                            text: _formatTimestamp(
                                              widget.activity.classSchedules![widget.classroomId]!['endTime'],
                                            ),
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Divider(
                            height: 1,
                            thickness: 1,
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                          ),
                          IntrinsicHeight(
                            child: Row(
                              children: [
                                Expanded(
                                  flex: 1,
                                  child: Padding(
                                    padding: const EdgeInsets.all(kSpacing),
                                    child: RichText(
                                      text: TextSpan(
                                        children: [
                                          TextSpan(
                                            text: ' ${AppHelper.translate('passing_grade').toTitleCase()} : ',
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          TextSpan(
                                            text: widget.activity.taskPassingGrade.toString(),
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                VerticalDivider(
                                  width: 1,
                                  thickness: 1,
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                ),
                                Expanded(
                                  flex: 1,
                                  child: Padding(
                                    padding: const EdgeInsets.all(kSpacing),
                                    child: RichText(
                                      text: TextSpan(
                                        children: [
                                          TextSpan(
                                            text: ' ${AppHelper.translate('task_type').toTitleCase()} : ',
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          TextSpan(
                                            text: widget.activity.taskIsGroupTask?[widget.classroomId] == true ? AppHelper.translate('group').toTitleCase() : AppHelper.translate('individual').toTitleCase(),
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: kSpacing * 2),
                    Text(
                      AppHelper.translate('instruction').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.all(kSpacing),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                        ),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: kSpacing,
                        children: (widget.activity.taskContent ?? []).map((content) {
                          return CustomContentWidget(data: content);
                        }).toList(),
                      ),
                    ),

                    if ((widget.activity.taskRubric ?? []).isNotEmpty) ...[
                      const SizedBox(height: kSpacing * 2),
                      Text(
                        AppHelper.translate('rubric').toTitleCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: kSpacing / 2),
                      Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                            width: 1,
                          ),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              decoration: BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                  ),
                                ),
                              ),
                              child: IntrinsicHeight(
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                        child: Text(
                                          AppHelper.translate('description').toTitleCase(),
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w600,
                                            fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                                          ),
                                        ),
                                      ),
                                    ),
                                    VerticalDivider(
                                      width: 1,
                                      thickness: 1,
                                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                    ),
                                    SizedBox(
                                      width: 100,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                        child: Text(
                                          AppHelper.translate('score').toTitleCase(),
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                            fontWeight: FontWeight.w600,
                                            fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                                          ),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            ...widget.activity.taskRubric!.map((item) {
                              return Container(
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                    ),
                                  ),
                                ),
                                child: IntrinsicHeight(
                                  child: Row(
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                          child: Text(
                                            item['description'] ?? '',
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                            ),
                                          ),
                                        ),
                                      ),
                                      VerticalDivider(
                                        width: 1,
                                        thickness: 1,
                                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                                      ),
                                      SizedBox(
                                        width: 100,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                          child: Text(
                                            item['score'].toString(),
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                            ),
                                            textAlign: TextAlign.center,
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
                      ),
                    ],

                    if (controller.errorMessage.value.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.all(kSpacing),
                        child: Text(
                          controller.errorMessage.value,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                            color: Colors.red,
                          ),
                        ),
                      ),
                    SizedBox(height: kSpacing * 2),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Obx(
                          () {
                            if (widget.activity.taskIsGroupTask != null && widget.activity.taskIsGroupTask![widget.classroomId] == true && widget.activity.taskGroups != null && widget.activity.taskGroups!.containsKey(widget.classroomId)) {
                              final groupLeaderIds = widget.activity.taskGroups![widget.classroomId]!.map((group) => group.leaderId).toList();
                              final submissions = controller.submissions.where((e) => groupLeaderIds.contains(e.submittedBy)).toList();
                              return Text(
                                '${AppHelper.translate('submissions').toTitleCase()} (${submissions.length}/${groupLeaderIds.length})',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              );
                            } else {
                              final studentIds = controller.students.map((e) => e.id).toList();
                              final submissions = controller.submissions.where((e) => studentIds.contains(e.submittedBy)).toList();
                              return Text(
                                '${AppHelper.translate('submissions').toTitleCase()} (${submissions.length}/${controller.students.length})',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: kSpacing),
                    widget.activity.taskIsGroupTask != null && widget.activity.taskIsGroupTask![widget.classroomId] == true && widget.activity.taskGroups != null && widget.activity.taskGroups!.containsKey(widget.classroomId)
                        ? ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: EdgeInsets.zero,
                            itemCount: widget.activity.taskGroups![widget.classroomId]!.length,
                            itemBuilder: (context, index) {
                              final group = widget.activity.taskGroups![widget.classroomId]![index];
                              final submission = controller.submissions.firstWhereOrNull((e) => e.groupId == group.groupId);
                              return Container(
                                padding: const EdgeInsets.all(kSpacing),
                                margin: const EdgeInsets.only(bottom: kSpacing),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                                ),
                                child: Obx(
                                  () => !controller.isStudentLoaded.value
                                      ? SizedBox(height: 120, child: LoadingAnimationWidget())
                                      : Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Group: ${index + 1}',
                                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 14,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                            Text(
                                              'Leader: ${_getStudent(group.leaderId)?.name ?? ''}',
                                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                            const SizedBox(height: kSpacing),
                                            Wrap(
                                              spacing: kSpacing,
                                              runSpacing: kSpacing,
                                              children: group.memberIds.map((memberId) {
                                                final member = _getStudent(memberId);
                                                return Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    ImageWidget(
                                                      width: 30,
                                                      height: 30,
                                                      borderRadius: 30,
                                                      imageUrl: member?.image,
                                                      bgColor: AppHelper.getBgImageColor(memberId),
                                                      initial: AppHelper.getInitials(member?.name ?? memberId),
                                                    ),
                                                    const SizedBox(width: kSpacing / 2),
                                                    Text(
                                                      member?.name ?? '',
                                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                                        fontWeight: FontWeight.w400,
                                                      ),
                                                    ),
                                                  ],
                                                );
                                              }).toList(),
                                            ),
                                            const SizedBox(height: kSpacing),
                                            Row(
                                              crossAxisAlignment: CrossAxisAlignment.start,
                                              children: [
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        (submission?.status ?? AppHelper.translate('not_submit_yet')).toSentenceCase(),
                                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                          fontSize: 13,
                                                          fontWeight: FontWeight.w600,
                                                        ),
                                                        maxLines: 2,
                                                        overflow: TextOverflow.ellipsis,
                                                      ),
                                                      if (submission != null && submission.status != 'pending')
                                                        Text(
                                                          _getSubmissionScoreText(submission),
                                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                            fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 14,
                                                            fontWeight: FontWeight.w600,
                                                            color: (submission.rubrics?.fold<int>(0, (sum, item) => sum + (item['score'] as int)) ?? 0) / (widget.activity.taskRubric?.fold<int>(0, (sum, item) => sum + (item['score'] as int)) ?? 1) * 100 >= (widget.activity.taskPassingGrade ?? 0)
                                                                ? Colors.green
                                                                : Colors.red,
                                                          ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                                if (submission != null)
                                                  SizedBox(
                                                    width: 40,
                                                    child: PopupMenuButton<String>(
                                                      icon: Icon(
                                                        EvaIcons.moreVertical,
                                                        color: Theme.of(context).colorScheme.onSurface,
                                                        size: 20,
                                                      ),
                                                      surfaceTintColor: Theme.of(context).cardColor,
                                                      color: Theme.of(context).cardColor,
                                                      constraints: const BoxConstraints(minWidth: 180, maxWidth: 220),
                                                      onSelected: (value) {
                                                        if (value == 'review') {
                                                          _navigateToReviewScreen(submission);
                                                        } else if (value == 'delete') {
                                                          _showDeleteSubmissionDialog(submission);
                                                        }
                                                      },
                                                      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                                                        PopupMenuItem<String>(
                                                          value: 'review',
                                                          enabled: controller.isTeacherOrAdmin(),
                                                          child: Row(
                                                            children: [
                                                              const Icon(EvaIcons.editOutline, size: 18),
                                                              const SizedBox(width: 8),
                                                              Text(
                                                                AppHelper.translate('review').toTitleCase(),
                                                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                        PopupMenuItem<String>(
                                                          value: 'delete',
                                                          enabled: controller.isTeacherOrAdmin(),
                                                          child: Row(
                                                            children: [
                                                              const Icon(EvaIcons.trash2Outline, color: Colors.red, size: 18),
                                                              const SizedBox(width: 8),
                                                              Text(
                                                                AppHelper.translate('delete_response').toTitleCase(),
                                                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Colors.red),
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                              ],
                                            ),
                                          ],
                                        ),
                                ),
                              );
                            },
                          )
                        : ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: EdgeInsets.zero,
                            itemCount: controller.students.length,
                            itemBuilder: (context, index) {
                              final student = controller.students[index];
                              final submission = controller.submissions.firstWhereOrNull((e) => (e.studentIds ?? []).contains(student.id));
                              return Container(
                                padding: const EdgeInsets.all(kSpacing),
                                margin: const EdgeInsets.only(bottom: kSpacing),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(5),
                                  border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ImageWidget(
                                      width: 40,
                                      height: 40,
                                      borderRadius: 30,
                                      imageUrl: student.image,
                                      bgColor: AppHelper.getBgImageColor(student.id),
                                      initial: AppHelper.getInitials(student.name),
                                    ),
                                    const SizedBox(width: kSpacing),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            student.name ?? '',
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            (submission?.status ?? AppHelper.translate('not_submit_yet')).toSentenceCase(),
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                              fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                              fontWeight: FontWeight.w400,
                                            ),
                                          ),
                                          if (submission != null && submission.status != 'pending')
                                            Text(
                                              _getSubmissionScoreText(submission),
                                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                                fontWeight: FontWeight.w400,
                                                color: (submission.rubrics?.fold<int>(0, (sum, item) => sum + (item['score'] as int)) ?? 0) / (widget.activity.taskRubric?.fold<int>(0, (sum, item) => sum + (item['score'] as int)) ?? 1) * 100 >= (widget.activity.taskPassingGrade ?? 0)
                                                    ? Colors.green
                                                    : Colors.red,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    SizedBox(
                                      width: 40,
                                      child: submission == null
                                          ? null
                                          : Row(
                                              children: [
                                                PopupMenuButton<String>(
                                                  icon: Icon(
                                                    EvaIcons.moreVertical,
                                                    color: Theme.of(context).colorScheme.onSurface,
                                                    size: 20,
                                                  ),
                                                  surfaceTintColor: Theme.of(context).cardColor,
                                                  color: Theme.of(context).cardColor,
                                                  constraints: const BoxConstraints(minWidth: 180, maxWidth: 220),
                                                  onSelected: (value) {
                                                    if (value == 'review') {
                                                      _navigateToReviewScreen(submission);
                                                    } else if (value == 'delete') {
                                                      _showDeleteSubmissionDialog(submission);
                                                    }
                                                  },
                                                  itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                                                    PopupMenuItem<String>(
                                                      value: 'review',
                                                      enabled: controller.isTeacherOrAdmin(),
                                                      child: Row(
                                                        children: [
                                                          const Icon(EvaIcons.editOutline, size: 18),
                                                          const SizedBox(width: 8),
                                                          Text(
                                                            AppHelper.translate('review').toTitleCase(),
                                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                    PopupMenuItem<String>(
                                                      value: 'delete',
                                                      enabled: controller.isTeacherOrAdmin(),
                                                      child: Row(
                                                        children: [
                                                          const Icon(EvaIcons.trash2Outline, color: Colors.red, size: 18),
                                                          const SizedBox(width: 8),
                                                          Text(
                                                            AppHelper.translate('delete_response').toTitleCase(),
                                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 14, color: Colors.red),
                                                          ),
                                                        ],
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
                            },
                          ),

                    if (controller.submissions.isNotEmpty && controller.students.isNotEmpty) ...[
                      const SizedBox(height: kSpacing),
                      Center(
                        child: DynamicButton(
                          onTap: () async {
                            await controller.deleteAllSubmissions(context);
                          },
                          builder: (isHovered) => Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(EvaIcons.trashOutline, color: Colors.red),
                              const SizedBox(width: 8),
                              Text(
                                AppHelper.translate('delete_all').toTitleCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.red),
                              ),
                            ],
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 15),
                          minimumSize: const Size(50, 50),
                          strokeColor: Colors.red,
                          backgroundColor: Theme.of(context).cardColor,
                          hoverColor: Colors.red.withOpacity(0.1),
                        ),
                      ),
                    ],
                    const SizedBox(height: kSpacing * 2),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
