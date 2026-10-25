import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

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
import 'package:skulhub/features/backend/report/views/learning_activity_report_screen.dart';
import 'package:skulhub/features/backend/report/views/user_subscription_report_screen.dart';
import 'package:skulhub/features/backend/schedule/views/teacher_schedule_screen.dart';
import 'package:skulhub/features/backend/setting/views/setting_management_screen.dart';
import 'package:skulhub/features/backend/student_marks/views/student_marks_management_screen.dart';
import 'package:skulhub/features/backend/student_marks/views/student_marks_report_screen.dart';
import 'package:skulhub/features/backend/student_permission/views/student_permission_screen.dart';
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

  static final GoRouter router = GoRouter(
    routerNeglect: true,
    initialLocation: UniversalPlatform.isMobile ? AppUrl.splash : AppUrl.home,
    navigatorKey: rootNavigatorKey,
    errorPageBuilder: (context, state) {
      return MaterialPage(key: state.pageKey, child: ErrorScreen());
    },
    routes: <RouteBase>[
      if (UniversalPlatform.isMobile)
        GoRoute(
          path: AppUrl.splash,
          pageBuilder: (context, state) => buildPageWithTransition(
            const FuturisticSplashScreen(),
            state,
            type: TransitionType.fade,
          ),
        ),
      //Back End
      ShellRoute(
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

          // Dashboard
          GoRoute(
            path: AppUrl.dashboard,
            pageBuilder: (context, state) => buildPageWithTransition(
              const DashboardWrapper(),
              state,
              type: TransitionType.fade,
              duration: const Duration(milliseconds: 600),
            ),
          ),

          // --- ROUTE LAPORAN TERPADU ---
          GoRoute(
            path: AppUrl.attendanceReport,
            pageBuilder: (context, state) => buildPageWithTransition(
              const AttendanceReportScreen(),
              state,
            ),
          ),
          GoRoute(
            path: AppUrl.learningActivityReport,
            pageBuilder: (context, state) => buildPageWithTransition(
              const LearningActivityReportScreen(),
              state,
            ),
          ),
          // --- ROUTE KHUSUS KEPALA SEKOLAH: USER SUBSCRIPTION REPORT ---
          GoRoute(
            path: AppUrl.userSubscriptionReport,
            pageBuilder: (context, state) => buildPageWithTransition(
              const UserSubscriptionReportScreen(),
              state,
            ),
          ),

          // Event
          GoRoute(
            path: AppUrl.event,
            pageBuilder: (context, state) => buildPageWithTransition(
              const EventScreen(),
              state,
            ),
          ),

          // Classroom
          ShellRoute(
            navigatorKey: classroomNavigatorKey,
            builder: (context, state, child) {
              final uri = Uri.parse(state.matchedLocation);
              if (uri.pathSegments.length > 1) {}
              return ClassroomScreen();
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

          GoRoute(
            path: AppUrl.coCurriculum,
            pageBuilder: (context, state) => buildPageWithTransition(
              const CoCurriculumDashboardScreen(),
              state,
            ),
          ),

          GoRoute(
            path: AppUrl.teacherSchedule,
            pageBuilder: (context, state) => buildPageWithTransition(
              const TeacherScheduleScreen(),
              state,
            ),
          ),

          GoRoute(
            path: AppUrl.studentPermission,
            pageBuilder: (context, state) => buildPageWithTransition(
              const StudentPermissionScreen(),
              state,
            ),
          ),

          // Community (Learning Center)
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
                  OnlineExamEventDetailScreen(eventId: state.pathParameters['id']!, key: ValueKey(state.pathParameters['id']!)),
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

          GoRoute(
            path: AppUrl.studentMarksManagement,
            pageBuilder: (context, state) => buildPageWithTransition(
              const StudentMarksManagementScreen(),
              state,
            ),
          ),

          GoRoute(
            path: AppUrl.studentMarksReport,
            pageBuilder: (context, state) => buildPageWithTransition(
              const StudentMarksReportScreen(),
              state,
            ),
          ),

          GoRoute(
            path: AppUrl.institutionAttendanceReport,
            pageBuilder: (context, state) => buildPageWithTransition(
              const AttendanceReportWrapper(),
              state,
            ),
          ),
          GoRoute(
            path: AppUrl.manageTeacherAttendance,
            pageBuilder: (context, state) => buildPageWithTransition(
              const TeacherAttendanceAdminScreen(),
              state,
            ),
          ),

          GoRoute(
            path: AppUrl.teacherAttendance,
            pageBuilder: (context, state) => buildPageWithTransition(
              const TeacherAttendanceViewScreen(),
              state,
            ),
          ),
          GoRoute(
            path: AppUrl.subjectAttendanceTeacherReport,
            pageBuilder: (context, state) => buildPageWithTransition(
              const SubjectAttendanceTeacherReportScreen(),
              state,
            ),
          ),
          GoRoute(
            path: AppUrl.subjectAttendanceStudentReport,
            pageBuilder: (context, state) => buildPageWithTransition(
              const SubjectAttendanceStudentReportScreen(),
              state,
            ),
          ),

          // --- MASTER MANAGEMENT DASHBOARD ---
          GoRoute(
            path: AppUrl.masterManagement,
            pageBuilder: (context, state) => buildPageWithTransition(
              const MasterManagementDashboard(),
              state,
            ),
          ),

          // Setting Management
          GoRoute(
            path: AppUrl.setting,
            pageBuilder: (context, state) => buildPageWithTransition(
              const SettingManagementScreen(),
              state,
            ),
          ),

          // Study Program List
          GoRoute(
            path: AppUrl.studyProgram,
            pageBuilder: (context, state) => buildPageWithTransition(
              const StudyProgramListScreen(),
              state,
            ),
          ),
          GoRoute(
            path: AppUrl.questionBank,
            pageBuilder: (context, state) => buildPageWithTransition(
              const QuestionListScreen(),
              state,
            ),
          ),

          // Forum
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

      //GLOBAL PAYMENT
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
              scale: animation.drive(Tween(begin: 0.9, end: 1.0).chain(CurveTween(curve: curve))),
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
