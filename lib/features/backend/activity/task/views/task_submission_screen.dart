import 'dart:async';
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
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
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
  final RxBool isSubmissionWindowOpen = false.obs;

  // Timer for countdown
  Timer? _timer;
  final ValueNotifier<Duration> _timeRemaining = ValueNotifier<Duration>(Duration.zero);
  final ValueNotifier<bool> _isExpired = ValueNotifier<bool>(false);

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
    _checkSubmissionWindow();
    _startCountdown();
  }

  void _checkSubmissionWindow() async {
    isSubmissionWindowOpen.value = await controller.isSubmissionWindowOpen();
  }

  void _onScroll() {
    _showTitleInAppBar.value = _scrollController.offset > 50;
  }

  void _startCountdown() {
    final endTimeStamp = widget.activity.classSchedules![widget.classroomId]!['endTime'];
    if (endTimeStamp == null) return;

    final end = endTimeStamp.toDate();
    _updateTime(end);

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted) _updateTime(end);
    });
  }

  void _updateTime(DateTime end) {
    final now = DateTime.now();
    final difference = end.difference(now);

    if (difference.isNegative) {
      if (!_isExpired.value) _isExpired.value = true;
      if (_timeRemaining.value != Duration.zero) _timeRemaining.value = Duration.zero;
      _timer?.cancel();
    } else {
      if (_isExpired.value) _isExpired.value = false;
      _timeRemaining.value = difference;
    }
  }

  @override
  void dispose() {
    Get.delete<TaskSubmissionController>(tag: widget.activity.id);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _showTitleInAppBar.dispose();
    _timer?.cancel();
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

  // --- UI HELPERS ---

  Widget _buildMinimalCard({required Widget child, EdgeInsetsGeometry? padding, Color? borderColor}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor ?? Theme.of(context).dividerColor,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 8.0, bottom: 15),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
          color: Theme.of(context).hintColor.withOpacity(0.6),
          letterSpacing: 1.2,
          fontWeight: FontWeight.bold,
          fontSize: 12,
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return Divider(
      height: 32,
      thickness: 1,
      color: Theme.of(context).dividerColor,
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Theme.of(context).primaryColor.withOpacity(0.05),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 18, color: Theme.of(context).primaryColor),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).hintColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: valueColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCountdownBadge() {
    return ValueListenableBuilder<bool>(
      valueListenable: _isExpired,
      builder: (context, isExpired, _) {
        if (isExpired) {
          return Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.grey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.withOpacity(0.3)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_clock, size: 14, color: Colors.grey[600]),
                const SizedBox(width: 6),
                Text(
                  "Closed",
                  style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ],
            ),
          );
        }

        return ValueListenableBuilder<Duration>(
          valueListenable: _timeRemaining,
          builder: (context, duration, _) {
            Color badgeColor;

            if (duration.inHours < 24) {
              badgeColor = const Color(0xFFFF5E62); // Red
            } else if (duration.inDays < 3) {
              badgeColor = const Color(0xFFFF9966); // Orange
            } else {
              badgeColor = const Color(0xFF11998e); // Teal
            }

            final days = duration.inDays;
            final hours = duration.inHours % 24;
            final minutes = duration.inMinutes % 60;

            String timeString;
            if (days > 0) {
              timeString = "${days}d ${hours}h";
            } else {
              timeString = "${hours}h ${minutes}m";
            }

            return Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: badgeColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: badgeColor.withOpacity(0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(EvaIcons.clockOutline, size: 14, color: badgeColor),
                  const SizedBox(width: 6),
                  Text(
                    timeString,
                    style: TextStyle(color: badgeColor, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- SMART NOTIFICATION CARD ---
  Widget _buildSmartNotificationCard(TaskSubmission? submission) {
    String title = "";
    String message = "";
    Color color = Colors.grey;
    IconData icon = EvaIcons.infoOutline;

    final endTimeStamp = widget.activity.classSchedules![widget.classroomId]!['endTime'];
    final due = endTimeStamp?.toDate();
    final bool isClosed = due != null && DateTime.now().isAfter(due);
    final bool isGroup = controller.isGroupTask();
    final bool isLeader = _canSubmit();

    // SPECIAL CASE: Group Member (Not Leader)
    if (isGroup && !isLeader && submission == null) {
      final group = _getStudentGroup();
      final leaderName = _getStudent(group?.leaderId ?? '')?.name ?? 'The Group Leader';

      title = "Member View";
      message = "This is a group task. Only $leaderName can submit on behalf of your group.";
      color = const Color(0xFF6A82FB); // Blue
      icon = EvaIcons.peopleOutline;
    }
    // Case 1: Not Submitted
    else if (submission == null) {
      if (isClosed) {
        title = "Missing Submission";
        message = "The deadline for this task has passed. You did not submit your work.";
        color = const Color(0xFFFF5E62); // Red
        icon = EvaIcons.alertCircleOutline;
      } else {
        title = isGroup ? "Group Submission Needed" : "Action Needed";
        final formattedDue = due != null ? DateFormat('MMM d, h:mm a').format(due) : 'Unknown';
        message = isGroup ? "You are the leader. Please submit for your group before $formattedDue." : "You have not submitted yet. Please submit before it dues at $formattedDue.";
        color = const Color(0xFFFF9966); // Orange
        icon = EvaIcons.bellOutline;
      }
    }
    // Case 2: Submitted Status
    else {
      String status = submission.status?.toLowerCase() ?? 'pending';

      if (status == 'accepted' || status == 'reviewed_accepted') {
        title = "Great Job!";
        message = "Your submission has been accepted by the instructor. Check your grade below.";
        color = const Color(0xFF00C853); // Emerald
        icon = EvaIcons.checkmarkCircle2Outline;
      } else if (status == 'rejected' || status == 'reviewed_rejected') {
        title = "Action Required";
        message = isGroup && !isLeader ? "The group submission was returned. The leader must update it." : "Your submission was returned. Please review the feedback and resubmit.";
        color = const Color(0xFFFF5E62); // Red
        icon = EvaIcons.closeCircleOutline;
      } else {
        title = "Under Review";
        message = "Submitted successfully. Please wait for the teacher's grading.";
        color = const Color(0xFF29B6F6); // Light Blue
        icon = EvaIcons.loaderOutline;
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        border: Border.all(color: color.withOpacity(0.3)),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: color),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: TextStyle(fontSize: 13, color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.8), height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // --- GROUP INFO CARD ---
  Widget _buildGroupInfoCard() {
    final group = _getStudentGroup();
    final groupIndex = _getStudentGroupIndex();

    if (group == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader('Your Group'),
        _buildMinimalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Group $groupIndex",
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Theme.of(context).primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      "${group.memberIds.length} Members",
                      style: TextStyle(fontSize: 10, color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: group.memberIds.map((memberId) {
                  final member = _getStudent(memberId);
                  final isLeader = group.leaderId == memberId;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    decoration: BoxDecoration(
                      border: Border.all(color: isLeader ? Theme.of(context).primaryColor.withOpacity(0.5) : Theme.of(context).dividerColor),
                      borderRadius: BorderRadius.circular(20),
                      color: isLeader ? Theme.of(context).primaryColor.withOpacity(0.05) : Colors.transparent,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 10,
                          backgroundColor: AppHelper.getBgImageColor(memberId),
                          backgroundImage: member?.image != null ? NetworkImage(member!.image!) : null,
                          child: member?.image == null ? Text(AppHelper.getInitials(member?.name ?? '').toUpperCase(), style: const TextStyle(fontSize: 8, color: Colors.white)) : null,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          member?.name ?? 'Unknown',
                          style: TextStyle(fontSize: 12, fontWeight: isLeader ? FontWeight.bold : FontWeight.normal, color: isLeader ? Theme.of(context).primaryColor : null),
                        ),
                        if (isLeader) ...[
                          const SizedBox(width: 4),
                          Icon(EvaIcons.star, size: 12, color: Theme.of(context).primaryColor),
                        ],
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 32),
      ],
    );
  }

  // --- SUBMISSION LOG (Timeline) ---
  Widget _buildTimelineItem(SubmissionLog log, bool isLast) {
    Color color;
    String s = log.status.toLowerCase();

    if (s.contains('accepted')) {
      color = const Color(0xFF00C853);
    } else if (s.contains('rejected')) {
      color = const Color(0xFFFF5E62);
    } else if (s.contains('submit') || s.contains('resubmit')) {
      color = Theme.of(context).primaryColor;
    } else {
      color = Colors.orange;
    }

    String title = log.status.replaceAll('_', ' ').capitalizeFirst ?? log.status;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Theme.of(context).cardColor, width: 2),
                ),
              ),
              if (!isLast) Expanded(child: Container(width: 2, color: Theme.of(context).dividerColor)),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 4),
                  Text(
                    DateFormat('MMM d, h:mm a').format(log.timestamp.toDate()),
                    style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final horizontalPadding = isDesktop ? desktopContentPadding : kSpacing;
    final isGroupTask = controller.isGroupTask();

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverAppBar(
            pinned: true,
            centerTitle: false,
            elevation: 0,
            backgroundColor: Theme.of(context).cardColor,
            surfaceTintColor: Colors.transparent,
            leading: IconButton(
              icon: Icon(EvaIcons.arrowBack, color: Theme.of(context).iconTheme.color),
              onPressed: () => AppRoutes.goBack(context: context),
            ),
            title: ValueListenableBuilder<bool>(
              valueListenable: _showTitleInAppBar,
              builder: (context, showTitle, _) {
                return AnimatedOpacity(
                  opacity: showTitle ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    widget.activity.title,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                  ),
                );
              },
            ),
            actions: [
              Center(child: _buildCountdownBadge()),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // --- HEADER (Smaller Title) ---
                  Obx(() {
                    final submission = _getStudentSubmission();
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.activity.title,
                          style: isDesktop ? Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold) : Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        if (widget.activity.briefDescription?.isNotEmpty == true) ...[
                          const SizedBox(height: 8),
                          Text(
                            widget.activity.briefDescription!,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.6),
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        // Smart Notification Card
                        _buildSmartNotificationCard(submission),
                      ],
                    );
                  }),

                  const SizedBox(height: 32),

                  // --- GROUP INFO CARD (Only for group tasks) ---
                  if (isGroupTask) Obx(() => controller.isStudentLoaded.value ? _buildGroupInfoCard() : SizedBox.shrink()),

                  // --- TASK DETAILS ---
                  _buildSectionHeader(AppHelper.translate('task_details')),
                  _buildMinimalCard(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _buildInfoRow(
                                AppHelper.translate('start_date'),
                                _formatTimestamp(widget.activity.classSchedules![widget.classroomId]!['startTime']),
                                EvaIcons.calendarOutline,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildInfoRow(
                                AppHelper.translate('due_date'),
                                _formatTimestamp(widget.activity.classSchedules![widget.classroomId]!['endTime']),
                                EvaIcons.flagOutline,
                              ),
                            ),
                          ],
                        ),
                        _buildDivider(),
                        Row(
                          children: [
                            Expanded(
                              child: _buildInfoRow(
                                AppHelper.translate('passing_grade'),
                                '${widget.activity.taskPassingGrade ?? 0} Points',
                                EvaIcons.awardOutline,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: _buildInfoRow(
                                AppHelper.translate('type'),
                                widget.activity.taskIsGroupTask?[widget.classroomId] == true ? 'Group Task' : 'Individual',
                                EvaIcons.peopleOutline,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  // --- INSTRUCTIONS ---
                  _buildSectionHeader(AppHelper.translate('instruction')),
                  _buildMinimalCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: (widget.activity.taskContent ?? []).map((content) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: CustomContentWidget(data: content),
                        );
                      }).toList(),
                    ),
                  ),

                  if (widget.activity.attachment != null && widget.activity.attachment!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _downloadAttachment,
                        icon: const Icon(EvaIcons.downloadOutline, size: 20),
                        label: Text(AppHelper.translate('download_attachment')),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          side: BorderSide(color: Theme.of(context).dividerColor),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          foregroundColor: Theme.of(context).textTheme.bodyMedium?.color,
                        ),
                      ),
                    ),
                  ],

                  // --- RUBRIC SECTION ---
                  if ((widget.activity.taskRubric ?? []).isNotEmpty) ...[
                    const SizedBox(height: 32),
                    _buildSectionHeader(AppHelper.translate('rubric')),
                    Container(
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Theme.of(context).dividerColor),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.02),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                            color: Theme.of(context).primaryColor.withOpacity(0.08),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'CRITERIA DESCRIPTION',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).primaryColor,
                                      fontSize: 12,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ),
                                SizedBox(
                                  width: 60,
                                  child: Text(
                                    'PTS',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Theme.of(context).primaryColor,
                                      fontSize: 12,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            padding: EdgeInsets.zero,
                            itemCount: widget.activity.taskRubric!.length,
                            separatorBuilder: (c, i) => Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor),
                            itemBuilder: (context, index) {
                              final item = widget.activity.taskRubric![index];
                              return Padding(
                                padding: const EdgeInsets.all(20),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          if (item['description'] != null && item['description'].isNotEmpty)
                                            Text(
                                              item['description'],
                                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                                color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.8),
                                                height: 1.5,
                                              ),
                                            )
                                          else
                                            Text(
                                              item['content'] ?? '',
                                              style: Theme.of(context).textTheme.bodyMedium,
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 16),
                                    Container(
                                      width: 60,
                                      alignment: Alignment.topCenter,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        decoration: BoxDecoration(
                                          color: Theme.of(context).scaffoldBackgroundColor,
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(color: Theme.of(context).dividerColor),
                                        ),
                                        child: Text(
                                          item['score'].toString(),
                                          style: const TextStyle(fontWeight: FontWeight.bold),
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 48),

                  // --- SUBMISSION ---
                  _buildSectionHeader(AppHelper.translate('your_work')),
                  Obx(() {
                    final submission = _getStudentSubmission();

                    // Access Control for Group Tasks
                    if (isGroupTask && !_canSubmit() && submission == null) {
                      // We already show a big "Member View" notification at the top,
                      // so here we can just show a disabled state or minimal info.
                      return _buildMinimalCard(
                        child: Center(
                          child: Column(
                            children: [
                              Icon(EvaIcons.lockOutline, size: 32, color: Theme.of(context).disabledColor),
                              const SizedBox(height: 12),
                              Text(
                                "Submission restricted to group leader",
                                style: TextStyle(color: Theme.of(context).disabledColor),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: [
                        if (_canSubmit() && (submission == null || isEditing.value))
                          _buildMinimalCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isEditing.value ? 'Edit your response' : 'Write your response',
                                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 16),
                                Obx(
                                  () => isSubmissionWindowOpen.value
                                      ? CustomTextArea(
                                          contents: submissionContent,
                                          isEditing: isEditing,
                                          onSaveContent: (content) async {},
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
                                          hintText: 'Type your answer here or attach files...',
                                          enableImageButtons: true,
                                          enableAudio: false,
                                        )
                                      : Container(
                                          padding: const EdgeInsets.all(16),
                                          width: double.infinity,
                                          decoration: BoxDecoration(
                                            color: Colors.orange.withOpacity(0.05),
                                            borderRadius: BorderRadius.circular(12),
                                            border: Border.all(color: Colors.orange.withOpacity(0.2)),
                                          ),
                                          child: Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Icon(EvaIcons.clockOutline, color: Colors.orange[800], size: 20),
                                              const SizedBox(width: 8),
                                              Text(
                                                'Submissions are currently closed.',
                                                style: TextStyle(color: Colors.orange[800], fontWeight: FontWeight.w600),
                                              ),
                                            ],
                                          ),
                                        ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 20),
                        if (controller.isLoading.value) const SizedBox(height: 120, child: LoadingAnimationWidget()) else if (submission != null) _buildSubmissionDetails(submission),
                      ],
                    );
                  }),
                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmissionDetails(TaskSubmission submission) {
    Color statusColor;
    String statusText = submission.status?.toSentenceCase() ?? 'Unknown';

    switch (submission.status) {
      case 'graded':
        statusColor = Colors.green;
        break;
      case 'pending':
        statusColor = const Color(0xFF6A82FB);
        break;
      default:
        statusColor = Colors.grey;
    }

    return _buildMinimalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Submission Receipt',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(color: statusColor, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          if (!isEditing.value) ...[
            ...submission.submissionData?.map(
                  (data) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: CustomContentWidget(data: data.toMap(), fontSize: 15),
                  ),
                ) ??
                [],
          ],
          if (submission.revisionData?.isNotEmpty ?? false) ...[
            const SizedBox(height: 24),
            _buildSectionHeader('Revisions'),
            ...submission.revisionData!.map((d) => CustomContentWidget(data: d.toMap())),
          ],
          if (submission.attachments?.isNotEmpty ?? false) ...[
            const SizedBox(height: 24),
            _buildSectionHeader('Attachments'),
            ...submission.attachments!.map((d) => CustomContentWidget(data: d.toMap())),
          ],
          if ((submission.rubrics?.isNotEmpty ?? false) || submission.feedback != null || submission.grade != null) ...[
            Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Divider(
                height: 1,
                thickness: 0.5,
                color: Theme.of(context).dividerColor,
              ),
            ),
            Row(
              children: [
                Icon(EvaIcons.messageSquareOutline, size: 20, color: Theme.of(context).primaryColor),
                const SizedBox(width: 10),
                Text(
                  'Instructor Feedback',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (submission.rubrics?.isNotEmpty ?? false) ...[
              Container(
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: Colors.green.withOpacity(0.5), width: 3)),
                ),
                padding: const EdgeInsets.only(left: 12),
                child: Column(
                  children: submission.rubrics!
                      .map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(r['description'] ?? '', style: const TextStyle(fontStyle: FontStyle.italic)),
                              ),
                              Text(
                                '+${r['score']}',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green),
                              ),
                            ],
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
            if (submission.feedback != null) ...[
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.03),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(submission.feedback!, style: const TextStyle(height: 1.5)),
              ),
            ],
            if (submission.grade != null) ...[
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerRight,
                child: Builder(
                  builder: (context) {
                    final int grade = submission.grade!;
                    final int totalPossible = widget.activity.taskRubric?.fold<int>(0, (sum, item) => sum + ((item['score'] as int?) ?? 0)) ?? 0;

                    String gradeString;
                    if (totalPossible > 0) {
                      final double percentage = (grade / totalPossible) * 100;
                      gradeString = '$grade/$totalPossible (${percentage.toStringAsFixed(0)}%)';
                    } else {
                      gradeString = '$grade';
                    }

                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Final Grade: ',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Theme.of(context).hintColor),
                        ),
                        Text(
                          gradeString,
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ],

          // --- SUBMISSION LOG SECTION ---
          if (submission.submissionLog != null && submission.submissionLog!.isNotEmpty) ...[
            Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Divider(height: 1, thickness: 0.5, color: Theme.of(context).dividerColor),
            ),
            _buildSectionHeader('Submission Activity'),
            const SizedBox(height: 8),
            Builder(
              builder: (context) {
                var logs = List<SubmissionLog>.from(submission.submissionLog!);
                logs.sort((a, b) => b.timestamp.compareTo(a.timestamp));
                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: logs.length,
                  itemBuilder: (context, index) {
                    final log = logs[index];
                    final isLast = index == logs.length - 1;
                    return _buildTimelineItem(log, isLast);
                  },
                );
              },
            ),
          ],

          if (!isEditing.value && submission.status == 'pending' && (controller.isTeacherOrAdmin() || submission.submittedBy == userController.userData.value?.id)) ...[
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: 160,
                child: DynamicButton(
                  onTap: () => _editSubmission(submission),
                  builder: (isHovered) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(EvaIcons.editOutline, size: 18, color: Colors.white),
                      const SizedBox(width: 8),
                      const Text(
                        'Edit Response',
                        style: TextStyle(fontSize: 13, color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  backgroundColor: Theme.of(context).primaryColor,
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
