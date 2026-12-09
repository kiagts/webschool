import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';

import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/activity/activity_detail_wrapper.dart';
import 'package:skulhub/features/backend/billing_payments/views/billing_payment_detail_screen.dart';
import 'package:skulhub/features/backend/billing_payments/views/billing_payment_screen.dart';
import 'package:skulhub/features/backend/classroom/views/classroom_screen.dart';
import 'package:skulhub/features/backend/co_curriculum/views/co_curriculum_dashboard_screen.dart';
import 'package:skulhub/features/backend/dashboard/dashboard_wrapper.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/features/backend/event/views/event_screen.dart';
import 'package:skulhub/features/backend/explore/competition/views/competition_detail_screen.dart';
import 'package:skulhub/features/backend/explore/competition/views/competition_stage_detail_screen.dart';
import 'package:skulhub/features/backend/explore/competition/views/competition_stage_stream_screen.dart';
import 'package:skulhub/features/backend/explore/ebook/views/public_ebook_detail_screen.dart';
import 'package:skulhub/features/backend/explore/online_course/views/public_course_detail_screen.dart';
import 'package:skulhub/features/backend/explore/views/explore_screen.dart';
import 'package:skulhub/features/backend/global_finance/views/global_midtrans_cancel_screen.dart';
import 'package:skulhub/features/backend/global_finance/views/global_midtrans_payment_status_screen.dart';
import 'package:skulhub/features/backend/institution_attendance/views/custom_attendance_report_screen.dart';
import 'package:skulhub/features/backend/institution_attendance/wrappper/attendance_report_wrapper.dart';
import 'package:skulhub/features/backend/management/master_management_dashboard.dart';
import 'package:skulhub/features/backend/online_exam/views/exam_monitor_screen.dart';
import 'package:skulhub/features/backend/online_exam/views/online_exam_detail_screen.dart';
import 'package:skulhub/features/backend/online_exam/views/online_exam_event_detail_screen.dart';
import 'package:skulhub/features/backend/online_exam/views/online_exam_event_view_screen.dart';
import 'package:skulhub/features/backend/payment/bank_transfer/bank_transfer_payment_status_screen.dart';
import 'package:skulhub/features/backend/payment/midtrans/midtrans_cancel_screen.dart';
import 'package:skulhub/features/backend/payment/midtrans/midtrans_payment_status_screen.dart';
import 'package:skulhub/features/backend/payment/offline/offline_payment_status_screen.dart';
import 'package:skulhub/features/backend/payment/paypal/paypal_cancel_screen.dart';
import 'package:skulhub/features/backend/payment/paypal/paypal_payment_status_screen.dart';
import 'package:skulhub/features/backend/payment/paystack/paystack_cancel_screen.dart';
import 'package:skulhub/features/backend/payment/paystack/paystack_payment_status_screen.dart';
import 'package:skulhub/features/backend/payment/stripe/stripe_payment_status_screen.dart';
import 'package:skulhub/features/backend/forum/views/forum_detail_screen.dart';
import 'package:skulhub/features/backend/forum/views/forum_screen.dart';
import 'package:skulhub/features/backend/forum/views/my_post_screen.dart';
import 'package:skulhub/features/backend/forum/views/tag_post_screen.dart';
import 'package:skulhub/features/backend/learning_center/views/learning_center_detail_screen.dart';
import 'package:skulhub/features/backend/learning_center/views/learning_center_screen.dart';
import 'package:skulhub/features/backend/payment/xendit/xendit_payment_status_screen.dart';
import 'package:skulhub/features/backend/polling/views/polling_detail_screen.dart';
import 'package:skulhub/features/backend/question/views/question_list_screen.dart';
import 'package:skulhub/features/backend/report/views/attendance_report_screen.dart';
import 'package:skulhub/features/backend/report/views/classroom_journal_report_screen.dart';
import 'package:skulhub/features/backend/school_facility/views/school_facility_screen.dart';
import 'package:skulhub/features/backend/report/views/learning_activity_report_screen.dart';
import 'package:skulhub/features/backend/report/views/student_marks_overall_report_screen.dart';
import 'package:skulhub/features/backend/report/views/user_subscription_report_screen.dart';
import 'package:skulhub/features/backend/schedule/views/teacher_schedule_screen.dart';
import 'package:skulhub/features/backend/setting/views/setting_management_screen.dart';
import 'package:skulhub/features/backend/student_marks/views/student_marks_management_screen.dart';
import 'package:skulhub/features/backend/student_marks/views/student_marks_report_screen.dart';
import 'package:skulhub/features/backend/student_permission/views/student_permission_screen.dart';
import 'package:skulhub/features/backend/student_point/views/student_point_report_screen.dart';
import 'package:skulhub/features/backend/study_program/views/study_program_detail_screen.dart';
import 'package:skulhub/features/backend/study_program/views/study_program_list_screen.dart';
import 'package:skulhub/features/backend/subject_attendance/views/subject_attendance_student_report_screen.dart';
import 'package:skulhub/features/backend/subject_attendance/views/subject_attendance_teacher_report_screen.dart';
import 'package:skulhub/features/backend/support/views/support_ticket_detail_screen.dart';
import 'package:skulhub/features/backend/support/views/support_ticket_list_screen.dart';
import 'package:skulhub/features/backend/teacher_attencance/views/teacher_attendance_admin_screen.dart';
import 'package:skulhub/features/backend/teacher_attencance/views/teacher_attendance_view_screen.dart';
import 'package:skulhub/features/frontend/screens/about/about.dart';
import 'package:skulhub/features/frontend/screens/article/views/article_detail_page.dart';
import 'package:skulhub/features/frontend/screens/article/views/article_page.dart';
import 'package:skulhub/features/frontend/screens/contact/contact.dart';
import 'package:skulhub/features/frontend/screens/feature/feature.dart';
import 'package:skulhub/features/frontend/screens/home/home.dart';
import 'package:skulhub/features/futuristic_splash_screen.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/wrapper/frontend/fronted_wrapper.dart';
import 'package:skulhub/wrapper/global_wrapper.dart';
import 'package:skulhub/features/login_screen.dart';
import 'package:skulhub/shared_components/error_screen.dart';
import 'package:skulhub/wrapper/backend/backend_wrapper.dart';
import 'package:universal_platform/universal_platform.dart';

