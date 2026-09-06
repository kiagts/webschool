import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/config/routes/app_routes.dart';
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

  // --- Design Variables ---
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.6);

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
    if (timestamp == null) return AppHelper.translate("not_set");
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
    final index = groups.indexWhere((g) => g.leaderId == user.id || g.memberIds.contains(user.id));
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
        if (context.mounted) AppSnackbar.success(context, AppHelper.translate("attachment_downloaded_successfully"));
      } catch (e) {
        if (context.mounted) AppSnackbar.error(context, AppHelper.translate("error_downloading_attachment", args: [e.toString()]));
      }
    }
  }

  PreferredSizeWidget _buildCompactAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      iconTheme: IconThemeData(color: _textMain),
      leading: IconButton(
        onPressed: () => AppRoutes.goBack(context: context),
        icon: const Icon(EvaIcons.arrowBack, size: 22),
      ),
      title: ValueListenableBuilder<bool>(
        valueListenable: _showTitleInAppBar,
        builder: (context, showTitle, _) {
          return AnimatedOpacity(
            opacity: showTitle ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 200),
            child: Text(
              widget.activity.title.toUpperCase(),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
            ),
          );
        },
      ),
      actions: [Center(child: _buildCountdownBadge())],
    );
  }

  // --- UI HELPERS ---
  Widget _buildMinimalCard({required Widget child, EdgeInsetsGeometry? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor, width: 1),
      ),
      child: child,
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 8.0, bottom: 12),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(color: _textSub, letterSpacing: 1.2, fontWeight: FontWeight.w600, fontSize: 11),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.08), borderRadius: BorderRadius.circular(8)),
            child: Icon(icon, size: 16, color: Theme.of(context).primaryColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 10, color: _textSub)),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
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
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: _scaffoldBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_clock, size: 12, color: _textSub),
                const SizedBox(width: 4),
                Text(
                  AppHelper.translate("closed"),
                  style: TextStyle(color: _textSub, fontWeight: FontWeight.w600, fontSize: 10),
                ),
              ],
            ),
          );
        }
        return ValueListenableBuilder<Duration>(
          valueListenable: _timeRemaining,
          builder: (context, duration, _) {
            Color badgeColor = duration.inHours < 24 ? const Color(0xFFEF4444) : (duration.inDays < 3 ? const Color(0xFFF59E0B) : const Color(0xFF10B981));
            String timeString = duration.inDays > 0 ? "${duration.inDays}d ${duration.inHours % 24}h" : "${duration.inHours % 24}h ${duration.inMinutes % 60}m";

            return Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: badgeColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: badgeColor.withOpacity(0.2)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(EvaIcons.clockOutline, size: 12, color: badgeColor),
                  const SizedBox(width: 4),
                  Text(
                    timeString,
                    style: TextStyle(color: badgeColor, fontWeight: FontWeight.w600, fontSize: 10),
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
    String title = "", message = "";
    Color color = Colors.grey;
    IconData icon = EvaIcons.infoOutline;

    final endTimeStamp = widget.activity.classSchedules![widget.classroomId]!['endTime'];
    final due = endTimeStamp?.toDate();
    final bool isClosed = due != null && DateTime.now().isAfter(due);
    final bool isGroup = controller.isGroupTask();
    final bool isLeader = _canSubmit();

    if (isGroup && !isLeader && submission == null) {
      final group = _getStudentGroup();
      title = AppHelper.translate("member_view");
      message = AppHelper.translate("only_leader_can_submit", args: [_getStudent(group?.leaderId ?? '')?.name ?? AppHelper.translate("the_leader")]);
      color = const Color(0xFF3B82F6);
      icon = EvaIcons.peopleOutline;
    } else if (submission == null) {
      if (isClosed) {
        title = AppHelper.translate("missing_submission");
        message = AppHelper.translate("missing_submission_desc");
        color = const Color(0xFFEF4444);
        icon = EvaIcons.alertCircleOutline;
      } else {
        title = isGroup ? AppHelper.translate("group_submission_needed") : AppHelper.translate("action_needed");
        message = isGroup ? AppHelper.translate("group_submission_desc") : AppHelper.translate("action_needed_desc");
        color = const Color(0xFFF59E0B);
        icon = EvaIcons.bellOutline;
      }
    } else {
      String status = submission.status?.toLowerCase() ?? 'pending';
      if (status.contains('accepted')) {
        title = AppHelper.translate("great_job");
        message = AppHelper.translate("submission_accepted");
        color = const Color(0xFF10B981);
        icon = EvaIcons.checkmarkCircle2Outline;
      } else if (status.contains('rejected')) {
        title = AppHelper.translate("action_required");
        message = AppHelper.translate("submission_returned");
        color = const Color(0xFFEF4444);
        icon = EvaIcons.closeCircleOutline;
      } else {
        title = AppHelper.translate("under_review");
        message = AppHelper.translate("under_review_desc");
        color = const Color(0xFF3B82F6);
        icon = EvaIcons.loaderOutline;
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        border: Border.all(color: color.withOpacity(0.2)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: color),
                ),
                const SizedBox(height: 2),
                Text(message, style: TextStyle(fontSize: 11, color: _textSub, height: 1.4)),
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
        _buildSectionHeader(AppHelper.translate("your_group")),
        _buildMinimalCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    AppHelper.translate("group", args: [groupIndex.toString()]),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(4)),
                    child: Text(
                      "${group.memberIds.length} ${AppHelper.translate('members')}",
                      style: TextStyle(fontSize: 10, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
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
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      border: Border.all(color: isLeader ? Theme.of(context).primaryColor.withOpacity(0.4) : _borderColor),
                      borderRadius: BorderRadius.circular(20),
                      color: isLeader ? Theme.of(context).primaryColor.withOpacity(0.05) : _scaffoldBg,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(radius: 8, backgroundColor: AppHelper.getBgImageColor(memberId), backgroundImage: member?.image != null ? NetworkImage(member!.image!) : null),
                        const SizedBox(width: 6),
                        Text(
                          member?.name?.split(' ').first ?? AppHelper.translate('unknown'),
                          style: TextStyle(fontSize: 10, fontWeight: isLeader ? FontWeight.w600 : FontWeight.normal, color: isLeader ? Theme.of(context).primaryColor : _textMain),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildTimelineItem(SubmissionLog log, bool isLast) {
    Color color = log.status.contains('accepted') ? const Color(0xFF10B981) : (log.status.contains('rejected') ? const Color(0xFFEF4444) : Theme.of(context).primaryColor);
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
              padding: const EdgeInsets.only(bottom: 16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    log.status.replaceAll('_', ' ').capitalizeFirst ?? log.status,
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: _textMain),
                  ),
                  const SizedBox(height: 2),
                  Text(DateFormat('MMM d, h:mm a').format(log.timestamp.toDate()), style: TextStyle(fontSize: 10, color: _textSub)),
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

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildCompactAppBar(),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: CustomScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: isDesktop ? 32 : 16, vertical: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // --- HEADER ---
                          Obx(() {
                            final submission = _getStudentSubmission();
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.activity.title,
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: _textMain, letterSpacing: -0.2),
                                ),
                                if (widget.activity.briefDescription?.isNotEmpty == true) ...[
                                  const SizedBox(height: 6),
                                  Text(widget.activity.briefDescription!, style: TextStyle(fontSize: 12, color: _textSub)),
                                ],
                                const SizedBox(height: 20),
                                _buildSmartNotificationCard(submission),
                              ],
                            );
                          }),
                          const SizedBox(height: 24),

                          if (isGroupTask) Obx(() => controller.isStudentLoaded.value ? _buildGroupInfoCard() : const SizedBox.shrink()),

                          // --- TASK DETAILS ---
                          _buildSectionHeader(AppHelper.translate('task_details')),
                          _buildMinimalCard(
                            child: Column(
                              children: [
                                Row(
                                  children: [
                                    Expanded(child: _buildInfoRow(AppHelper.translate('start_date'), _formatTimestamp(widget.activity.classSchedules![widget.classroomId]!['startTime']), EvaIcons.calendarOutline)),
                                    const SizedBox(width: 12),
                                    Expanded(child: _buildInfoRow(AppHelper.translate('due_date'), _formatTimestamp(widget.activity.classSchedules![widget.classroomId]!['endTime']), EvaIcons.flagOutline)),
                                  ],
                                ),
                                Divider(height: 24, thickness: 1, color: _borderColor),
                                Row(
                                  children: [
                                    Expanded(child: _buildInfoRow(AppHelper.translate('passing_grade'), '${widget.activity.taskPassingGrade ?? 0} ${AppHelper.translate('pts')}', EvaIcons.awardOutline)),
                                    const SizedBox(width: 12),
                                    Expanded(child: _buildInfoRow(AppHelper.translate('type'), widget.activity.taskIsGroupTask?[widget.classroomId] == true ? AppHelper.translate('group_task') : AppHelper.translate('individual'), EvaIcons.peopleOutline)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 24),

                          // --- INSTRUCTIONS ---
                          _buildSectionHeader(AppHelper.translate('instruction')),
                          _buildMinimalCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: (widget.activity.taskContent ?? [])
                                  .map(
                                    (content) => Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: CustomContentWidget(data: content, fontSize: 12),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ),

                          if (widget.activity.attachment != null && widget.activity.attachment!.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                onPressed: _downloadAttachment,
                                icon: const Icon(EvaIcons.downloadOutline, size: 16),
                                label: Text(AppHelper.translate('download_attachment'), style: const TextStyle(fontSize: 12)),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                  side: BorderSide(color: _borderColor),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  foregroundColor: _textMain,
                                ),
                              ),
                            ),
                          ],

                          // --- RUBRIC ---
                          if ((widget.activity.taskRubric ?? []).isNotEmpty) ...[
                            const SizedBox(height: 24),
                            _buildSectionHeader(AppHelper.translate('rubric')),
                            Container(
                              decoration: BoxDecoration(
                                color: _cardBg,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: _borderColor),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                                    color: _scaffoldBg,
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            AppHelper.translate("criteria"),
                                            style: TextStyle(fontWeight: FontWeight.w600, color: _textSub, fontSize: 10, letterSpacing: 1.0),
                                          ),
                                        ),
                                        SizedBox(
                                          width: 40,
                                          child: Text(
                                            AppHelper.translate("pts"),
                                            textAlign: TextAlign.center,
                                            style: TextStyle(fontWeight: FontWeight.w600, color: _textSub, fontSize: 10, letterSpacing: 1.0),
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
                                    separatorBuilder: (c, i) => Divider(height: 1, thickness: 1, color: _borderColor),
                                    itemBuilder: (context, index) {
                                      final item = widget.activity.taskRubric![index];
                                      return Padding(
                                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                        child: Row(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                (item['description']?.isNotEmpty == true) ? item['description'] : (item['content'] ?? ''),
                                                style: TextStyle(fontSize: 11, color: _textSub, height: 1.4),
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Container(
                                              width: 40,
                                              padding: const EdgeInsets.symmetric(vertical: 4),
                                              decoration: BoxDecoration(
                                                color: _scaffoldBg,
                                                borderRadius: BorderRadius.circular(6),
                                                border: Border.all(color: _borderColor),
                                              ),
                                              child: Text(
                                                item['score'].toString(),
                                                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: _textMain),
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

                          const SizedBox(height: 32),

                          // --- SUBMISSION ---
                          _buildSectionHeader(AppHelper.translate('your_work')),
                          Obx(() {
                            final submission = _getStudentSubmission();

                            if (isGroupTask && !_canSubmit() && submission == null) {
                              return Center(
                                child: Column(
                                  children: [
                                    Icon(EvaIcons.lockOutline, size: 24, color: _textSub),
                                    const SizedBox(height: 8),
                                    Text(AppHelper.translate("submission_restricted"), style: TextStyle(color: _textSub, fontSize: 12)),
                                  ],
                                ),
                              );
                            }

                            return Column(
                              children: [
                                if (_canSubmit() && (submission == null || isEditing.value))
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isEditing.value ? AppHelper.translate("edit_response") : AppHelper.translate("write_response"),
                                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
                                      ),
                                      const SizedBox(height: 12),
                                      Obx(
                                        () => isSubmissionWindowOpen.value
                                            ? CustomTextArea(
                                                contents: submissionContent,
                                                isEditing: isEditing,
                                                onSaveContent: (content) async {},
                                                submit: () async {
                                                  final submissionData = submissionContent.map((content) => SubmissionData(content: content['content'] ?? '', type: content['type'] ?? '')).toList();
                                                  await controller.createOrUpdateSubmission(context: context, submissionData: submissionData, existingSubmission: editingSubmission);
                                                  submissionContent.clear();
                                                  isEditing.value = false;
                                                  editingSubmission = null;
                                                },
                                                hintText: AppHelper.translate("type_your_answer_here"),
                                                enableImageButtons: true,
                                                enableAudio: false,
                                              )
                                            : Container(
                                                padding: const EdgeInsets.all(12),
                                                decoration: BoxDecoration(
                                                  color: const Color(0xFFF59E0B).withOpacity(0.1),
                                                  borderRadius: BorderRadius.circular(10),
                                                  border: Border.all(color: const Color(0xFFF59E0B).withOpacity(0.2)),
                                                ),
                                                child: Row(
                                                  mainAxisAlignment: MainAxisAlignment.center,
                                                  children: [
                                                    const Icon(EvaIcons.clockOutline, color: Color(0xFFB45309), size: 16),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      AppHelper.translate("submissions_are_closed"),
                                                      style: const TextStyle(color: Color(0xFFB45309), fontSize: 12, fontWeight: FontWeight.w600),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                      ),
                                    ],
                                  ),
                                const SizedBox(height: 16),
                                if (controller.isLoading.value) const SizedBox(height: 80, child: LoadingAnimationWidget(height: 30)) else if (submission != null) _buildSubmissionDetails(submission),
                              ],
                            );
                          }),
                          const SizedBox(height: 60),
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
    Color statusColor = submission.status == 'graded' || submission.status?.contains('accepted') == true ? const Color(0xFF10B981) : (submission.status == 'pending' ? const Color(0xFF3B82F6) : _textSub);
    String statusText = submission.status?.toSentenceCase() ?? AppHelper.translate("unknown");

    return _buildMinimalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                AppHelper.translate("submission_receipt"),
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: _textMain),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                child: Text(
                  statusText,
                  style: TextStyle(color: statusColor, fontWeight: FontWeight.w600, fontSize: 10),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (!isEditing.value) ...[
            if (submission.submissionData?.isEmpty ?? true)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Center(
                  child: Text(AppHelper.translate("no_text_content_provided"), style: TextStyle(color: _textSub, fontSize: 12)),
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
            const SizedBox(height: 16),
            _buildSectionHeader(AppHelper.translate("revisions")),
            ...submission.revisionData!.map((d) => CustomContentWidget(data: d.toMap(), fontSize: 12)),
          ],
          if (submission.attachments?.isNotEmpty ?? false) ...[
            const SizedBox(height: 16),
            _buildSectionHeader(AppHelper.translate("attachments")),
            ...submission.attachments!.map((d) => CustomContentWidget(data: d.toMap(), fontSize: 12)),
          ],
          if ((submission.rubrics?.isNotEmpty ?? false) || submission.feedback != null || submission.grade != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Divider(height: 1, color: _borderColor),
            ),
            Row(
              children: [
                Icon(EvaIcons.messageSquareOutline, size: 16, color: Theme.of(context).primaryColor),
                const SizedBox(width: 8),
                Text(
                  AppHelper.translate("instructor_feedback"),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _textMain),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (submission.rubrics?.isNotEmpty ?? false) ...[
              Container(
                decoration: BoxDecoration(
                  border: Border(left: BorderSide(color: const Color(0xFF10B981).withOpacity(0.5), width: 2)),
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
                                  style: TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: _textSub),
                                ),
                              ),
                              Text(
                                '+${r['score']}',
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 11, color: Color(0xFF10B981)),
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
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _scaffoldBg,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _borderColor),
                ),
                child: Text(submission.feedback!, style: TextStyle(fontSize: 11, height: 1.5, color: _textMain)),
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
                    String gradeString = totalPossible > 0 ? '$grade/$totalPossible (${((grade / totalPossible) * 100).toStringAsFixed(0)}%)' : '$grade';
                    return Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(AppHelper.translate("final_grade"), style: TextStyle(fontSize: 11, color: _textSub)),
                        Text(
                          gradeString,
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Color(0xFF10B981)),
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
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Divider(height: 1, color: _borderColor),
            ),
            _buildSectionHeader(AppHelper.translate("activity_log")),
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
                  itemBuilder: (context, index) => _buildTimelineItem(logs[index], index == logs.length - 1),
                );
              },
            ),
          ],

          if (!isEditing.value && submission.status == 'pending' && (controller.isTeacherOrAdmin() || submission.submittedBy == userController.userData.value?.id)) ...[
            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerRight,
              child: SizedBox(
                width: 140,
                child: DynamicButton(
                  onTap: () => _editSubmission(submission),
                  builder: (isHovered) => Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(EvaIcons.editOutline, size: 16, color: Colors.white),
                      const SizedBox(width: 6),
                      Text(
                        AppHelper.translate("edit_response"),
                        style: const TextStyle(fontSize: 11, color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  backgroundColor: Theme.of(context).primaryColor, // Solid, no shadow dirtying
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.9),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
