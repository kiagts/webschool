import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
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
import 'package:skulhub/shared_components/backend/widget/custom_text_area.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:universal_platform/universal_platform.dart';
import '../controllers/task_submission_controller.dart';

class TaskSubmissionScreen extends StatefulWidget {
  final Activity activity;
  final String classroomId;
  final String programId;

  const TaskSubmissionScreen({
    super.key,
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<TaskSubmissionScreen> createState() => _TaskSubmissionScreenState();
}

class _TaskSubmissionScreenState extends State<TaskSubmissionScreen> {
  final UserController userController = Get.find<UserController>();
  late final TaskSubmissionController controller;
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showTitleInAppBar = ValueNotifier<bool>(false);
  final RxList<Map<String, dynamic>> submissionContent = <Map<String, dynamic>>[].obs;
  final RxBool isEditing = false.obs;
  TaskSubmission? editingSubmission;
  final RxBool isSubmissionWindowOpen = false.obs; // New state for submission window

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      TaskSubmissionController(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
      ),
      tag: widget.activity.id,
    );
    _scrollController.addListener(_onScroll);
    _checkSubmissionWindow(); // Check submission window on init
  }

  void _checkSubmissionWindow() async {
    isSubmissionWindowOpen.value = await controller.isSubmissionWindowOpen();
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
          'Are you sure you want to delete your submission?',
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

  @override
  void dispose() {
    Get.delete<TaskSubmissionController>(tag: widget.activity.id);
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

  bool _canSubmit() {
    final user = userController.userData.value;
    if (user == null) return false;
    if (controller.isTeacherOrAdmin()) return false;
    if (controller.isGroupTask()) {
      final group = widget.activity.taskGroups?[widget.classroomId]?.firstWhereOrNull(
        (g) => g.leaderId == user.id || g.memberIds.contains(user.id),
      );
      return group != null && group.leaderId == user.id;
    }
    return true;
  }

  GroupAssignment? _getStudentGroup() {
    final user = userController.userData.value;
    if (user == null) return null;
    return widget.activity.taskGroups?[widget.classroomId]?.firstWhereOrNull(
      (g) => g.leaderId == user.id || g.memberIds.contains(user.id),
    );
  }

  int? _getStudentGroupIndex() {
    final user = userController.userData.value;
    if (user == null) return null;
    final groups = widget.activity.taskGroups?[widget.classroomId];
    if (groups == null) return null;
    final index = groups.indexWhere(
      (g) => g.leaderId == user.id || g.memberIds.contains(user.id),
    );
    return index >= 0 ? index + 1 : null;
  }

  TaskSubmission? _getStudentSubmission() {
    final user = userController.userData.value;
    if (user == null) return null;
    return controller.submissions.firstWhereOrNull(
      (s) => s.submittedBy == user.id || s.studentIds?.contains(user.id) == true,
    );
  }

  void _editSubmission(TaskSubmission submission) {
    isEditing.value = true;
    editingSubmission = submission;
    submissionContent.assignAll(submission.submissionData?.map((data) => data.toMap()) ?? []);
  }

  void _downloadAttachment() async {
    if (widget.activity.attachment != null && widget.activity.attachment!.isNotEmpty) {
      try {
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: "task_attachment_${widget.activity.title}",
            link: LinkDetails(link: widget.activity.attachment!),
            fileExtension: 'pdf',
            mimeType: MimeType.other,
          );
        } else {
          final saveAs = await FileSaver.instance.saveAs(
            name: "task_attachment_${widget.activity.title}",
            link: LinkDetails(link: widget.activity.attachment!),
            fileExtension: 'pdf',
            mimeType: MimeType.other,
          );

          if (saveAs == null) return;
        }

        if (context.mounted) {
          AppSnackbar.success(context, 'Attachment downloaded successfully');
        }
      } catch (e) {
        if (context.mounted) {
          AppSnackbar.error(context, 'Error downloading attachment: $e');
        }
      }
    }
  }

