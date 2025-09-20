import 'dart:io' show File;
import 'package:csv/csv.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/user_bulk_import_controller.dart';

class UserBulkImportScreen extends StatefulWidget {
  const UserBulkImportScreen({super.key});

  @override
  State<UserBulkImportScreen> createState() => _UserBulkImportScreenState();
}

class _UserBulkImportScreenState extends State<UserBulkImportScreen> {
  late UserBulkImportController controller;
  ValueNotifier<List> csvData = ValueNotifier([]);

  @override
  void initState() {
    super.initState();
    controller = Get.put(UserBulkImportController());
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<UserBulkImportController>();
  }

  void showConfirmationModal() {
    AppModal.show(
      context: context,
      builder: (ctx) => Container(
        margin: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(kBorderRadius),
        ),
        padding: const EdgeInsets.all(kSpacing),
        child: Obx(
          () => SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate('import_preview').toTitleCase(),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: kSpacing),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ValueListenableBuilder(
                    valueListenable: csvData,
                    builder: (context, value, child) => DataTable(
                      columnSpacing: 12,
                      horizontalMargin: 12,
                      columns: [
                        DataColumn(
                          label: Text(
                            AppHelper.translate('no').toUpperCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            AppHelper.translate('name').toUpperCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            AppHelper.translate('reg_id').toUpperCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            AppHelper.translate('email').toUpperCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ),
                        DataColumn(
                          label: Text(
                            AppHelper.translate('password').toUpperCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                      rows: [
                        for (var i = 1; i < value.length; i++)
                          DataRow(
                            cells: [
                              DataCell(Text(AppHelper.translate('row_number', args: [i.toString()]))),
                              DataCell(Text(value[i][1]?.toString() ?? '')),
                              DataCell(Text(value[i][2]?.toString() ?? '')),
                              DataCell(Text(value[i][3]?.toString() ?? '')),
                              DataCell(Text(value[i][4]?.toString() ?? '')),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: kSpacing),
                if (controller.uploadProgress.value > 0)
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppHelper.translate('upload_progress'), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
                      LinearProgressIndicator(
                        value: controller.uploadProgress.value,
                        backgroundColor: Colors.blueGrey.shade50,
                        valueColor: AlwaysStoppedAnimation<Color>(Theme.of(context).primaryColor),
                      ),
                      Text(
                        '${(controller.uploadProgress.value * 100).toStringAsFixed(0)}%',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 12),
                      ),
                    ],
                  ),
                if (controller.errorMessage.value != null)
                  Padding(
                    padding: const EdgeInsets.only(top: kSpacing),
                    child: Text(
                      controller.errorMessage.value!,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.red),
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: kSpacing),
                  child: Align(
                    alignment: Alignment.topRight,
                    child: DynamicButton(
                      onTap: () async {
                        await controller.saveImport(csvData: csvData.value, context: context);
                        if (controller.errorMessage.value == null) {
                          AppSnackbar.success(context, AppHelper.translate('import_success'));
                          Navigator.pop(context);
                        } else {
                          AppSnackbar.error(context, controller.errorMessage.value!);
                        }
                      },
                      builder: (isHovered) => Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Remix.upload_2_fill, color: Colors.white),
                          SizedBox(width: 5),
                          Text(
                            AppHelper.translate('save').toTitleCase(),
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                          ),
                        ],
                      ),
                      backgroundColor: Theme.of(context).primaryColor,
                      hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                      padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      alignment: Alignment.center,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppHelper.translate('bulk_import').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => controller.generateCsvTemplate(context),
            icon: Icon(
              Remix.file_excel_2_line,
              color: Colors.blueAccent,
            ),
            label: Text(
              AppHelper.translate('template').toSentenceCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.blueAccent, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
      body: Obx(
        () => SingleChildScrollView(
          padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
          child: Container(
            padding: EdgeInsets.symmetric(vertical: kSpacing),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(kBorderRadius),
            ),
            child: Padding(
              padding: EdgeInsets.all(kSpacing),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _userType(),
                  if (controller.userType.value == UserType.student) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: kSpacing * 2),
                      child: _classroomField(),
                    ),
                  ],
                  const SizedBox(height: kSpacing),
                  documentField(),
                  if (controller.errorMessage.value != null)
                    Padding(
                      padding: const EdgeInsets.only(top: kSpacing),
                      child: Text(
                        controller.errorMessage.value!,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.red),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: kSpacing),
                    child: Align(
                      alignment: Alignment.topRight,
                      child: DynamicButton(
                        onTap: csvData.value.isEmpty ? null : showConfirmationModal,
                        builder: (isHovered) => Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Remix.upload_2_fill, color: Colors.white),
                            SizedBox(width: 5),
                            Text(
                              AppHelper.translate('import').toTitleCase(),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                            ),
                          ],
                        ),
                        backgroundColor: Theme.of(context).primaryColor,
                        hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                        padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                        borderRadius: BorderRadius.circular(5),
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

  Widget _userType() {
    UserType? type = controller.userType.value;
    return Center(
      child: Wrap(
        spacing: 5,
        runSpacing: 5,
        alignment: WrapAlignment.center,
        children: UserType.values.where((e) => e != UserType.adminDepartment).map((val) {
          return buildChoice(
            label: AppHelper.translate(UserModel.userTypeString(val) ?? '').toSentenceCase(),
            selected: type == val,
            onSelect: (value) => controller.userType.value = val,
          );
        }).toList(),
      ),
    );
  }

  Widget _classroomField() => DropdownSearchFieldWidget<ClassroomModel>(
    labelText: AppHelper.translate('classroom_required', args: [AppHelper.translate('classroom').toTitleCase()]),
    hintText: AppHelper.translate('select_classroom').toSentenceCase(),
    selectedValue: controller.selectedClassroom.value,
    asyncItems: (filter) async => AcademyService.getClassroom(filter),
    itemAsString: (ClassroomModel item) => item.name ?? '',
    onChanged: (item) => controller.selectedClassroom.value = item,
    compareFn: (i, s) => i.id == s.id,
  );

  Widget documentField() => GestureDetector(
    onTap: () async {
      PlatformFile? pickFile = await StorageService.pickFile(allowedType: ['csv']);
      if (pickFile == null) {
        AppSnackbar.warning(context, AppHelper.translate('no_file_selected'));
        return;
      }
      controller.pickedFile.value = pickFile;
      Uint8List? data = pickFile.bytes;
      if (data == null && pickFile.path != null) {
        data = await File(pickFile.path!).readAsBytes();
      }
      if (data == null) {
        AppSnackbar.error(context, AppHelper.translate('file_read_error'));
        return;
      }
      String resultString = String.fromCharCodes(data);
      csvData.value = const CsvToListConverter().convert(resultString);
      showConfirmationModal();
    },
    child: Container(
      height: 100,
      width: double.infinity,
      margin: const EdgeInsets.symmetric(horizontal: 0, vertical: 10),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
      decoration: BoxDecoration(
        color: Theme.of(context).canvasColor,
        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(EvaIcons.uploadOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8), size: 34),
          Text(
            controller.pickedFile.value?.name ?? AppHelper.translate('upload_csv_file'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8)),
          ),
        ],
      ),
    ),
  );

  Widget buildChoice({
    required String label,
    Function(bool value)? onSelect,
    required bool selected,
  }) => FilterChip(
    backgroundColor: Theme.of(context).cardColor,
    showCheckmark: false,
    selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
    labelStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(
      fontWeight: FontWeight.w500,
      fontSize: 13,
      color: selected ? Colors.white : Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
    side: BorderSide(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
    label: Text(label.toSentenceCase()),
    selected: selected,
    onSelected: onSelect,
  );
}
