import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:screenshot/screenshot.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/assignment_grader_submission_model.dart';
import 'package:skulhub/shared_components/backend/widget/chip_button_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import '../components/submission_sheet.dart';
import '../controllers/assignment_grader_management_controller.dart';

class AssignmentGraderManagementScreen extends StatefulWidget {
  final Activity activity;
  final String classroomId;
  final String programId;
  const AssignmentGraderManagementScreen({
    super.key,
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<AssignmentGraderManagementScreen> createState() => _AssignmentGraderManagementScreenState();
}

class _AssignmentGraderManagementScreenState extends State<AssignmentGraderManagementScreen> {
  final Rxn user = Get.find<UserController>().userData;
  late final AssignmentGraderManagementController controller;
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showTitleInAppBar = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      AssignmentGraderManagementController(activity: widget.activity, classroomId: widget.classroomId, programId: widget.programId),
      tag: widget.activity.id,
    );
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    _showTitleInAppBar.value = _scrollController.offset > 50;
  }

  void _showAssignDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Obx(
            () => Container(
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(12)),
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 18),
                    decoration: BoxDecoration(
                      color: Theme.of(context).canvasColor,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        SvgPicture.asset(
                          'assets/images/vector/rocket_icon.svg',
                          semanticsLabel: 'assign',
                          height: 18,
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            AppHelper.translate('assign_assignment_grader').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          icon: Icon(EvaIcons.close, size: 18, color: Theme.of(context).colorScheme.onSurface),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.vertical(bottom: Radius.circular(12)),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 15),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                AppHelper.translate('status: accepting_submissions').toTitleCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              SizedBox(
                                height: 30,
                                width: 50,
                                child: FittedBox(
                                  fit: BoxFit.fill,
                                  child: Switch(
                                    value: controller.allowSubmission.value,
                                    onChanged: (value) {
                                      controller.updateSubmissionStatus(value, context);
                                    },
                                    activeColor: Colors.white,
                                    activeTrackColor: Theme.of(context).colorScheme.primary,
                                    inactiveThumbColor: Colors.white,
                                    inactiveTrackColor: Colors.grey,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
                        if (controller.allowSubmission.value) ...[
                          Screenshot(
                            controller: controller.screenshotController,
                            child: Padding(
                              padding: const EdgeInsets.all(15),
                              child: QrImageView(
                                backgroundColor: Theme.of(context).cardColor,
                                foregroundColor: Theme.of(context).colorScheme.onSurface,
                                data: controller.getAssignmentUrl(),
                                version: QrVersions.auto,
                                size: 240.0,
                              ),
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              circularButton(
                                onTap: () => controller.copyLinkToClipboard(context),
                                title: 'Copy Link',
                                icon: Remix.file_copy_2_line,
                              ),
                              const SizedBox(width: 5),
                              circularButton(
                                onTap: () => controller.saveQrAsPng(context),
                                title: 'Save QR',
                                icon: Remix.download_2_line,
                              ),
                              // const SizedBox(width: 5),
                              // circularButton(
                              //   onTap: () {},
                              //   title: 'Open Link',
                              //   icon: Remix.arrow_go_forward_line,
                              // ),
                            ],
                          ),
                          const SizedBox(height: 15),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget circularButton({required Function() onTap, required String title, required IconData icon}) {
    return DynamicButton(
      onTap: onTap,
      builder: (isHovered) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 40,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: isHovered ? Theme.of(context).colorScheme.onSurface.withOpacity(0.1) : Theme.of(context).colorScheme.onSurface.withOpacity(0.05), borderRadius: BorderRadius.circular(20)),
              child: Icon(icon),
            ),
            const SizedBox(height: 10),
            Text(title, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
          ],
        );
      },
      backgroundColor: Colors.transparent,
      hoverColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
    );
  }

  void _showDeleteSubmissionDialog(AssignmentGraderSubmissionModel submission) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: Text('Confirm Deletion', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 18, fontWeight: FontWeight.bold)),
        content: Text(
          'Are you sure you want to delete the submission?',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text('Cancel', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await controller.deleteSubmission(submission, context);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Submission deleted successfully')));
              }
            },
            child: Text('Delete', style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    Get.delete<AssignmentGraderManagementController>(tag: widget.activity.id);
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _showTitleInAppBar.dispose();
    super.dispose();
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
              automaticallyImplyLeading: false,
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
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        )
                      : const SizedBox.shrink();
                },
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: kSpacing),
                  child: IconButton(
                    onPressed: () => AppRoutes.goBack(context: context),
                    icon: Icon(
                      EvaIcons.close,
                      size: 24,
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(
                  vertical: kSpacing,
                  horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.activity.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: kSpacing),
                    Text(
                      widget.activity.briefDescription ?? '',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: kSpacing),
                    ChipButtonWidget(
                      bgColor: Theme.of(context).colorScheme.primary,
                      onTap: _showAssignDialog,
                      children: [
                        const SizedBox(width: 5),
                        SvgPicture.asset(
                          'assets/images/vector/rocket_icon.svg',
                          semanticsLabel: 'assign',
                          height: 18,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppHelper.translate('assign').toTitleCase(),
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontSize: 13,
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(width: 5),
                      ],
                    ),
                    const SizedBox(height: kSpacing * 2),
                    Text(
                      AppHelper.translate('assignment_details').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: kSpacing),
                    Text(
                      widget.activity.aiAssignmentGraderDetails ?? '',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                      ),
                    ),
                    const SizedBox(height: kSpacing * 2),
                    Text(
                      AppHelper.translate('grading_instructions').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: kSpacing),
                    Text(
                      widget.activity.aiAssignmentGraderInstructions ?? '',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                      ),
                    ),
                    if ((widget.activity.aiRubricItems ?? []).isNotEmpty) ...[
                      const SizedBox(height: kSpacing * 2),
                      Text(
                        AppHelper.translate('rubric').toTitleCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: ResponsiveBuilder.isDesktop(context) ? 18 : 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: kSpacing),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          border: TableBorder.all(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.2),
                            width: 1,
                          ),
                          columnSpacing: 16,
                          columns: [
                            DataColumn(
                              label: Text(
                                AppHelper.translate('content').toTitleCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                                ),
                              ),
                            ),
                            DataColumn(
                              label: Text(
                                AppHelper.translate('description').toTitleCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                                ),
                              ),
                            ),
                            DataColumn(
                              label: Text(
                                AppHelper.translate('score').toTitleCase(),
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13,
                                ),
                              ),
                            ),
                          ],
                          rows: widget.activity.aiRubricItems!
                              .map(
                                (item) => DataRow(
                                  cells: [
                                    DataCell(
                                      Text(
                                        item.content ?? '',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        item.description ?? '',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      Text(
                                        item.score.toString() ?? '',
                                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                          fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                    const SizedBox(height: kSpacing * 2),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Obx(
                              () {
                                List studentIds = controller.students.map((e) => e.id).toList();
                                List submissions = controller.submissions.where((e) => studentIds.contains(e.userId)).toList();
                                return Text(
                                  '${AppHelper.translate('submissions').toTitleCase()} (${submissions.length}/${controller.students.length})',
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                                    fontWeight: FontWeight.w700,
                                  ),
                                );
                              },
                            ),
                            DynamicButton(
                              onTap: () => controller.downloadAllSubmissions(context),
                              builder: (isHovered) {
                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Remix.download_2_line, size: 24, color: Theme.of(context).colorScheme.onSurface),
                                    const SizedBox(width: 8),
                                    Text(AppHelper.translate('download_all').toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
                                  ],
                                );
                              },
                              padding: EdgeInsets.symmetric(vertical: 10, horizontal: 15),
                              minimumSize: Size(40, 40),
                              strokeColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                              backgroundColor: Theme.of(context).cardColor,
                              hoverColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.05),
                            ),
                          ],
                        ),
                        const SizedBox(height: kSpacing),
                        ListView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          padding: EdgeInsets.zero,
                          itemCount: controller.students.length,
                          itemBuilder: (context, index) {
                            final student = controller.students[index];
                            final submission = controller.submissions.firstWhereOrNull((e) => e.userId == student.id);
                            return Container(
                              padding: const EdgeInsets.all(kSpacing),
                              margin: EdgeInsets.only(bottom: kSpacing),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                              ),
                              child: Row(
                                spacing: kSpacing,
                                children: [
                                  ImageWidget(
                                    width: 40,
                                    height: 40,
                                    borderRadius: 30,
                                    imageUrl: student.image,
                                    bgColor: AppHelper.getBgImageColor(student.id),
                                    initial: AppHelper.getInitials(student.name),
                                  ),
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
                                          submission?.content ?? AppHelper.translate('not_submit_yet').toSentenceCase(),
                                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w400,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: 40,
                                    child: submission == null
                                        ? null
                                        : PopupMenuButton<String>(
                                            icon: Icon(
                                              EvaIcons.moreVertical,
                                              color: Theme.of(context).colorScheme.onSurface,
                                              size: 20,
                                            ),
                                            surfaceTintColor: Theme.of(context).cardColor,
                                            color: Theme.of(context).cardColor,
                                            constraints: BoxConstraints(minWidth: 180, maxWidth: 220),
                                            onSelected: (value) {
                                              switch (value) {
                                                case 'view':
                                                  SubmissionSheet.show(context, controller, submission);
                                                  break;
                                                case 'delete':
                                                  _showDeleteSubmissionDialog(submission);
                                                  break;
                                              }
                                            },
                                            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                                              PopupMenuItem<String>(
                                                value: 'view',
                                                child: Row(
                                                  children: [
                                                    Icon(EvaIcons.eyeOutline, color: Theme.of(context).colorScheme.onSurface, size: 18),
                                                    SizedBox(width: 8),
                                                    Text(
                                                      AppHelper.translate('view_response').toTitleCase(),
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
                                                    Icon(EvaIcons.trash2Outline, color: Colors.red, size: 18),
                                                    SizedBox(width: 8),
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
                              builder: (isHovered) {
                                return Row(
                                  mainAxisSize: MainAxisSize.min,
                                  spacing: 8,
                                  children: [
                                    Icon(EvaIcons.trashOutline, color: Colors.red),
                                    Text(AppHelper.translate('delete_all').toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.red)),
                                  ],
                                );
                              },
                              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 15),
                              minimumSize: const Size(50, 50),
                              strokeColor: Colors.red,
                              backgroundColor: Theme.of(context).cardColor,
                              hoverColor: Colors.red.withOpacity(0.1),
                            ),
                          ),
                        ],
                      ],
                    ),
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