  String _getSubmissionScoreText(TaskSubmission submission) {
    final totalRubricScore = widget.activity.taskRubric?.fold<int>(0, (sum, item) => sum + (item['score'] as int)) ?? 0;
    final submissionScore = submission.rubrics?.fold<int>(0, (sum, item) => sum + (item['score'] as int)) ?? 0;
    final percentage = totalRubricScore > 0 ? (submissionScore / totalRubricScore * 100).round() : 0;
    final isPassing = percentage >= (widget.activity.taskPassingGrade ?? 0);
    return '$submissionScore/$totalRubricScore ($percentage% - ${isPassing ? 'Passed' : 'Failed'})';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
                  if (widget.activity.attachment != null && widget.activity.attachment!.isNotEmpty) ...[
                    SizedBox(height: kSpacing),
                    DynamicButton(
                      onTap: _downloadAttachment,
                      builder: (isHovered) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(EvaIcons.download, size: 18, color: Colors.white),
                          const SizedBox(width: 8),
                          Text(
                            AppHelper.translate('download_attachment').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
                          ),
                        ],
                      ),
                      backgroundColor: Theme.of(context).primaryColor,
                      hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                    ),
                  ],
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
                  if (controller.isGroupTask()) ...[
                    SizedBox(height: kSpacing * 2),
                    Text(
                      AppHelper.translate('your_group').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: kSpacing),
                    Obx(
                      () => controller.isLoading.value
                          ? SizedBox(height: 120, child: LoadingAnimationWidget())
                          : controller.isStudentLoaded.value
                          ? _buildGroupInfo()
                          : Text(
                              'No group assigned',
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                fontWeight: FontWeight.w400,
                              ),
                            ),
                    ),
                  ],
                  SizedBox(height: kSpacing * 4),
                  Text(
                    AppHelper.translate('your_submission').toTitleCase(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: kSpacing),
                  Obx(() {
                    final submission = _getStudentSubmission();
                    if (controller.isGroupTask() && !_canSubmit() && submission == null) {
                      final group = _getStudentGroup();
                      final leaderName = _getStudent(group?.leaderId ?? '')?.name ?? 'Unknown';
                      return Text(
                        'You are a member and do not have privileges to submit this task. Ask the group leader $leaderName.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                          fontWeight: FontWeight.w400,
                          color: Colors.red,
                        ),
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (_canSubmit() && (submission == null || isEditing.value))
                          Obx(
                            () => isSubmissionWindowOpen.value
                                ? CustomTextArea(
                                    contents: submissionContent,
                                    isEditing: isEditing,
                                    onSaveContent: (content) async {
                                      //submissionContent.add(content);
                                    },
                                    submit: () async {
                                      final submissionData = submissionContent
                                          .map(
                                            (content) => SubmissionData(
                                              content: content['content'] ?? '',
                                              type: content['type'] ?? '',
                                            ),
                                          )
                                          .toList();
                                      await controller.createOrUpdateSubmission(
                                        context: context,
                                        submissionData: submissionData,
                                        existingSubmission: editingSubmission,
                                      );
                                      submissionContent.clear();
                                      isEditing.value = false;
                                      editingSubmission = null;
                                    },
                                    hintText: 'Enter your submission here...',
                                    enableImageButtons: true,
                                    enableAudio: false,
                                  )
                                : Text(
                                    'Submissions are not allowed outside the task schedule.',
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                      fontWeight: FontWeight.w400,
                                      color: Colors.red,
                                    ),
                                  ),
                          ),
                        SizedBox(height: kSpacing),
                        controller.isLoading.value ? SizedBox(height: 120, child: LoadingAnimationWidget()) : _buildSubmissionDetails(),
                      ],
                    );
                  }),
                  SizedBox(height: kSpacing * 2),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupInfo() {
    final group = _getStudentGroup();
    final groupIndex = _getStudentGroupIndex();
    if (group == null || groupIndex == null) {
      return Text(
        'No group assigned',
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
          fontWeight: FontWeight.w400,
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(kSpacing),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Group $groupIndex',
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
        ],
      ),
    );
  }

  Widget _buildSubmissionDetails() {
    final submission = _getStudentSubmission();
    if (submission == null) {
      return Text(
        AppHelper.translate('not_submit_yet').toSentenceCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
          fontWeight: FontWeight.w400,
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(kSpacing),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isEditing.value) ...[
            Text(
              AppHelper.translate('submission_content').toTitleCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            ...submission.submissionData?.map(
                  (data) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: kSpacing / 2),
                    child: CustomContentWidget(data: data.toMap(), fontSize: 13),
                  ),
                ) ??
                [],
          ],
          if (submission.revisionData?.isNotEmpty ?? false) ...[
            SizedBox(height: kSpacing * 2),
            Text(
              AppHelper.translate('revision_content').toTitleCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            ...submission.revisionData!.map(
              (data) => Padding(
                padding: const EdgeInsets.symmetric(vertical: kSpacing / 2),
                child: CustomContentWidget(data: data.toMap(), fontSize: 13),
              ),
            ),
          ],
          if (submission.attachments?.isNotEmpty ?? false) ...[
            SizedBox(height: kSpacing * 2),
            Text(
              AppHelper.translate('attachment').toTitleCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            ...submission.attachments!.map(
              (data) => Padding(
                padding: const EdgeInsets.symmetric(vertical: kSpacing / 2),
                child: CustomContentWidget(data: data.toMap(), fontSize: 13),
              ),
            ),
          ],
          if (submission.rubrics?.isNotEmpty ?? false) ...[
            SizedBox(height: kSpacing * 2),
            Text(
              AppHelper.translate('grading_rubrics').toTitleCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                fontWeight: FontWeight.w600,
              ),
            ),
            ...submission.rubrics!.map(
              (rubric) => Padding(
                padding: const EdgeInsets.symmetric(vertical: kSpacing / 2),
                child: Row(
                  spacing: kSpacing,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        rubric['description'] ?? '',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 60,
                      child: Center(
                        child: Text(
                          '${rubric['score']}',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: ResponsiveBuilder.isDesktop(context) ? 16 : 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Text(
              _getSubmissionScoreText(submission),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                fontWeight: FontWeight.w600,
                color: (submission.rubrics?.fold<int>(0, (sum, item) => sum + (item['score'] as int)) ?? 0) / (widget.activity.taskRubric?.fold<int>(0, (sum, item) => sum + (item['score'] as int)) ?? 1) * 100 >= (widget.activity.taskPassingGrade ?? 0) ? Colors.green : Colors.red,
              ),
            ),
          ],
          if (submission.feedback != null)
            Text(
              'Feedback: ${submission.feedback}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                fontWeight: FontWeight.w400,
              ),
            ),
          if (submission.grade != null)
            Text(
              'Grade: ${submission.grade}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          Text(
            'Status: ${submission.status?.toSentenceCase() ?? AppHelper.translate('not_submit_yet').toSentenceCase()}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
              fontWeight: FontWeight.w700,
              fontStyle: FontStyle.italic,
            ),
          ),
          if (!isEditing.value && submission.status == 'pending' && (controller.isTeacherOrAdmin() || submission.submittedBy == userController.userData.value?.id))
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.only(top: kSpacing),
                child: DynamicButton(
                  onTap: () => _editSubmission(submission),
                  builder: (isHovered) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(EvaIcons.editOutline, size: 18, color: Colors.white),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate('edit_response').toTitleCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
                      ),
                    ],
                  ),
                  backgroundColor: Theme.of(context).primaryColor,
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
