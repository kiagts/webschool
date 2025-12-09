import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:get/get.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/classroom/components/class_study_program.dart';
import 'package:skulhub/features/backend/classroom/components/class_today_slots.dart';
import 'package:skulhub/features/backend/classroom/views/class_subject_screen.dart';
import 'package:skulhub/features/backend/report/views/student_report_view_screen.dart';
import 'package:skulhub/features/backend/report/views/student_subject_report_screen.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import '../../subject_attendance/views/subject_attendance_admin_view_screen.dart';
import '../../subject_attendance/views/subject_attendance_student_view_screen.dart';
import '../components/class_members.dart';
import 'class_routine_screen.dart';

class ClassroomDetailScreen extends StatefulWidget {
  final ClassroomModel classroom;

  const ClassroomDetailScreen({super.key, required this.classroom});

  @override
  State<ClassroomDetailScreen> createState() => _ClassroomDetailScreenState();
}

class _ClassroomDetailScreenState extends State<ClassroomDetailScreen> {
  Rxn<UserModel> user = Get.find<UserController>().userData;

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileBuilder(),
      desktopBuilder: (context, constraints) => desktopBuilder(),
    );
  }

  Widget desktopBuilder() => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: ListView(
          cacheExtent: 10000,
          padding: const EdgeInsets.all(kSpacing * 2),
          children: [
            buildHeader(),
            const SizedBox(height: kSpacing * 2),
            ClassTodaySlots(
              classroomId: widget.classroom.id ?? '',
              key: ValueKey(widget.classroom.id),
            ),
            const SizedBox(height: kSpacing * 2),
            ClassStudyProgram(classroomId: widget.classroom.id ?? ''),
          ],
        ),
      ),
      VerticalDivider(
        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
        width: 8,
      ),
      SizedBox(
        width: 300,
        child: ClassMembers(
          classroom: widget.classroom,
          key: ValueKey(widget.classroom),
        ),
      ),
    ],
  );

  Widget mobileBuilder() => SingleChildScrollView(
    child: Padding(
      padding: const EdgeInsets.all(kSpacing),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          buildHeader(isMobile: true),
          const SizedBox(height: kSpacing * 2),
          // Today's Slots
          ClassTodaySlots(
            classroomId: widget.classroom.id ?? '',
            key: ValueKey(widget.classroom.id),
          ),
          const SizedBox(height: kSpacing * 2),
          ClassStudyProgram(classroomId: widget.classroom.id ?? ''),
        ],
      ),
    ),
  );

  Widget buildHeader({bool isMobile = false}) => Stack(
    clipBehavior: Clip.none,
    children: [
      Container(
        decoration: BoxDecoration(
          color: Theme.of(context).primaryColor,
          borderRadius: BorderRadius.circular(kBorderRadius),
        ),
        width: double.infinity,
        constraints: BoxConstraints(minHeight: isMobile ? 180 : 220),
        margin: EdgeInsets.only(bottom: 20),
        child: Column(
          children: [
            Container(
              margin: EdgeInsets.only(top: 20, bottom: 10),
              height: isMobile ? 100 : 120,
              width: isMobile ? 100 : 120,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(120),
                border: Border.all(color: Colors.white, width: 3),
              ),
              child: (widget.classroom.image ?? '') != ''
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(140),
                      child: PhotoViewerImage(
                        placeholder: (p0, p1) {
                          return const LoadingAnimationWidget();
                        },
                        imageUrl: (widget.classroom.image ?? '') != '' ? widget.classroom.image! : classImageDefault,
                        fit: BoxFit.cover,
                      ),
                    )
                  : ImageWidget(
                      borderRadius: 140,
                      imageUrl: null,
                      initialFontSize: 30,
                      bgColor: AppHelper.getBgImageColor(widget.classroom.id),
                      initial: AppHelper.getInitials(widget.classroom.name),
                    ),
            ),
            Text(
              widget.classroom.name ?? 'Classroom',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600, color: Colors.white, fontSize: isMobile ? 18 : 24),
            ),
            Text(
              '${AppHelper.translate('running_year').toTitleCase()} : ${widget.classroom.runningYear}',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w400, color: Colors.white, fontSize: isMobile ? 13 : 14),
            ),
            SizedBox(height: kSpacing),
            Padding(
              padding: const EdgeInsets.all(kSpacing),
              child: Wrap(
                spacing: ResponsiveBuilder.isDesktop(context) ? kSpacing : kSpacing / 2,
                runSpacing: ResponsiveBuilder.isDesktop(context) ? kSpacing : kSpacing / 2,
                alignment: WrapAlignment.center,
                children: [
                  if (isMobile)
                    DynamicButton(
                      toolTip: AppHelper.translate('users').toTitleCase(),
                      minimumSize: Size(50, 44),
                      borderRadius: BorderRadius.circular(50),
                      onTap: () {
                        SideSheet.right(
                          context: context,
                          useRootNavigator: true,
                          sheetColor: Theme.of(context).cardColor,
                          width: 300,
                          body: (BuildContext modalContext) => SafeArea(
                            bottom: false,
                            child: ClassMembers(
                              classroom: widget.classroom,
                              key: ValueKey(widget.classroom),
                            ),
                          ),
                        );
                      },
                      builder: (isHovered) {
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 4,
                          children: [
                            Icon(Symbols.account_child_rounded, color: Theme.of(context).primaryColor, size: 22),
                            Text(
                              AppHelper.translate('users').toTitleCase(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
                            ),
                          ],
                        );
                      },
                      backgroundColor: Colors.white,
                      hoverColor: Colors.white.withOpacity(0.8),
                    ),
                  DynamicButton(
                    minimumSize: Size(50, 44),
                    borderRadius: BorderRadius.circular(50),
                    toolTip: AppHelper.translate('subjects').toTitleCase(),
                    onTap: () => AppRoutes.pushGlobalScreen(child: ClassSubjectScreen(classroom: widget.classroom)),
                    builder: (isHovered) {
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          Icon(Symbols.topic_rounded, color: Theme.of(context).primaryColor, size: 22),
                          Text(
                            AppHelper.translate('subjects').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
                          ),
                        ],
                      );
                    },
                    backgroundColor: Colors.white,
                    hoverColor: Colors.white.withOpacity(0.8),
                  ),
                  DynamicButton(
                    minimumSize: Size(50, 44),
                    toolTip: AppHelper.translate('attendance').toTitleCase(),
                    borderRadius: BorderRadius.circular(50),
                    onTap: () {
                      if (user.value?.role == 'admin' || user.value?.role == 'teacher') {
                        AppRoutes.pushGlobalScreen(child: SubjectAttendanceAdminViewScreen(classroom: widget.classroom));
                      } else {
                        AppRoutes.pushGlobalScreen(child: SubjectAttendanceStudentViewScreen(classroom: widget.classroom));
                      }
                    },
                    builder: (isHovered) {
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          Icon(Symbols.event_available_rounded, color: Theme.of(context).primaryColor, size: 22),
                          Text(
                            AppHelper.translate('attendance').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
                          ),
                        ],
                      );
                    },
                    backgroundColor: Colors.white,
                    hoverColor: Colors.white.withOpacity(0.8),
                  ),
                  DynamicButton(
                    toolTip: AppHelper.translate('timetable').toTitleCase(),
                    minimumSize: Size(50, 44),
                    borderRadius: BorderRadius.circular(50),
                    onTap: () => AppRoutes.pushGlobalScreen(child: ClassRoutineScreen(classroomId: widget.classroom.id ?? 'xxx')),
                    builder: (isHovered) {
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          Icon(Symbols.calendar_clock_rounded, color: Theme.of(context).primaryColor, size: 22),
                          Text(
                            AppHelper.translate('timetable').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
                          ),
                        ],
                      );
                    },
                    backgroundColor: Colors.white,
                    hoverColor: Colors.white.withOpacity(0.8),
                  ),
                  DynamicButton(
                    toolTip: AppHelper.translate('report').toTitleCase(),
                    minimumSize: Size(50, 44),
                    borderRadius: BorderRadius.circular(50),
                    onTap: () {
                      if (user.value?.role == 'admin' || user.value?.role == 'teacher') {
                        AppRoutes.pushGlobalScreen(child: StudentSubjectReportScreen(classroom: widget.classroom));
                      } else if (user.value?.role == 'student') {
                        AppRoutes.pushGlobalScreen(
                          child: StudentReportViewScreen(classroom: widget.classroom, studentId: user.value?.id ?? 'xxx'),
                        );
                      }
                    },
                    builder: (isHovered) {
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 4,
                        children: [
                          Icon(Symbols.finance_mode_rounded, color: Theme.of(context).primaryColor, size: 22),
                          Text(
                            AppHelper.translate('report').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).primaryColor, fontWeight: FontWeight.w600),
                          ),
                        ],
                      );
                    },
                    backgroundColor: Colors.white,
                    hoverColor: Colors.white.withOpacity(0.8),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      Positioned(
        right: 10,
        top: 10,
        child: SvgPicture.asset(ImageVectorPath.happy2, fit: BoxFit.contain, height: isMobile ? 100 : 180),
      ),
      // Positioned(
      //   bottom: -10,
      //   left: -10,
      //   child: SvgPicture.asset(ImageVectorPath.wavyBus, fit: BoxFit.contain, height: isMobile ? 80 : 140),
      // ),
    ],
  );
}