enum TransitionType {
  fade,
  slideFromRight,
  slideFromBottom,
  scale,
}

class AppRoutes {
  static final GlobalKey<NavigatorState> rootNavigatorKey = GlobalKey<NavigatorState>();
  static final GlobalKey<NavigatorState> backendNavigatorKey = GlobalKey<NavigatorState>();
  static final GlobalKey<NavigatorState> communityNavigatorKey = GlobalKey<NavigatorState>();
  static final GlobalKey<NavigatorState> classroomNavigatorKey = GlobalKey<NavigatorState>();
  static final GlobalKey<NavigatorState> coCurriculumNavigatorKey = GlobalKey<NavigatorState>();

  /// 🔹 Status apakah Splash Screen sudah selesai ditampilkan pada sesi aplikasi ini (khusus Mobile).
  static bool _isSplashCompleted = !UniversalPlatform.isMobile;
  static bool get isSplashCompleted => _isSplashCompleted;

  /// Menyimpan cadangan URL Deep Link awal saat cold-start di Mobile
  static String? _pendingDeepLinkLocation;

  /// Menyimpan key terakhir untuk mencegah pembuatan ulang RoutingConfig yang identik
  static String? _lastSyncedRouteKey;

  /// 🔹 Dipanggil oleh `FuturisticSplashScreen` ketika animasi selesai atau tombol Skip ditekan
  static void completeSplash(BuildContext context, {String? redirectFromQuery}) {
    _isSplashCompleted = true;
    final String? target = (redirectFromQuery != null && redirectFromQuery.isNotEmpty) ? redirectFromQuery : _pendingDeepLinkLocation;
    _pendingDeepLinkLocation = null;

    final bool isLoggedIn = Get.isRegistered<UserController>() && Get.find<UserController>().userData.value != null;

    if (!isLoggedIn) {
      context.go(AppUrl.login);
      return;
    }

    final String defaultRoute = Get.find<UserController>().defaultRouteByRole;
    if (target != null && target.isNotEmpty && target != AppUrl.splash && target != AppUrl.home && target != AppUrl.login) {
      context.go(target);
    } else {
      context.go(defaultRoute);
    }
  }

  /// 🔹 Jembatan tipis untuk GoRouter.routingConfig
  static final ValueNotifier<RoutingConfig> routingConfigNotifier = ValueNotifier<RoutingConfig>(_generateRoutingConfig(null));

  /// 🔹 Dipanggil otomatis oleh worker GetX `ever(authRouteKey)` di UserController
  /// hanya ketika ID user atau Role user berubah.
  static void syncDynamicRoutes(UserController userController) {
    final newKey = userController.authRouteKey.value;
    if (_lastSyncedRouteKey == newKey) return;
    _lastSyncedRouteKey = newKey;
    routingConfigNotifier.value = _generateRoutingConfig(userController);
  }

