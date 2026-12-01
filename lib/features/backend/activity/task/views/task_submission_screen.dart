import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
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
  final RxList<Map<String, dynamic>> submissionContent = <Map<String, dynamic>>[].obs;
  final RxBool isEditing = false.obs;
  TaskSubmission? editingSubmission;
  final RxBool isSubmissionWindowOpen = false.obs;

  // Timer for countdown
  Timer? _timer;
  final ValueNotifier<Duration> _timeRemaining = ValueNotifier<Duration>(Duration.zero);
  final ValueNotifier<bool> _isExpired = ValueNotifier<bool>(false);

  // Futuristic Palette
  final Color _tealAccent = const Color(0xFF14B8A6);
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _amberSoft = const Color(0xFFF59E0B);
  final Color _roseSoft = const Color(0xFFEF4444);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.07) : Theme.of(context).dividerColor.withOpacity(0.09);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.55);

  Timestamp? get _startTimeStamp => widget.activity.classSchedules?[widget.classroomId]?['startTime'] as Timestamp?;

  Timestamp? get _endTimeStamp => widget.activity.classSchedules?[widget.classroomId]?['endTime'] as Timestamp?;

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
    _checkSubmissionWindow();
    _startCountdown();
  }

  void _checkSubmissionWindow() async {
    isSubmissionWindowOpen.value = await controller.isSubmissionWindowOpen();
  }

  void _startCountdown() {
    final endTimeStamp = _endTimeStamp;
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
      if (_timeRemaining.value != Duration.zero) {
        _timeRemaining.value = Duration.zero;
      }
      _timer?.cancel();
    } else {
      if (_isExpired.value) _isExpired.value = false;
      _timeRemaining.value = difference;
    }
  }

  @override
  void dispose() {
    Get.delete<TaskSubmissionController>(tag: widget.activity.id);
    _scrollController.dispose();
    _timeRemaining.dispose();
    _isExpired.dispose();
    _timer?.cancel();
    super.dispose();
  }

  String _formatTimestamp(Timestamp? timestamp) {
    if (timestamp == null) return AppHelper.translate('not_set');
    return DateFormat('dd MMM yyyy, hh:mm a').format(timestamp.toDate());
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
    submissionContent.assignAll(
      submission.submissionData?.map((data) => data.toMap()) ?? [],
    );
  }

  void _downloadAttachment() async {
    if (widget.activity.attachment != null && widget.activity.attachment!.isNotEmpty) {
      try {
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: 'task_attachment_${widget.activity.title}',
            link: LinkDetails(link: widget.activity.attachment!),
            fileExtension: 'pdf',
            mimeType: MimeType.other,
          );
        } else {
          final saveAs = await FileSaver.instance.saveAs(
            name: 'task_attachment_${widget.activity.title}',
            link: LinkDetails(link: widget.activity.attachment!),
            fileExtension: 'pdf',
            mimeType: MimeType.other,
          );
          if (saveAs == null) return;
        }
        if (context.mounted) {
          AppSnackbar.success(
            context,
            AppHelper.translate('attachment_downloaded_successfully'),
          );
        }
      } catch (e) {
        if (context.mounted) {
          AppSnackbar.error(
            context,
            AppHelper.translate(
              'error_downloading_attachment',
              args: [e.toString()],
            ),
          );
        }
      }
    }
  }

  // --- UI HELPERS ---
  Widget _buildMinimalCard({
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF161C2A) : _cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor, width: 1),
      ),
      child: child,
    );
  }

  Widget _buildSectionHeader(String title, [IconData? icon]) {
    return Padding(
      padding: const EdgeInsets.only(top: 4.0, bottom: 10),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13.5, color: _tealAccent),
            const SizedBox(width: 6),
          ],
          Text(
            title.toUpperCase(),
            style: TextStyle(
              color: _tealAccent,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w800,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              color: _tealAccent.withOpacity(0.1),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 15, color: _tealAccent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 10, color: _textSub)),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _textMain,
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
    if (_endTimeStamp == null) return const SizedBox.shrink();
    return ValueListenableBuilder<bool>(
      valueListenable: _isExpired,
      builder: (context, isExpired, _) {
        if (isExpired) {
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: _roseSoft.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _roseSoft.withOpacity(0.25)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.lock_2_line, size: 12, color: _roseSoft),
                const SizedBox(width: 4),
                Text(
                  AppHelper.translate('closed').toUpperCase(),
                  style: TextStyle(
                    color: _roseSoft,
                    fontWeight: FontWeight.w800,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          );
        }
        return ValueListenableBuilder<Duration>(
          valueListenable: _timeRemaining,
          builder: (context, duration, _) {
            Color badgeColor = duration.inHours < 24 ? _roseSoft : (duration.inDays < 3 ? _amberSoft : _emeraldSoft);
            String timeString = duration.inDays > 0 ? '${duration.inDays}d ${duration.inHours % 24}h' : '${duration.inHours % 24}h ${duration.inMinutes % 60}m';

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: badgeColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: badgeColor.withOpacity(0.3)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(EvaIcons.clockOutline, size: 12, color: badgeColor),
                  const SizedBox(width: 4),
                  Text(
                    timeString,
                    style: TextStyle(
                      color: badgeColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 10,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildSmartNotificationCard(TaskSubmission? submission) {
    String title = '', message = '';
    Color color = Colors.grey;
    IconData icon = EvaIcons.infoOutline;

    final due = _endTimeStamp?.toDate();
    final bool isClosed = due != null && DateTime.now().isAfter(due);
    final bool isGroup = controller.isGroupTask();
    final bool isLeader = _canSubmit();

    if (isGroup && !isLeader && submission == null) {
      final group = _getStudentGroup();
      title = AppHelper.translate('member_view');
      message = AppHelper.translate(
        'only_leader_can_submit',
        args: [
          _getStudent(group?.leaderId ?? '')?.name ?? AppHelper.translate('the_leader'),
        ],
      );
      color = const Color(0xFF3B82F6);
      icon = EvaIcons.peopleOutline;
    } else if (submission == null) {
      if (isClosed) {
        title = AppHelper.translate('missing_submission');
        message = AppHelper.translate('missing_submission_desc');
        color = _roseSoft;
        icon = EvaIcons.alertCircleOutline;
      } else {
        title = isGroup ? AppHelper.translate('group_submission_needed') : AppHelper.translate('action_needed');
        message = isGroup ? AppHelper.translate('group_submission_desc') : AppHelper.translate('action_needed_desc');
        color = _amberSoft;
        icon = EvaIcons.bellOutline;
      }
    } else {
      String status = submission.status?.toLowerCase() ?? 'pending';
      if (status.contains('accepted')) {
        title = AppHelper.translate('great_job');
        message = AppHelper.translate('submission_accepted');
        color = _emeraldSoft;
        icon = EvaIcons.checkmarkCircle2Outline;
      } else if (status.contains('rejected')) {
        title = AppHelper.translate('action_required');
        message = AppHelper.translate('submission_returned');
        color = _roseSoft;
        icon = EvaIcons.closeCircleOutline;
      } else {
        title = AppHelper.translate('under_review');
        message = AppHelper.translate('under_review_desc');
        color = _primarySoft;
        icon = EvaIcons.loaderOutline;
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withOpacity(_isDark ? 0.12 : 0.08),
        border: Border.all(color: color.withOpacity(0.28)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: color,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: _textMain.withOpacity(0.85),
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupInfoCard() {
    final group = _getStudentGroup();
    final groupIndex = _getStudentGroupIndex();
    if (group == null) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildSectionHeader(
          AppHelper.translate('your_group'),
          Remix.team_line,
        ),
        _buildMinimalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppHelper.translate('group', args: [groupIndex.toString()]),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _textMain,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _tealAccent.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${group.memberIds.length} ${AppHelper.translate("members")}',
                      style: TextStyle(
                        fontSize: 10,
                        color: _tealAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: group.memberIds.map((memberId) {
                  final member = _getStudent(memberId);
                  final isLeader = group.leaderId == memberId;
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: isLeader ? _tealAccent.withOpacity(0.45) : _borderColor,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      color: isLeader ? _tealAccent.withOpacity(0.08) : _scaffoldBg,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 8,
                          backgroundColor: AppHelper.getBgImageColor(memberId),
                          backgroundImage: member?.image != null ? NetworkImage(member!.image!) : null,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          member?.name?.split(' ').first ?? AppHelper.translate('unknown'),
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: isLeader ? FontWeight.w700 : FontWeight.w500,
                            color: isLeader ? _tealAccent : _textMain,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
      ],
    );
  }

  Widget _buildTimelineItem(SubmissionLog log, bool isLast) {
    Color color = log.status.contains('accepted') ? _emeraldSoft : (log.status.contains('rejected') ? _roseSoft : _primarySoft);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: _cardBg, width: 2),
                ),
              ),
              if (!isLast) Expanded(child: Container(width: 1.5, color: _borderColor)),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    log.status.replaceAll('_', ' ').capitalizeFirst ?? log.status,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 11.5,
                      color: _textMain,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    DateFormat('MMM d, h:mm a').format(log.timestamp.toDate()),
                    style: TextStyle(fontSize: 10, color: _textSub),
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
    final isGroupTask = controller.isGroupTask();

    // Zero individual AppBar — integrates 100% seamlessly into ActivityDetailWrapper
    return Scaffold(
      backgroundColor: _scaffoldBg,
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              border: Border.all(color: _borderColor, width: 1),
              boxShadow: [
                if (isDesktop && !_isDark)
                  BoxShadow(
                    color: _tealAccent.withOpacity(0.06),
                    blurRadius: 32,
                    spreadRadius: -4,
                    offset: const Offset(0, 8),
                  ),
              ],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              child: CustomScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        isDesktop ? 28 : 16,
                        18,
                        isDesktop ? 28 : 16,
                        80,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // --- 1. HERO HEADER & LIVE COUNTDOWN ---
                          Obx(() {
                            final submission = _getStudentSubmission();
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: _tealAccent.withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: _tealAccent.withOpacity(0.3),
                                        ),
                                      ),
                                      child: Icon(
                                        Remix.task_line,
                                        color: _tealAccent,
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            widget.activity.title,
                                            style: TextStyle(
                                              fontSize: 15.5,
                                              fontWeight: FontWeight.w800,
                                              color: _textMain,
                                              letterSpacing: -0.2,
                                            ),
                                          ),
                                          if (widget.activity.briefDescription?.isNotEmpty == true) ...[
                                            const SizedBox(height: 3),
                                            Text(
                                              widget.activity.briefDescription!,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: _textSub,
                                                height: 1.4,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    _buildCountdownBadge(),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                _buildSmartNotificationCard(submission),
                              ],
                            );
                          }),
                          const SizedBox(height: 18),

                          if (isGroupTask)
                            Obx(
                              () => controller.isStudentLoaded.value ? _buildGroupInfoCard() : const SizedBox.shrink(),
                            ),

                          // --- 2. TASK METADATA BENTO GRID ---
                          _buildSectionHeader(
                            AppHelper.translate('task_details'),
                            Remix.information_line,
                          ),
                          _buildMinimalCard(
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildInfoRow(
                                        AppHelper.translate('start_date'),
                                        _formatTimestamp(_startTimeStamp),
                                        EvaIcons.calendarOutline,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _buildInfoRow(
                                        AppHelper.translate('due_date'),
                                        _formatTimestamp(_endTimeStamp),
                                        EvaIcons.flagOutline,
                                      ),
                                    ),
                                  ],
                                ),
                                Divider(
                                  height: 20,
                                  thickness: 1,
                                  color: _borderColor,
                                ),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildInfoRow(
                                        AppHelper.translate('passing_grade'),
                                        '${widget.activity.taskPassingGrade ?? 0} ${AppHelper.translate("pts")}',
                                        EvaIcons.awardOutline,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _buildInfoRow(
                                        AppHelper.translate('type'),
                                        widget.activity.taskIsGroupTask?[widget.classroomId] == true ? AppHelper.translate('group_task') : AppHelper.translate('individual'),
                                        EvaIcons.peopleOutline,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),

                          // --- 3. INSTRUCTIONS & ATTACHMENT ---
                          _buildSectionHeader(
                            AppHelper.translate('instruction'),
                            Remix.file_list_3_line,
                          ),
                          _buildMinimalCard(
                            child: (widget.activity.taskContent ?? []).isEmpty
                                ? Text(
                                    AppHelper.translate(
                                      'no_instructions_provided',
                                    ),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: _textSub,
                                    ),
                                  )
                                : Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: (widget.activity.taskContent ?? [])
                                        .map(
                                          (content) => Padding(
                                            padding: const EdgeInsets.only(
                                              bottom: 10,
                                            ),
                                            child: CustomContentWidget(
                                              data: content,
                                              fontSize: 12,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                          ),

                          if (widget.activity.attachment != null && widget.activity.attachment!.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _downloadAttachment,
                                icon: const Icon(
                                  EvaIcons.downloadOutline,
                                  size: 16,
                                ),
                                label: Text(
                                  AppHelper.translate('download_attachment'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 13),
                                  side: BorderSide(
                                    color: _tealAccent.withOpacity(0.35),
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  foregroundColor: _tealAccent,
                                ),
                              ),
                            ),
                          ],

                          // --- 4. GRADING RUBRIC ---
                          if ((widget.activity.taskRubric ?? []).isNotEmpty) ...[
                            const SizedBox(height: 18),
                            _buildSectionHeader(
                              AppHelper.translate('rubric'),
                              Remix.scales_3_line,
                            ),
                            Container(
                              decoration: BoxDecoration(
                                color: _isDark ? const Color(0xFF161C2A) : _cardBg,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: _borderColor),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 10,
                                    ),
                                    color: _scaffoldBg,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            AppHelper.translate('criteria').toUpperCase(),
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: _textSub,
                                              fontSize: 9.5,
                                              letterSpacing: 0.8,
                                            ),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 50,
                                          child: Text(
                                            AppHelper.translate('pts').toUpperCase(),
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color: _textSub,
                                              fontSize: 9.5,
                                              letterSpacing: 0.8,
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
                                    separatorBuilder: (c, i) => Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: _borderColor,
                                    ),
                                    itemBuilder: (context, index) {
                                      final item = widget.activity.taskRubric![index];
                                      return Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 11,
                                        ),
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                (item['description']?.isNotEmpty == true) ? item['description'] : (item['content'] ?? ''),
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: _textMain,
                                                  height: 1.4,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Container(
                                              width: 46,
                                              padding: const EdgeInsets.symmetric(
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: _tealAccent.withOpacity(0.12),
                                                borderRadius: BorderRadius.circular(7),
                                                border: Border.all(
                                                  color: _tealAccent.withOpacity(0.3),
                                                ),
                                              ),
                                              child: Text(
                                                item['score'].toString(),
                                                style: TextStyle(
                                                  fontWeight: FontWeight.w800,
                                                  fontSize: 11,
                                                  color: _tealAccent,
                                                ),
                                                textAlign: TextAlign.center,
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

                          const SizedBox(height: 22),

                          // --- 5. STUDENT WORK & SUBMISSION COMPOSER ---
                          _buildSectionHeader(
                            AppHelper.translate('your_work'),
                            Remix.edit_box_line,
                          ),
                          Obx(() {
                            final submission = _getStudentSubmission();

                            if (isGroupTask && !_canSubmit() && submission == null) {
                              return _buildMinimalCard(
                                child: Center(
                                  child: Column(
                                    children: [
                                      Icon(
                                        EvaIcons.lockOutline,
                                        size: 24,
                                        color: _textSub,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        AppHelper.translate(
                                          'submission_restricted',
                                        ),
                                        style: TextStyle(
                                          color: _textSub,
                                          fontSize: 12,
                                        ),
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
                                          isEditing.value
                                              ? AppHelper.translate(
                                                  'edit_response',
                                                )
                                              : AppHelper.translate(
                                                  'write_response',
                                                ),
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: _textMain,
                                          ),
                                        ),
                                        const SizedBox(height: 12),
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
                                                  hintText: AppHelper.translate(
                                                    'type_your_answer_here',
                                                  ),
                                                  enableImageButtons: true,
                                                  enableAudio: false,
                                                )
                                              : Container(
                                                  padding: const EdgeInsets.all(12),
                                                  decoration: BoxDecoration(
                                                    color: _amberSoft.withOpacity(0.1),
                                                    borderRadius: BorderRadius.circular(
                                                      10,
                                                    ),
                                                    border: Border.all(
                                                      color: _amberSoft.withOpacity(0.25),
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisAlignment: MainAxisAlignment.center,
                                                    children: [
                                                      Icon(
                                                        EvaIcons.clockOutline,
                                                        color: _amberSoft,
                                                        size: 16,
                                                      ),
                                                      const SizedBox(width: 8),
                                                      Text(
                                                        AppHelper.translate(
                                                          'submissions_are_closed',
                                                        ),
                                                        style: TextStyle(
                                                          color: _amberSoft,
                                                          fontSize: 12,
                                                          fontWeight: FontWeight.w700,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                        ),
                                      ],
                                    ),
                                  ),
                                const SizedBox(height: 14),
                                if (controller.isLoading.value)
                                  const SizedBox(
                                    height: 80,
                                    child: LoadingAnimationWidget(height: 30),
                                  )
                                else if (submission != null)
                                  _buildSubmissionDetails(submission),
                              ],
                            );
                          }),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSubmissionDetails(TaskSubmission submission) {
    Color statusColor = submission.status == 'graded' || submission.status?.contains('accepted') == true ? _emeraldSoft : (submission.status == 'pending' ? _primarySoft : _textSub);
    String statusText = submission.status?.toSentenceCase() ?? AppHelper.translate('unknown');

    return _buildMinimalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Remix.ri_file_check_line, size: 16, color: statusColor),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate('submission_receipt'),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: _textMain,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: statusColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!isEditing.value) ...[
            if (submission.submissionData?.isEmpty ?? true)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Text(
                    AppHelper.translate('no_text_content_provided'),
                    style: TextStyle(color: _textSub, fontSize: 12),
                  ),
                ),
              ),
            ...?submission.submissionData?.map(
              (data) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: CustomContentWidget(data: data.toMap(), fontSize: 12),
              ),
            ),
          ],
          if (submission.revisionData?.isNotEmpty ?? false) ...[
            const SizedBox(height: 14),
            _buildSectionHeader(AppHelper.translate('revisions')),
            ...submission.revisionData!.map(
              (d) => CustomContentWidget(data: d.toMap(), fontSize: 12),
            ),
          ],
          if (submission.attachments?.isNotEmpty ?? false) ...[
            const SizedBox(height: 14),
            _buildSectionHeader(AppHelper.translate('attachments')),
            ...submission.attachments!.map(
              (d) => CustomContentWidget(data: d.toMap(), fontSize: 12),
            ),
          ],
          if ((submission.rubrics?.isNotEmpty ?? false) || submission.feedback != null || submission.grade != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1, color: _borderColor),
            ),
            Row(
              children: [
                Icon(
                  EvaIcons.messageSquareOutline,
                  size: 16,
                  color: _tealAccent,
                ),
                const SizedBox(width: 8),
                Text(
                  AppHelper.translate('instructor_feedback'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: _textMain,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (submission.rubrics?.isNotEmpty ?? false) ...[
              Container(
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: _emeraldSoft.withOpacity(0.55),
                      width: 2,
                    ),
                  ),
                ),
                padding: const EdgeInsets.only(left: 10),
                child: Column(
                  children: submission.rubrics!
                      .map(
                        (r) => Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  r['description'] ?? '',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontStyle: FontStyle.italic,
                                    color: _textSub,
                                  ),
                                ),
                              ),
                              Text(
                                '+${r['score']}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 11,
                                  color: _emeraldSoft,
                                ),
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
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _borderColor),
                ),
                child: Text(
                  submission.feedback!,
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.5,
                    color: _textMain,
                  ),
                ),
              ),
            ],
            if (submission.grade != null) ...[
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: Builder(
                  builder: (context) {
                    final int grade = submission.grade!;
                    final int totalPossible =
                        widget.activity.taskRubric?.fold<int>(
                          0,
                          (sum, item) => sum + ((item['score'] as int?) ?? 0),
                        ) ??
                        0;
                    String gradeString = totalPossible > 0 ? '$grade/$totalPossible (${((grade / totalPossible) * 100).toStringAsFixed(0)}%)' : '$grade';
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${AppHelper.translate("final_grade")}: ',
                          style: TextStyle(fontSize: 11, color: _textSub),
                        ),
                        Text(
                          gradeString,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: _emeraldSoft,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ],
          if (submission.submissionLog != null && submission.submissionLog!.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Divider(height: 1, color: _borderColor),
            ),
            _buildSectionHeader(
              AppHelper.translate('activity_log'),
              Remix.history_line,
            ),
            const SizedBox(height: 6),
            Builder(
              builder: (context) {
                var logs = List<SubmissionLog>.from(submission.submissionLog!);
                logs.sort((a, b) => b.timestamp.compareTo(a.timestamp));
                return ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: logs.length,
                  itemBuilder: (context, index) => _buildTimelineItem(
                    logs[index],
                    index == logs.length - 1,
                  ),
                );
              },
            ),
          ],
          if (!isEditing.value && submission.status == 'pending' && (controller.isTeacherOrAdmin() || submission.submittedBy == userController.userData.value?.id)) ...[
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: 145,
                child: DynamicButton(
                  onTap: () => _editSubmission(submission),
                  builder: (isHovered) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        EvaIcons.editOutline,
                        size: 15,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate('edit_response'),
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  backgroundColor: _tealAccent,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
