// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:eva_icons_flutter/eva_icons_flutter.dart';
// import 'package:flutter/material.dart';
// import 'package:flutter_form_builder/flutter_form_builder.dart';
// import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
// import 'package:form_builder_validators/form_builder_validators.dart';
// import 'package:get/get.dart';
// import 'package:remixicon_updated/remixicon_updated.dart';
// import 'package:skulhub/config/routes/app_routes.dart';
// import 'package:skulhub/config/themes/app_decoration.dart';
// import 'package:skulhub/constans/app_constants.dart';
// import 'package:skulhub/models/activity/activity.dart';
// import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
// import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
// import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
// import 'package:skulhub/shared_components/responsive_builder.dart';
// import 'package:skulhub/utils/helpers/app_helper.dart';
// import 'package:skulhub/utils/helpers/capitalize.dart';
//
// import '../controllers/activity_form_controller.dart';
//
// class ActivityFormScreen extends StatefulWidget {
//   final String studyProgramId;
//   final String? activityId;
//
//   const ActivityFormScreen({super.key, required this.studyProgramId, this.activityId});
//
//   @override
//   State<ActivityFormScreen> createState() => _ActivityFormScreenState();
// }
//
// class _ActivityFormScreenState extends State<ActivityFormScreen> {
//   late ActivityFormController controller;
//   final _formKey = GlobalKey<FormBuilderState>();
//
//   @override
//   void initState() {
//     super.initState();
//     controller = Get.put(
//       ActivityFormController(studyProgramId: widget.studyProgramId, activityId: widget.activityId),
//       tag: widget.activityId ?? 'xxx',
//     );
//   }
//
//   @override
//   void dispose() {
//     WidgetsBinding.instance.addPostFrameCallback((_) {
//       Get.delete<ActivityFormController>(tag: widget.activityId ?? 'xxx');
//     });
//     super.dispose();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     return Scaffold(
//       appBar: AppBar(
//         title: Text(
//           AppHelper.translate(widget.activityId == null ? 'add_activity' : 'edit_activity').toTitleCase(),
//           style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
//         ),
//       ),
//       body: Obx(
//         () => controller.firstLoading.value
//             ? const LoadingAnimationWidget()
//             : SingleChildScrollView(
//                 padding: EdgeInsets.symmetric(
//                   vertical: kSpacing,
//                   horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
//                 ),
//                 child: Container(
//                   padding: EdgeInsets.symmetric(vertical: kSpacing),
//                   decoration: BoxDecoration(
//                     color: Theme.of(context).cardColor,
//                     borderRadius: BorderRadius.circular(kBorderRadius),
//                   ),
//                   child: Padding(
//                     padding: EdgeInsets.all(kSpacing),
//                     child: FormBuilder(
//                       key: _formKey,
//                       child: StaggeredGrid.count(
//                         crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
//                         crossAxisSpacing: kSpacing,
//                         mainAxisSpacing: kSpacing * 2,
//                         children: [
//                           StaggeredGridTile.fit(
//                             crossAxisCellCount: 2,
//                             child: _buildTypeField(),
//                           ),
//                           StaggeredGridTile.fit(
//                             crossAxisCellCount: 2,
//                             child: _buildModuleField(),
//                           ),
//                           StaggeredGridTile.fit(
//                             crossAxisCellCount: 2,
//                             child: Obx(() => _buildUnitField()),
//                           ),
//                           StaggeredGridTile.fit(
//                             crossAxisCellCount: 2,
//                             child: _buildClassField(),
//                           ),
//                           StaggeredGridTile.fit(
//                             crossAxisCellCount: 2,
//                             child: FormBuilderTextField(
//                               name: 'title',
//                               controller: controller.titleController,
//                               decoration: AppDecoration.customInputDecoration(
//                                 context,
//                                 labelText: '${AppHelper.translate('title').toTitleCase()}*',
//                                 hintText: AppHelper.translate('enter_activity_title').toTitleCase(),
//                                 prefixIcon: Icon(Remix.text, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
//                               ),
//                               style: AppDecoration.inputTextStyle(context),
//                               validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
//                             ),
//                           ),
//                           StaggeredGridTile.fit(
//                             crossAxisCellCount: 2,
//                             child: FormBuilderTextField(
//                               name: 'order',
//                               controller: controller.orderController,
//                               decoration: AppDecoration.customInputDecoration(
//                                 context,
//                                 labelText: '${AppHelper.translate('order').toTitleCase()}*',
//                                 hintText: AppHelper.translate('enter_order').toTitleCase(),
//                                 prefixIcon: Icon(Remix.number_0, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
//                               ),
//                               keyboardType: TextInputType.number,
//                               style: AppDecoration.inputTextStyle(context),
//                               validator: FormBuilderValidators.compose([
//                                 FormBuilderValidators.required(errorText: AppHelper.translate('required')),
//                                 FormBuilderValidators.numeric(errorText: AppHelper.translate('numeric_required')),
//                               ]),
//                             ),
//                           ),
//                           StaggeredGridTile.fit(
//                             crossAxisCellCount: 2,
//                             child: Obx(
//                               () => Column(
//                                 crossAxisAlignment: CrossAxisAlignment.start,
//                                 children: [
//                                   Text(
//                                     AppHelper.translate('content').toSentenceCase(),
//                                     style: Theme.of(context).textTheme.bodyMedium?.copyWith(
//                                       fontSize: 13,
//                                       fontWeight: FontWeight.w700,
//                                     ),
//                                   ),
//                                   const SizedBox(height: kSpacing),
//                                   ...controller.contentController.asMap().entries.map((entry) {
//                                     final index = entry.key;
//                                     return Padding(
//                                       padding: const EdgeInsets.only(bottom: kSpacing),
//                                       child: Row(
//                                         children: [
//                                           Expanded(
//                                             child: FormBuilderTextField(
//                                               name: 'content_$index',
//                                               controller: TextEditingController(text: controller.contentController[index]),
//                                               onChanged: (value) => controller.contentController[index] = value ?? '',
//                                               decoration: AppDecoration.customInputDecoration(
//                                                 context,
//                                                 labelText: '${AppHelper.translate('content')} ${index + 1}',
//                                                 hintText: AppHelper.translate('enter_content').toTitleCase() ?? 'Enter content...',
//                                               ),
//                                               style: AppDecoration.inputTextStyle(context),
//                                             ),
//                                           ),
//                                           IconButton(
//                                             icon: const Icon(Icons.delete_outline, color: Colors.red),
//                                             onPressed: () => controller.removeContent(index),
//                                             tooltip: AppHelper.translate('remove').toTitleCase(),
//                                           ),
//                                         ],
//                                       ),
//                                     );
//                                   }).toList(),
//                                   ElevatedButton.icon(
//                                     onPressed: controller.isLoading.value ? null : () => controller.addContent(),
//                                     icon: const Icon(Icons.add),
//                                     label: Text(AppHelper.translate('add_content').toTitleCase() ?? 'Add Content'),
//                                   ),
//                                 ],
//                               ),
//                             ),
//                           ),
//                           Obx(
//                             () => controller.typeController.value.contains('quiz')
//                                 ? StaggeredGridTile.fit(
//                                     crossAxisCellCount: 2,
//                                     child: _buildQuizSettings(),
//                                   )
//                                 : const SizedBox.shrink(),
//                           ),
//                           Obx(
//                             () => controller.typeController.value.contains('task')
//                                 ? StaggeredGridTile.fit(
//                                     crossAxisCellCount: 2,
//                                     child: _buildTaskSettings(),
//                                   )
//                                 : const SizedBox.shrink(),
//                           ),
//                           StaggeredGridTile.fit(
//                             crossAxisCellCount: 2,
//                             child: Obx(() => _buildLockSettings()),
//                           ),
//                           StaggeredGridTile.fit(
//                             crossAxisCellCount: 2,
//                             child: Align(
//                               alignment: Alignment.topRight,
//                               child: DynamicButton(
//                                 isLoading: controller.isLoading.value,
//                                 onTap: () {
//                                   if (_formKey.currentState?.saveAndValidate() ?? false) {
//                                     controller.saveData(context).then((_) {
//                                       AppRoutes.goBack(context: context, backRoute: '/curriculum/${widget.studyProgramId}');
//                                     });
//                                   }
//                                 },
//                                 builder: (isHovered) => Row(
//                                   mainAxisSize: MainAxisSize.min,
//                                   children: [
//                                     Icon(EvaIcons.paperPlaneOutline, color: Colors.white),
//                                     SizedBox(width: 5),
//                                     Text(
//                                       AppHelper.translate(widget.activityId == null ? 'add_activity' : 'update_activity').toTitleCase(),
//                                       style: Theme.of(context).textTheme.bodyMedium?.copyWith(
//                                         fontSize: 13,
//                                         fontWeight: FontWeight.w600,
//                                         color: Colors.white,
//                                       ),
//                                     ),
//                                   ],
//                                 ),
//                                 backgroundColor: Theme.of(context).primaryColor,
//                                 hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
//                                 padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
//                                 borderRadius: BorderRadius.circular(5),
//                               ),
//                             ),
//                           ),
//                         ],
//                       ),
//                     ),
//                   ),
//                 ),
//               ),
//       ),
//     );
//   }
//
//   Widget _buildTypeField() => DropdownSearchFieldWidget<String>(
//     key: const Key('type_dropdown'),
//     //name: 'type',
//     labelText: '${AppHelper.translate('type').toTitleCase()}*',
//     hintText: AppHelper.translate('select_type').toSentenceCase(),
//     selectedValue: controller.typeController.value.isEmpty ? null : controller.typeController.value,
//     asyncItems: (filter) async => ['lesson', 'quiz', 'task', 'final_quiz', 'final_task', 'lesson_plan'],
//     itemAsString: (String item) => AppHelper.translate(item).toTitleCase() ?? item,
//     dropdownBuilder: (context, selectedItem) => Text(
//       selectedItem != null ? AppHelper.translate(selectedItem).toTitleCase() ?? selectedItem : AppHelper.translate('select_type').toSentenceCase(),
//       style: AppDecoration.inputTextStyle(context),
//     ),
//     onChanged: (item) {
//       controller.typeController.value = item ?? '';
//       _formKey.currentState?.fields['type']?.validate();
//     },
//     compareFn: (i, s) => i == s,
//     // popupProps: const PopupProps.menu(
//     //   fit: PopupMenuFit.fitWidth,
//     //   showSearchBox: false,
//     //   isFilterOnline: false,
//     // ),
//   );
//
//   Widget _buildModuleField() => DropdownSearchFieldWidget<Map<String, dynamic>>(
//     key: const Key('module_dropdown'),
//     //.name: 'module',
//     labelText: AppHelper.translate('module').toTitleCase(),
//     hintText: AppHelper.translate('select_module').toSentenceCase(),
//     selectedValue: controller.modules.firstWhereOrNull((module) => module['id'] == controller.selectedModuleId.value),
//     asyncItems: (filter) async => controller.modules,
//     itemAsString: (Map<String, dynamic> item) => item['title'] ?? 'Unknown Module',
//     dropdownBuilder: (context, selectedItem) => Text(
//       selectedItem != null ? selectedItem['title'] : AppHelper.translate('select_module').toSentenceCase(),
//       style: AppDecoration.inputTextStyle(context),
//     ),
//     onChanged: (item) async {
//       // Update module ID
//       controller.selectedModuleId.value = item != null ? item['id'] : '';
//       // Reset unit ID
//       controller.selectedUnitId.value = '';
//       // Delay loadUnits to avoid interfering with popup
//       await Future.delayed(Duration.zero, () {
//         controller.loadUnits();
//       });
//     },
//     compareFn: (i, s) => i['id'] == s['id'],
//     // popupProps: const PopupProps.menu(
//     //   fit: PopupMenuFit.fitWidth,
//     //   showSearchBox: false,
//     //   isFilterOnline: false,
//     // ),
//   );
//
//   Widget _buildUnitField() => DropdownSearchFieldWidget<Map<String, dynamic>>(
//     key: const Key('unit_dropdown'),
//     //name: 'unit',
//     labelText: AppHelper.translate('unit').toTitleCase(),
//     hintText: AppHelper.translate('select_unit').toSentenceCase(),
//     selectedValue: controller.units.firstWhereOrNull((unit) => unit['id'] == controller.selectedUnitId.value),
//     asyncItems: (filter) async => controller.units,
//     itemAsString: (Map<String, dynamic> item) => item['title'] ?? 'Unknown Unit',
//     dropdownBuilder: (context, selectedItem) => Text(
//       selectedItem != null ? selectedItem['title'] : AppHelper.translate('select_unit').toSentenceCase(),
//       style: AppDecoration.inputTextStyle(context),
//     ),
//     onChanged: (item) {
//       controller.selectedUnitId.value = item != null ? item['id'] : '';
//     },
//     compareFn: (i, s) => i['id'] == s['id'],
//     // popupProps: const PopupProps.menu(
//     //   fit: PopupMenuFit.fitWidth,
//     //   showSearchBox: false,
//     //   isFilterOnline: false,
//     // ),
//   );
//
//   Widget _buildClassField() => DropdownSearchFieldWidget<Map<String, dynamic>>(
//     key: const Key('class_dropdown'),
//     //name: 'class',
//     labelText: AppHelper.translate('assigned_class').toTitleCase(),
//     hintText: AppHelper.translate('select_class').toSentenceCase(),
//     selectedValue: controller.classes.firstWhereOrNull((c) => c['id'] == controller.selectedClassId.value),
//     asyncItems: (filter) async => controller.classes,
//     itemAsString: (Map<String, dynamic> item) => item['name'] ?? 'Unknown Class',
//     dropdownBuilder: (context, selectedItem) => Text(
//       selectedItem != null ? selectedItem['name'] : AppHelper.translate('select_class').toSentenceCase(),
//       style: AppDecoration.inputTextStyle(context),
//     ),
//     onChanged: (item) {
//       controller.selectedClassId.value = item != null ? item['id'] : '';
//     },
//     compareFn: (i, s) => i['id'] == s['id'],
//     // popupProps: const PopupProps.menu(
//     //   fit: PopupMenuFit.fitWidth,
//     //   showSearchBox: false,
//     //   isFilterOnline: false,
//     // ),
//   );
//
//   Widget _buildQuizSettings() => Column(
//     crossAxisAlignment: CrossAxisAlignment.start,
//     children: [
//       Text(
//         AppHelper.translate('quiz_settings').toSentenceCase(),
//         style: Theme.of(context).textTheme.bodyMedium?.copyWith(
//           fontSize: 13,
//           fontWeight: FontWeight.w700,
//         ),
//       ),
//       const SizedBox(height: kSpacing),
//       FormBuilderTextField(
//         name: 'quiz_duration',
//         controller: controller.quizDurationController,
//         decoration: AppDecoration.customInputDecoration(
//           context,
//           labelText: AppHelper.translate('duration').toTitleCase(),
//           hintText: AppHelper.translate('enter_duration').toTitleCase(),
//           prefixIcon: Icon(Remix.timer_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
//         ),
//         keyboardType: TextInputType.number,
//         style: AppDecoration.inputTextStyle(context),
//       ),
//       const SizedBox(height: kSpacing),
//       FormBuilderTextField(
//         name: 'quiz_questions_to_show',
//         controller: controller.quizQuestionsToShowController,
//         decoration: AppDecoration.customInputDecoration(
//           context,
//           labelText: AppHelper.translate('questions_to_show').toTitleCase(),
//           hintText: AppHelper.translate('enter_questions_to_show').toTitleCase(),
//           prefixIcon: Icon(Remix.question_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
//         ),
//         keyboardType: TextInputType.number,
//         style: AppDecoration.inputTextStyle(context),
//       ),
//       const SizedBox(height: kSpacing),
//       SwitchListTile(
//         title: Text(
//           AppHelper.translate('random_questions').toSentenceCase(),
//           style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
//         ),
//         value: controller.quizIsRandom.value,
//         onChanged: (value) => controller.quizIsRandom.value = value,
//       ),
//       const SizedBox(height: kSpacing),
//       DropdownSearchFieldWidget<String>(
//         key: const Key('timer_mode_dropdown'),
//         //name: 'timer_mode',
//         labelText: AppHelper.translate('timer_mode').toTitleCase(),
//         hintText: AppHelper.translate('select_timer_mode').toSentenceCase(),
//         selectedValue: controller.quizTimerMode.value,
//         asyncItems: (filter) async => ['quiz', 'question'],
//         itemAsString: (String item) => AppHelper.translate(item).toTitleCase() ?? item,
//         dropdownBuilder: (context, selectedItem) => Text(
//           selectedItem != null ? AppHelper.translate(selectedItem).toTitleCase() ?? selectedItem : AppHelper.translate('select_timer_mode').toSentenceCase(),
//           style: AppDecoration.inputTextStyle(context),
//         ),
//         onChanged: (item) {
//           controller.quizTimerMode.value = item ?? 'quiz';
//         },
//         compareFn: (i, s) => i == s,
//         // popupProps: const PopupProps.menu(
//         //   fit: PopupMenuFit.fitWidth,
//         //   showSearchBox: false,
//         //   isFilterOnline: false,
//         // ),
//       ),
//     ],
//   );
//
//   Widget _buildTaskSettings() => Column(
//     crossAxisAlignment: CrossAxisAlignment.start,
//     children: [
//       Text(
//         AppHelper.translate('task_settings').toSentenceCase(),
//         style: Theme.of(context).textTheme.bodyMedium?.copyWith(
//           fontSize: 13,
//           fontWeight: FontWeight.w700,
//         ),
//       ),
//       const SizedBox(height: kSpacing),
//       SwitchListTile(
//         title: Text(
//           AppHelper.translate('is_group_task').toSentenceCase(),
//           style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
//         ),
//         value: controller.taskIsGroupTask.value,
//         onChanged: (value) => controller.taskIsGroupTask.value = value,
//       ),
//       const SizedBox(height: kSpacing),
//       FormBuilderTextField(
//         name: 'task_submission_type',
//         controller: controller.taskSubmissionTypeController,
//         decoration: AppDecoration.customInputDecoration(
//           context,
//           labelText: AppHelper.translate('submission_type').toTitleCase(),
//           hintText: AppHelper.translate('enter_submission_type').toTitleCase(),
//           prefixIcon: Icon(Remix.file_upload_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
//         ),
//         style: AppDecoration.inputTextStyle(context),
//       ),
//       const SizedBox(height: kSpacing),
//       FormBuilderTextField(
//         name: 'task_max_file_size',
//         controller: controller.taskMaxFileSizeController,
//         decoration: AppDecoration.customInputDecoration(
//           context,
//           labelText: AppHelper.translate('max_file_size').toTitleCase(),
//           hintText: AppHelper.translate('enter_max_file_size').toTitleCase(),
//           prefixIcon: Icon(Remix.file_settings_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
//         ),
//         keyboardType: TextInputType.number,
//         style: AppDecoration.inputTextStyle(context),
//       ),
//       const SizedBox(height: kSpacing),
//       Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Text(
//             AppHelper.translate('allowed_file_types').toSentenceCase(),
//             style: Theme.of(context).textTheme.bodyMedium?.copyWith(
//               fontSize: 13,
//               fontWeight: FontWeight.w700,
//             ),
//           ),
//           const SizedBox(height: kSpacing),
//           ...controller.taskAllowedFileTypes.asMap().entries.map((entry) {
//             final index = entry.key;
//             final fileType = entry.value;
//             return Padding(
//               padding: const EdgeInsets.only(bottom: kSpacing),
//               child: Row(
//                 children: [
//                   Expanded(
//                     child: FormBuilderTextField(
//                       name: 'file_type_$index',
//                       controller: TextEditingController(text: fileType),
//                       onChanged: (value) {
//                         controller.taskAllowedFileTypes[index] = value ?? '';
//                       },
//                       decoration: AppDecoration.customInputDecoration(
//                         context,
//                         labelText: AppHelper.translate('file_type').toTitleCase(),
//                         hintText: AppHelper.translate('enter_file_type').toTitleCase(),
//                         prefixIcon: Icon(Remix.file_text_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
//                       ),
//                       style: AppDecoration.inputTextStyle(context),
//                     ),
//                   ),
//                   IconButton(
//                     icon: const Icon(Icons.delete_outline, color: Colors.red),
//                     onPressed: () => controller.taskAllowedFileTypes.removeAt(index),
//                     tooltip: AppHelper.translate('remove').toTitleCase(),
//                   ),
//                 ],
//               ),
//             );
//           }).toList(),
//           ElevatedButton.icon(
//             onPressed: controller.isLoading.value ? null : () => controller.taskAllowedFileTypes.add(''),
//             icon: const Icon(Icons.add),
//             label: Text(AppHelper.translate('add_file_type').toTitleCase() ?? 'Add File Type'),
//           ),
//         ],
//       ),
//     ],
//   );
//
//   Widget _buildLockSettings() => Column(
//     crossAxisAlignment: CrossAxisAlignment.start,
//     children: [
//       Text(
//         AppHelper.translate('lock_settings').toSentenceCase(),
//         style: Theme.of(context).textTheme.bodyMedium?.copyWith(
//           fontSize: 13,
//           fontWeight: FontWeight.w700,
//         ),
//       ),
//       const SizedBox(height: kSpacing),
//       ...controller.lockSettingsByClass.entries.map((entry) {
//         final classId = entry.key;
//         final lockSettings = entry.value;
//         return Padding(
//           padding: const EdgeInsets.only(bottom: kSpacing),
//           child: Row(
//             children: [
//               Expanded(
//                 child: Text(
//                   controller.classes.firstWhere((c) => c['id'] == classId, orElse: () => {'name': 'Unknown Class'})['name'],
//                   style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
//                 ),
//               ),
//               Switch(
//                 value: lockSettings.isLocked,
//                 onChanged: (value) {
//                   controller.lockSettingsByClass[classId] = lockSettings.copyWith(isLocked: value);
//                 },
//               ),
//             ],
//           ),
//         );
//       }).toList(),
//       DropdownSearchFieldWidget<Map<String, dynamic>>(
//         key: const Key('lock_class_dropdown'),
//         //name: 'lock_class',
//         labelText: AppHelper.translate('add_lock_for_class').toTitleCase(),
//         hintText: AppHelper.translate('select_class').toSentenceCase(),
//         selectedValue: null,
//         asyncItems: (filter) async => controller.classes.where((c) => !controller.lockSettingsByClass.containsKey(c['id'])).toList(),
//         itemAsString: (Map<String, dynamic> item) => item['name'] ?? 'Unknown Class',
//         dropdownBuilder: (context, selectedItem) => Text(
//           AppHelper.translate('select_class').toSentenceCase(),
//           style: AppDecoration.inputTextStyle(context),
//         ),
//         onChanged: (item) {
//           if (item != null) {
//             controller.lockSettingsByClass[item['id']] = LockSettings(isLocked: false);
//           }
//         },
//         compareFn: (i, s) => i['id'] == s['id'],
//         // popupProps: const PopupProps.menu(
//         //   fit: PopupMenuFit.fitWidth,
//         //   showSearchBox: false,
//         //   isFilterOnline: false,
//         // ),
//       ),
//     ],
//   );
// }