  /// 🔹 Helper untuk mengecek route guard dinamis dari UserController
  static String? _checkRoleAccess(GoRouterState state) {
    if (Get.isRegistered<UserController>()) {
      final userController = Get.find<UserController>();
      if (state.matchedLocation.startsWith(AppUrl.customAttendanceReport)) {
        return userController.guardRoute(AppUrl.institutionAttendanceReport);
      }
      if (state.matchedLocation.startsWith(AppUrl.studentPoint)) {
        if (userController.canAccessRoute(AppUrl.studentPoint) || userController.canAccessRoute(AppUrl.studentPermission) || userController.canAccessRoute(AppUrl.institutionAttendanceReport)) {
          return null;
        }
        return userController.guardRoute(AppUrl.studentPermission);
      }
      return userController.guardRoute(state.matchedLocation);
    }
    return null;
  }

  /// 🔹 GoRouter dengan Dynamic RoutingConfig
  static final GoRouter router = GoRouter.routingConfig(
    routingConfig: routingConfigNotifier,
    routerNeglect: true,
    navigatorKey: rootNavigatorKey,
    errorPageBuilder: (context, state) {
      return MaterialPage(key: state.pageKey, child: ErrorScreen());
    },
  );

  /// 🔹 Membangun pohon route (RoutingConfig) secara dinamis sesuai role user aktif
  static RoutingConfig _generateRoutingConfig(UserController? userController) {
    final UserController? ctrl = userController;

    final bool isInitialBoot = ctrl == null || (ctrl.userData.value == null && ctrl.isLoading.value);

    bool allow(String routePath) {
      if (isInitialBoot) return true;
      if (routePath == AppUrl.customAttendanceReport) {
        return ctrl.canAccessRoute(AppUrl.customAttendanceReport) || ctrl.canAccessRoute(AppUrl.institutionAttendanceReport);
      }
      if (routePath == AppUrl.studentPoint) {
        return ctrl.canAccessRoute(AppUrl.studentPoint) || ctrl.canAccessRoute(AppUrl.studentPermission) || ctrl.canAccessRoute(AppUrl.institutionAttendanceReport);
      }
      return ctrl.canAccessRoute(routePath);
    }

    return RoutingConfig(
      redirect: (BuildContext context, GoRouterState state) {
        // 1. MOBILE SPLASH GATE (Deep-Link Safe):
        if (UniversalPlatform.isMobile && !_isSplashCompleted) {
          if (state.matchedLocation != AppUrl.splash) {
            final String incomingUri = state.uri.toString();
            final String defaultTarget = ctrl?.defaultRouteByRole ?? AppUrl.dashboard;
            final String targetUri = (incomingUri.isEmpty || incomingUri == AppUrl.home || incomingUri == AppUrl.splash || incomingUri == AppUrl.login) ? defaultTarget : incomingUri;
            _pendingDeepLinkLocation ??= targetUri;
            final String encodedTarget = Uri.encodeComponent(_pendingDeepLinkLocation!);
            return '${AppUrl.splash}?redirect=$encodedTarget';
          }
          return null;
        }

        // 2. Jika Splash sudah selesai namun ada navigasi yang mengarah kembali ke /splash:
        if (UniversalPlatform.isMobile && _isSplashCompleted && state.matchedLocation == AppUrl.splash) {
          final bool isLoggedIn = ctrl != null && ctrl.userData.value != null;
          if (!isLoggedIn) {
            return AppUrl.login;
          }
          final String? redirectTarget = state.uri.queryParameters['redirect'];
          if (redirectTarget != null && redirectTarget.isNotEmpty && redirectTarget != AppUrl.splash && redirectTarget != AppUrl.login) {
            return redirectTarget;
          }
          return ctrl.defaultRouteByRole;
        }

        return null;
      },
      routes: <RouteBase>[
        if (UniversalPlatform.isMobile)
          GoRoute(
            path: AppUrl.splash,
            pageBuilder: (context, state) => buildPageWithTransition(
              FuturisticSplashScreen(
                redirectTo: state.uri.queryParameters['redirect'],
              ),
              state,
              type: TransitionType.fade,
            ),
          ),

        // =====================================================================
        // 🔹 BACK END SHELL ROUTE (DYNAMICALLY REGISTERED BY USER ROLE)
        // =====================================================================
        ShellRoute(
          navigatorKey: backendNavigatorKey,
          redirect: (context, state) => _checkRoleAccess(state),
          builder: (context, state, child) {
            return GlobalWrapper(
              child: BackendWrapper(
                state: state,
                child: child,
              ),
            );
          },
          routes: [
            if (UniversalPlatform.isMobile)
              GoRoute(
                path: AppUrl.home,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const DashboardWrapper(),
                  state,
                ),
              ),

            // Dashboard (Tersedia untuk semua role; DashboardWrapper menampilkan PublicDashboardScreen untuk user umum)
            if (allow(AppUrl.dashboard))
              GoRoute(
                path: AppUrl.dashboard,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const DashboardWrapper(),
                  state,
                  type: TransitionType.fade,
                  duration: const Duration(milliseconds: 600),
                ),
              ),

            // --- ROUTE LAPORAN TERPADU (REPORTS & ANALYTICS) ---
            if (allow(AppUrl.attendanceReport))
              GoRoute(
                path: AppUrl.attendanceReport,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const AttendanceReportScreen(),
                  state,
                ),
              ),
            if (allow(AppUrl.classroomJournalReport))
              GoRoute(
                path: AppUrl.classroomJournalReport,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const ClassroomJournalReportScreen(),
                  state,
                ),
              ),
            if (allow(AppUrl.learningActivityReport))
              GoRoute(
                path: AppUrl.learningActivityReport,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const LearningActivityReportScreen(),
                  state,
                ),
              ),
            // --- ROUTE KHUSUS ADMIN & KEPALA SEKOLAH: STUDENT MARKS OVERALL REPORT ---
            if (allow(AppUrl.studentMarksOverallReport))
              GoRoute(
                path: AppUrl.studentMarksOverallReport,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const StudentMarksOverallReportScreen(),
                  state,
                ),
              ),
            // --- ROUTE KHUSUS KEPALA SEKOLAH: USER SUBSCRIPTION REPORT ---
            if (allow(AppUrl.userSubscriptionReport))
              GoRoute(
                path: AppUrl.userSubscriptionReport,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const UserSubscriptionReportScreen(),
                  state,
                ),
              ),

            // Event
            if (allow(AppUrl.event))
              GoRoute(
                path: AppUrl.event,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const EventScreen(),
                  state,
                ),
              ),

            // School Facilities (SARPRAS)
            if (allow(AppUrl.schoolFacilities))
              GoRoute(
                path: AppUrl.schoolFacilities,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const SchoolFacilityScreen(),
                  state,
                ),
              ),

            // Classroom
            if (allow(AppUrl.classroom))
              ShellRoute(
                navigatorKey: classroomNavigatorKey,
                builder: (context, state, child) {
                  final uri = Uri.parse(state.matchedLocation);
                  if (uri.pathSegments.length > 1) {}
                  return const ClassroomScreen();
                },
                routes: [
                  GoRoute(
                    path: AppUrl.classroom,
                    pageBuilder: (context, state) => buildPageWithTransition(
                      const SizedBox.shrink(),
                      state,
                    ),
                  ),
                  GoRoute(
                    path: '${AppUrl.classroom}/:classId',
                    pageBuilder: (context, state) => buildPageWithTransition(
                      const SizedBox.shrink(),
                      state,
                    ),
                    routes: [
                      GoRoute(
                        parentNavigatorKey: rootNavigatorKey,
                        path: 'study-program/:programId',
                        pageBuilder: (context, state) {
                          String? activityId = state.uri.queryParameters['activity'] ?? '';
                          if (activityId != '') {
                            return buildPageWithTransition(
                              ActivityDetailWrapper(
                                studyProgramId: state.pathParameters['programId'] ?? 'xxx',
                                classroomId: state.pathParameters['classId'] ?? 'xxx',
                                activityId: activityId,
                              ),
                              state,
                            );
                          }

                          return buildPageWithTransition(
                            StudyProgramDetailScreen(
                              studyProgramId: state.pathParameters['programId'] ?? 'xxx',
                              classroomId: state.pathParameters['classId'] ?? 'xxx',
                            ),
                            state,
                          );
                        },
                      ),
                    ],
                  ),
                ],
              ),

            if (allow(AppUrl.coCurriculum))
              GoRoute(
                path: AppUrl.coCurriculum,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const CoCurriculumDashboardScreen(),
                  state,
                ),
              ),

            if (allow(AppUrl.teacherSchedule))
              GoRoute(
                path: AppUrl.teacherSchedule,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const TeacherScheduleScreen(),
                  state,
                ),
              ),

            if (allow(AppUrl.studentPermission))
              GoRoute(
                path: AppUrl.studentPermission,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const StudentPermissionScreen(),
                  state,
                ),
              ),

            if (allow(AppUrl.studentPoint))
              GoRoute(
                path: AppUrl.studentPoint,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const StudentPointReportScreen(),
                  state,
                ),
              ),

            // Community (Learning Center) - Tidak diregistrasikan untuk Principal
            if (allow(AppUrl.community))
              GoRoute(
                path: AppUrl.community,
                redirect: (context, state) {
                  final queryId = state.uri.queryParameters['id'];
                  if (ResponsiveBuilder.isMobile(context) && queryId != null) {
                    return '${AppUrl.community}/$queryId';
                  }
                  return null;
                },
                pageBuilder: (context, state) {
                  final id = state.uri.queryParameters['id'];
                  return buildPageWithTransition(
                    LearningCenterScreen(selectedId: id),
                    state,
                  );
                },
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootNavigatorKey,
                    redirect: (context, state) {
                      if (!ResponsiveBuilder.isMobile(context)) {
                        final id = state.pathParameters['id'];
                        return '${AppUrl.community}?id=$id';
                      }
                      return null;
                    },
                    pageBuilder: (context, state) {
                      return buildPageWithTransition(
                        LearningCenterDetailScreen(
                          learningCenterId: state.pathParameters['id']!,
                          key: ValueKey(state.pathParameters['id']!),
                        ),
                        state,
                        type: TransitionType.slideFromRight,
                      );
                    },
                  ),
                ],
              ),

            if (allow(AppUrl.billing))
              GoRoute(
                path: AppUrl.billing,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const BillingPaymentScreen(),
                  state,
                ),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) => buildPageWithTransition(
                      BillingPaymentDetailScreen(
                        invoiceId: state.pathParameters['id']!,
                        key: ValueKey(state.pathParameters['id']!),
                      ),
                      state,
                      type: TransitionType.slideFromRight,
                    ),
                  ),
                ],
              ),

            if (allow(AppUrl.support))
              GoRoute(
                path: AppUrl.support,
                redirect: (context, state) {
                  final queryId = state.uri.queryParameters['id'];
                  if (ResponsiveBuilder.isMobile(context) && queryId != null) {
                    return '${AppUrl.support}/$queryId';
                  }
                  return null;
                },
                pageBuilder: (context, state) {
                  final id = state.uri.queryParameters['id'];
                  return buildPageWithTransition(
                    SupportTicketListScreen(selectedId: id),
                    state,
                  );
                },
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootNavigatorKey,
                    redirect: (context, state) {
                      if (!ResponsiveBuilder.isMobile(context)) {
                        final id = state.pathParameters['id'];
                        return '${AppUrl.support}?id=$id';
                      }
                      return null;
                    },
                    pageBuilder: (context, state) {
                      final ticketId = state.pathParameters['id']!;
                      return buildPageWithTransition(
                        SupportTicketDetailScreen(
                          ticketId: ticketId,
                          key: ValueKey(ticketId),
                        ),
                        state,
                        type: TransitionType.slideFromRight,
                      );
                    },
                  ),
                ],
              ),

            // Online Exam
            if (allow(AppUrl.onlineExamEvent))
              GoRoute(
                path: AppUrl.onlineExamEvent,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const OnlineExamEventViewScreen(),
                  state,
                ),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) => buildPageWithTransition(
                      OnlineExamEventDetailScreen(
                        eventId: state.pathParameters['id']!,
                        key: ValueKey(state.pathParameters['id']!),
                      ),
                      state,
                    ),
                    routes: [
                      GoRoute(
                        path: 'exam-details/:examId',
                        parentNavigatorKey: rootNavigatorKey,
                        pageBuilder: (context, state) => buildPageWithTransition(
                          OnlineExamDetailScreen(
                            examId: state.pathParameters['examId']!,
                            key: ValueKey(state.pathParameters['examId']!),
                          ),
                          state,
                          type: TransitionType.slideFromRight,
                        ),
                      ),
                      GoRoute(
                        path: 'exam-monitor/:examId',
                        parentNavigatorKey: rootNavigatorKey,
                        pageBuilder: (context, state) => buildPageWithTransition(
                          ExamMonitorScreen(
                            examId: state.pathParameters['examId']!,
                            key: ValueKey(state.pathParameters['examId']!),
                          ),
                          state,
                          type: TransitionType.slideFromRight,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

            if (allow(AppUrl.studentMarksManagement))
              GoRoute(
                path: AppUrl.studentMarksManagement,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const StudentMarksManagementScreen(),
                  state,
                ),
              ),

            if (allow(AppUrl.studentMarksReport))
              GoRoute(
                path: AppUrl.studentMarksReport,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const StudentMarksReportScreen(),
                  state,
                ),
              ),

            // --- ADMINISTRATION ATTENDANCE (Tidak diregistrasikan untuk Principal) ---
            if (allow(AppUrl.institutionAttendanceReport))
              GoRoute(
                path: AppUrl.institutionAttendanceReport,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const AttendanceReportWrapper(),
                  state,
                ),
              ),
            if (allow(AppUrl.customAttendanceReport))
              GoRoute(
                path: AppUrl.customAttendanceReport,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const CustomAttendanceReportScreen(),
                  state,
                ),
              ),
            if (allow(AppUrl.manageTeacherAttendance))
              GoRoute(
                path: AppUrl.manageTeacherAttendance,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const TeacherAttendanceAdminScreen(),
                  state,
                ),
              ),
            if (allow(AppUrl.teacherAttendance))
              GoRoute(
                path: AppUrl.teacherAttendance,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const TeacherAttendanceViewScreen(),
                  state,
                ),
              ),
            if (allow(AppUrl.subjectAttendanceTeacherReport))
              GoRoute(
                path: AppUrl.subjectAttendanceTeacherReport,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const SubjectAttendanceTeacherReportScreen(),
                  state,
                ),
              ),
            if (allow(AppUrl.subjectAttendanceStudentReport))
              GoRoute(
                path: AppUrl.subjectAttendanceStudentReport,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const SubjectAttendanceStudentReportScreen(),
                  state,
                ),
              ),

            // --- MASTER MANAGEMENT DASHBOARD & SETTING (Khusus Admin) ---
            if (allow(AppUrl.masterManagement))
              GoRoute(
                path: AppUrl.masterManagement,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const MasterManagementDashboard(),
                  state,
                ),
              ),

            if (allow(AppUrl.setting))
              GoRoute(
                path: AppUrl.setting,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const SettingManagementScreen(),
                  state,
                ),
              ),

            // --- STUDY PROGRAM & QUESTION BANK (Tidak diregistrasikan untuk Principal) ---
            if (allow(AppUrl.studyProgram))
              GoRoute(
                path: AppUrl.studyProgram,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const StudyProgramListScreen(),
                  state,
                ),
              ),
            if (allow(AppUrl.questionBank))
              GoRoute(
                path: AppUrl.questionBank,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const QuestionListScreen(),
                  state,
                ),
              ),

            // Forum
            if (allow(AppUrl.forum))
              GoRoute(
                path: AppUrl.forum,
                pageBuilder: (context, state) => buildPageWithTransition(
                  ForumScreen(),
                  state,
                ),
                routes: [
                  GoRoute(
                    path: 'details',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final String? id = state.uri.queryParameters['id'];
                      return buildPageWithTransition(
                        ForumDetailScreen(postId: id ?? '', key: Key(id ?? '')),
                        state,
                        type: TransitionType.slideFromRight,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'tags',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final String? tag = state.uri.queryParameters['value'];
                      return buildPageWithTransition(
                        TagPostScreen(tag: tag ?? '', key: Key(tag ?? '')),
                        state,
                        type: TransitionType.slideFromRight,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'my-posts',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) {
                      return buildPageWithTransition(
                        MyPostScreen(),
                        state,
                        type: TransitionType.fade,
                      );
                    },
                  ),
                ],
              ),

            if (allow(AppUrl.explore))
              GoRoute(
                path: AppUrl.explore,
                pageBuilder: (context, state) => buildPageWithTransition(
                  const ExploreScreen(),
                  state,
                ),
                routes: [
                  GoRoute(
                    path: 'competition',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final String? id = state.uri.queryParameters['id'];
                      return buildPageWithTransition(
                        CompetitionDetailScreen(competitionId: id ?? '', key: Key(id ?? '')),
                        state,
                        type: TransitionType.slideFromRight,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'competition-stage',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final String compId = state.uri.queryParameters['compId'] ?? '';
                      final String stageId = state.uri.queryParameters['stageId'] ?? '';
                      return buildPageWithTransition(
                        CompetitionStageDetailScreen(
                          competitionId: compId,
                          stageId: stageId,
                          key: Key('${compId}_$stageId'),
                        ),
                        state,
                        type: TransitionType.slideFromRight,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'course',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final String? id = state.uri.queryParameters['id'];
                      return buildPageWithTransition(
                        PublicCourseDetailScreen(courseId: id ?? '', key: Key(id ?? '')),
                        state,
                        type: TransitionType.slideFromRight,
                      );
                    },
                  ),
                  GoRoute(
                    path: 'ebook',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final String? id = state.uri.queryParameters['id'];
                      return buildPageWithTransition(
                        PublicEbookDetailScreen(ebookId: id ?? '', key: Key(id ?? '')),
                        state,
                        type: TransitionType.slideFromRight,
                      );
                    },
                  ),
                ],
              ),
          ],
        ),

        // =====================================================================
        // 🔹 FRONT END & PUBLIC ROUTES
        // =====================================================================
        if (!UniversalPlatform.isMobile)
          ShellRoute(
            builder: (context, state, child) {
              return GlobalWrapper(
                child: FrontedWrapper(state: state, child: child),
              );
            },
            routes: [
              GoRoute(
                path: AppUrl.home,
                pageBuilder: (context, state) {
                  return buildPageWithTransition(
                    HomeScreen(),
                    state,
                    type: TransitionType.fade,
                  );
                },
              ),
              GoRoute(
                path: AppUrl.about,
                pageBuilder: (context, state) {
                  return buildPageWithTransition(
                    AboutScreen(),
                    state,
                    type: TransitionType.fade,
                  );
                },
              ),
              GoRoute(
                path: AppUrl.contact,
                pageBuilder: (context, state) {
                  return buildPageWithTransition(
                    ContactScreen(),
                    state,
                    type: TransitionType.fade,
                  );
                },
              ),
              GoRoute(
                path: AppUrl.feature,
                pageBuilder: (context, state) {
                  return buildPageWithTransition(
                    FeatureScreen(),
                    state,
                    type: TransitionType.fade,
                  );
                },
              ),
              GoRoute(
                path: AppUrl.article,
                pageBuilder: (context, state) {
                  return buildPageWithTransition(
                    ArticlePage(),
                    state,
                    type: TransitionType.fade,
                  );
                },
                routes: [
                  GoRoute(
                    path: 'details',
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final String? id = state.uri.queryParameters['id'];
                      return buildPageWithTransition(
                        ArticleDetailPage(id: id),
                        state,
                        type: TransitionType.fade,
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        // Login
        GoRoute(
          path: AppUrl.login,
          pageBuilder: (context, state) => buildPageWithTransition(
            GlobalWrapper(
              child: LoginScreen(),
            ),
            state,
            type: TransitionType.fade,
          ),
        ),
        GoRoute(
          path: '/competition-stage-stream',
          pageBuilder: (context, state) {
            final String compId = state.uri.queryParameters['compId'] ?? '';
            final String stageId = state.uri.queryParameters['stageId'] ?? '';
            return buildPageWithTransition(
              GlobalWrapper(
                child: CompetitionStageStreamScreen(
                  competitionId: compId,
                  stageId: stageId,
                  key: Key('stream_${compId}_$stageId'),
                ),
              ),
              state,
              type: TransitionType.fade,
            );
          },
        ),
        GoRoute(
          path: '/polling/:id',
          pageBuilder: (context, state) {
            final String pollingId = state.pathParameters['id'] ?? '';
            return buildPageWithTransition(
              GlobalWrapper(child: PollingDetailScreen(pollingId: pollingId)),
              state,
              type: TransitionType.slideFromRight,
            );
          },
        ),
        GoRoute(
          path: '/payment-status/stripe',
          pageBuilder: (context, state) {
            final params = state.uri.queryParameters;
            return buildPageWithTransition(
              GlobalWrapper(child: StripePaymentStatusScreen(orderId: params['order_id'])),
              state,
              type: TransitionType.fade,
            );
          },
        ),
        GoRoute(
          path: '/payment-status/paypal',
          builder: (context, state) {
            final params = state.uri.queryParameters;
            return GlobalWrapper(
              child: PaypalPaymentStatusScreen(
                orderId: params['order_id'],
              ),
            );
          },
        ),
        GoRoute(
          path: '/payment-cancel/paypal',
          builder: (context, state) => const PaypalCancelScreen(),
        ),

        GoRoute(
          path: '/payment-status/xendit',
          builder: (context, state) {
            final params = state.uri.queryParameters;
            return GlobalWrapper(child: XenditPaymentStatusScreen(orderId: params['order_id']));
          },
        ),

        GoRoute(
          path: '/payment-status/midtrans',
          builder: (context, state) {
            final params = state.uri.queryParameters;
            return GlobalWrapper(child: MidtransPaymentStatusScreen(orderId: params['order_id']));
          },
        ),
        GoRoute(
          path: '/payment-cancel/midtrans',
          builder: (context, state) => const MidtransCancelScreen(),
        ),

        GoRoute(
          path: '/payment-status/bank_transfer',
          builder: (context, state) {
            final params = state.uri.queryParameters;
            return BankTransferPaymentStatusScreen(orderId: params['order_id'] ?? 'xxx');
          },
        ),

        GoRoute(
          path: '/payment-status/offline',
          builder: (context, state) {
            final params = state.uri.queryParameters;
            return OfflinePaymentStatusScreen(orderId: params['order_id'] ?? 'xxx');
          },
        ),

        GoRoute(
          path: '/payment-status/paystack',
          builder: (context, state) {
            final params = state.uri.queryParameters;
            return PaystackPaymentStatusScreen(orderId: params['order_id']);
          },
        ),
        GoRoute(
          path: '/payment-cancel/paystack',
          builder: (context, state) => const PaystackCancelScreen(),
        ),

        // GLOBAL PAYMENT
        GoRoute(
          path: '/payment-status/global-midtrans',
          builder: (context, state) {
            final params = state.uri.queryParameters;
            return GlobalWrapper(
              child: GlobalMidtransPaymentStatusScreen(orderId: params['order_id']),
            );
          },
        ),
        GoRoute(
          path: '/payment-cancel/global-midtrans',
          builder: (context, state) {
            final params = state.uri.queryParameters;
            return GlobalWrapper(
              child: GlobalMidtransCancelScreen(orderId: params['order_id']),
            );
          },
        ),
      ],
    );
  }

  static CustomTransitionPage buildPageWithTransition(
    Widget child,
    GoRouterState state, {
    TransitionType type = TransitionType.fade,
    Duration duration = const Duration(milliseconds: 300),
  }) {
    return CustomTransitionPage(
      key: state.pageKey,
      child: child,
      transitionDuration: duration,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const curve = Curves.easeInOut;
        switch (type) {
          case TransitionType.fade:
            return FadeTransition(opacity: animation, child: child);
          case TransitionType.slideFromRight:
            return SlideTransition(
              position: Tween(begin: const Offset(1, 0), end: Offset.zero).chain(CurveTween(curve: curve)).animate(animation),
              child: child,
            );
          case TransitionType.slideFromBottom:
            return SlideTransition(
              position: Tween(begin: const Offset(0, 1), end: Offset.zero).chain(CurveTween(curve: curve)).animate(animation),
              child: child,
            );
          case TransitionType.scale:
            return ScaleTransition(
              scale: animation.drive(
                Tween(begin: 0.9, end: 1.0).chain(CurveTween(curve: curve)),
              ),
              child: FadeTransition(opacity: animation, child: child),
            );
        }
      },
    );
  }

  static Future<T?> pushScreen<T>({
    required BuildContext context,
    required Widget child,
    TransitionType type = TransitionType.slideFromRight,
    Duration duration = const Duration(milliseconds: 300),
  }) {
    return Navigator.of(context).push<T>(
      _buildPageRoute(child: child, type: type, duration: duration),
    );
  }

  static Future<T?> pushGlobalScreen<T>({
    required Widget child,
    TransitionType type = TransitionType.slideFromBottom,
    Duration duration = const Duration(milliseconds: 300),
  }) {
    final navigator = rootNavigatorKey.currentState;
    if (navigator == null) return Future.value(null);

    return navigator.push<T>(
      _buildPageRoute(child: child, type: type, duration: duration),
    );
  }

  static PageRouteBuilder<T> _buildPageRoute<T>({
    required Widget child,
    required TransitionType type,
    required Duration duration,
  }) {
    return PageRouteBuilder<T>(
      transitionDuration: duration,
      pageBuilder: (context, animation, secondaryAnimation) => child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        const curve = Curves.easeInOut;

        switch (type) {
          case TransitionType.fade:
            return FadeTransition(opacity: animation, child: child);

          case TransitionType.slideFromRight:
            return SlideTransition(
              position: Tween(
                begin: const Offset(1.0, 0.0),
                end: Offset.zero,
              ).chain(CurveTween(curve: curve)).animate(animation),
              child: child,
            );

          case TransitionType.slideFromBottom:
            return SlideTransition(
              position: Tween(
                begin: const Offset(0.0, 1.0),
                end: Offset.zero,
              ).chain(CurveTween(curve: curve)).animate(animation),
              child: child,
            );

          case TransitionType.scale:
            return ScaleTransition(
              scale: animation.drive(
                Tween(begin: 0.9, end: 1.0).chain(CurveTween(curve: curve)),
              ),
              child: FadeTransition(opacity: animation, child: child),
            );
        }
      },
    );
  }

  static void goBack({String? backRoute, required BuildContext context}) {
    if (GoRouter.of(context).canPop()) {
      context.pop();
    } else {
      context.go(backRoute ?? '/');
    }
  }
}
