// import 'package:easy_localization/easy_localization.dart';
// import 'package:eva_icons_flutter/eva_icons_flutter.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
// import 'package:get/get.dart';
// import 'package:skulhub/constans/app_constants.dart';
// import 'package:skulhub/controller/institution_setting_controller.dart';
// import 'package:skulhub/controller/user_controller.dart';
// import 'package:skulhub/reference/firebase_reference.dart';
// import 'package:skulhub/shared_components/responsive_builder.dart';
// import 'package:skulhub/utils/helpers/app_helper.dart';
// import 'package:skulhub/utils/helpers/capitalize.dart';
//
// import '../../dashboard_utils.dart';
//
// class StatsTileCard extends StatefulWidget {
//   const StatsTileCard({super.key});
//
//   @override
//   State<StatsTileCard> createState() => _StatsTileCardState();
// }
//
// class _StatsTileCardState extends State<StatsTileCard> {
//   StatsTileController controller = Get.put(StatsTileController());
//
//   @override
//   void dispose() {
//     super.dispose();
//     Get.delete<StatsTileController>();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final isMobile = ResponsiveBuilder.isMobile(context);
//     final spacing = 10.0;
//     return StaggeredGrid.count(
//       crossAxisCount: 2,
//       crossAxisSpacing: ResponsiveBuilder.isDesktop(context) ? spacing : kSpacing / 2,
//       mainAxisSpacing: ResponsiveBuilder.isDesktop(context) ? spacing : kSpacing / 2,
//       children: [
//         Obx(
//           () => buildStatCard(
//             StatCardData(
//               title: AppHelper.translate('students').toTitleCase(),
//               icon: EvaIcons.personOutline,
//               value: controller.totalStudents.value.toString(),
//               description: AppHelper.translate('enrolled_students').toTitleCase(),
//             ),
//             0,
//             context,
//           ),
//         ),
//         Obx(
//           () => buildStatCard(
//             StatCardData(
//               title: AppHelper.translate('teachers').toTitleCase(),
//               icon: EvaIcons.peopleOutline,
//               value: controller.totalTeachers.value.toString(),
//               description: AppHelper.translate('active_teachers').toTitleCase(),
//             ),
//             1,
//             context,
//           ),
//         ),
//         Obx(
//           () => buildStatCard(
//             StatCardData(
//               title: AppHelper.translate('classrooms').toTitleCase(),
//               icon: EvaIcons.inboxOutline,
//               value: controller.totalClassrooms.value.toString(),
//               description: AppHelper.translate('classrooms').toTitleCase(),
//             ),
//             2,
//             context,
//           ),
//         ),
//         Obx(
//           () => buildStatCard(
//             StatCardData(
//               title: AppHelper.translate('subjects').toTitleCase(),
//               icon: EvaIcons.bookOutline,
//               value: controller.totalSubjects.value.toString(),
//               description: AppHelper.translate('assigned_subjects').toTitleCase(),
//             ),
//             3,
//             context,
//           ),
//         ),
//       ],
//     );
//   }
// }
//
// class StatsTileController extends GetxController {
//   final dbRefs = Get.find<FirestoreReferences>();
//   final userController = Get.find<UserController>();
//   final institutionSettingController = Get.find<InstitutionSettingController>();
//
//   final totalStudents = RxInt(0);
//   final totalTeachers = RxInt(0);
//   final totalClassrooms = RxInt(0);
//   final totalSubjects = RxInt(0);
//
//   @override
//   void onReady() {
//     super.onReady();
//     fetchTotalStudents();
//     fetchTotalTeachers();
//     fetchTotalClassrooms();
//     fetchTotalSubjects();
//   }
//
//   Future<void> fetchTotalStudents() async {
//     final runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '2024-2025';
//     try {
//       final snapshot = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).get();
//       totalStudents.value = snapshot.docs.length;
//     } catch (e) {
//       debugPrint('Error fetching total students: $e');
//       totalStudents.value = 0;
//     }
//   }
//
//   Future<void> fetchTotalTeachers() async {
//     final runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '2024-2025';
//     try {
//       final snapshot = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'teacher').get();
//       totalTeachers.value = snapshot.docs.length;
//     } catch (e) {
//       debugPrint('Error fetching total teachers: $e');
//       totalTeachers.value = 0;
//     }
//   }
//
//   Future<void> fetchTotalClassrooms() async {
//     final runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '2024-2025';
//     try {
//       final snapshot = await dbRefs.classroomRef.where('running_year', isEqualTo: runningYear).get();
//       totalClassrooms.value = snapshot.docs.length;
//     } catch (e) {
//       debugPrint('Error fetching total classrooms: $e');
//       totalClassrooms.value = 0;
//     }
//   }
//
//   Future<void> fetchTotalSubjects() async {
//     final runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? '2024-2025';
//     try {
//       final snapshot = await dbRefs.subjectRef.where('running_year', isEqualTo: runningYear).get();
//       totalSubjects.value = snapshot.docs.length;
//     } catch (e) {
//       debugPrint('Error fetching total subjects: $e');
//       totalSubjects.value = 0;
//     }
//   }
// }
