import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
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
import '../controllers/task_review_controller.dart';

class TaskReviewScreen extends StatefulWidget {
  final Activity activity;
  final String classroomId;
  final String programId;
  final TaskSubmission submission;
  final Function(TaskSubmission) onSubmissionUpdated;

  const TaskReviewScreen({
    super.key,
    required this.activity,
    required this.classroomId,
    required this.programId,
    required this.submission,
    required this.onSubmissionUpdated,
  });

  @override
  State<TaskReviewScreen> createState() => _TaskReviewScreenState();
}

class _TaskReviewScreenState extends State<TaskReviewScreen> {
  final UserController userController = Get.find<UserController>();
  late final TaskReviewController controller;
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showTitleInAppBar = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      TaskReviewController(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
        submission: widget.submission,
      ),
      tag: widget.submission.id,
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    _showTitleInAppBar.value = _scrollController.offset > 50;
  }

  @override
  void dispose() {
    Get.delete<TaskReviewController>(tag: widget.submission.id);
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
    return controller.students.firstWhereOrNull((e) => e.id == userId);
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
                          padding: EdgeInsets.symmetric(
                            horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                          ),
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
                padding: EdgeInsets.symmetric(
                  horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                ),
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
                      AppHelper.translate('submission_info').toTitleCase(),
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.submission.studentIds?.isNotEmpty ?? false) ...[
                            Padding(
                              padding: const EdgeInsets.all(kSpacing),
                              child: Text(
                                'Submitted by: ${_getStudent(widget.submission.submittedBy ?? '')?.name ?? 'Unknown'}',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (widget.activity.taskIsGroupTask?[widget.classroomId] == true) ...[
                              Padding(
                                padding: const EdgeInsets.all(kSpacing),
                                child: Wrap(
                                  spacing: kSpacing,
                                  runSpacing: kSpacing,
                                  children: widget.submission.studentIds!.map((memberId) {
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
                              ),
                            ],
                          ],
                          Padding(
                            padding: const EdgeInsets.all(kSpacing),
                            child: Text(
                              'Submitted at: ${_formatTimestamp(widget.submission.submittedAt)}',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: kSpacing * 2),
                    Text(
                      AppHelper.translate('submission_content').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: kSpacing),
                    Container(
                      padding: const EdgeInsets.all(kSpacing),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                        ),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.submission.submissionData?.isNotEmpty ?? false)
                            ...widget.submission.submissionData!.map(
                              (data) => Padding(
                                padding: const EdgeInsets.symmetric(vertical: kSpacing / 2),
                                child: CustomContentWidget(
                                  data: data.toMap(),
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          if (widget.submission.revisionData?.isNotEmpty ?? false) ...[
                            SizedBox(height: kSpacing),
                            Text(
                              AppHelper.translate('revision_content').toTitleCase(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            ...widget.submission.revisionData!.map(
                              (data) => Padding(
                                padding: const EdgeInsets.symmetric(vertical: kSpacing / 2),
                                child: CustomContentWidget(
                                  data: data.toMap(),
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                          if (widget.submission.attachments?.isNotEmpty ?? false) ...[
                            SizedBox(height: kSpacing),
                            Text(
                              AppHelper.translate('attachment').toTitleCase(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            ...widget.submission.attachments!.map(
                              (data) => Padding(
                                padding: const EdgeInsets.symmetric(vertical: kSpacing / 2),
                                child: CustomContentWidget(
                                  data: data.toMap(),
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    SizedBox(height: kSpacing * 2),
                    Text(
                      AppHelper.translate('review').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: kSpacing),
                    Container(
                      padding: const EdgeInsets.all(kSpacing),
                      decoration: BoxDecoration(
                        border: Border.all(
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                        ),
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppHelper.translate('status').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          DropdownButton<String>(
                            value: controller.selectedStatus.value,
                            isExpanded: true,
                            items: ['pending', 'accepted', 'rejected']
                                .map(
                                  (status) => DropdownMenuItem<String>(
                                    value: status,
                                    child: Text(
                                      status.toSentenceCase(),
                                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                      ),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (value) {
                              if (value != null) {
                                controller.selectedStatus.value = value;
                              }
                            },
                          ),
                          SizedBox(height: kSpacing),
                          Text(
                            AppHelper.translate('grading_rubrics').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (controller.rubrics.isEmpty)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: kSpacing),
                              child: Text(
                                'No rubrics defined',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            )
                          else
                            ...controller.rubrics.asMap().entries.map((entry) {
                              final index = entry.key;
                              final rubric = entry.value;
                              final maxScore = widget.activity.taskRubric != null && index < widget.activity.taskRubric!.length ? (widget.activity.taskRubric![index]['score'] as num?)?.toInt() ?? 0 : 0;
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: kSpacing / 2),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        rubric['description'] ?? 'No description',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                          fontWeight: FontWeight.w400,
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 100,
                                      child: TextField(
                                        controller: controller.rubricScoreControllers[index],
                                        keyboardType: TextInputType.number,
                                        style: AppDecoration.inputTextStyle(context),
                                        decoration: AppDecoration.customInputDecoration(
                                          context,

                                          hintText: AppHelper.translate('score').toSentenceCase(),
                                          labelText: 'Max: $maxScore',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          SizedBox(height: kSpacing),
                          Text(
                            AppHelper.translate('feedback').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          TextField(
                            controller: controller.feedbackController,
                            maxLines: 4,
                            style: AppDecoration.inputTextStyle(context),
                            decoration: AppDecoration.customInputDecoration(context, hintText: AppHelper.translate('enter_your_feedback').toSentenceCase()),
                          ),
                          SizedBox(height: kSpacing),
                          Align(
                            alignment: Alignment.centerRight,
                            child: DynamicButton(
                              isLoading: controller.isLoading.value,
                              onTap: () async {
                                controller.isLoading.value = true;
                                try {
                                  // Collect rubric scores
                                  final List<Map<String, dynamic>> updatedRubrics = controller.rubrics.asMap().entries.map((entry) {
                                    final index = entry.key;
                                    final rubric = entry.value;
                                    final score = int.tryParse(controller.rubricScoreControllers[index].text) ?? 0;
                                    return {...rubric, 'score': score};
                                  }).toList();

                                  final updatedSubmission = await controller.updateSubmission(
                                    context: context,
                                    feedback: controller.feedbackController.text,
                                    rubrics: updatedRubrics,
                                  );
                                  if (updatedSubmission != null) {
                                    widget.onSubmissionUpdated(updatedSubmission);
                                  }
                                } catch (_) {
                                } finally {
                                  controller.isLoading.value = true;
                                }
                              },
                              builder: (isHovered) => Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    EvaIcons.saveOutline,
                                    size: 18,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 8),
                                  Text(
                                    AppHelper.translate('save_review').toTitleCase(),
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontSize: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                              backgroundColor: Theme.of(context).primaryColor,
                              hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                              minimumSize: Size(40, 40),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: kSpacing * 2),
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
