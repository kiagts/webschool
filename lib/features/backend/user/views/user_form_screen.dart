import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_separator/easy_separator.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/institutional/faculty_model.dart';
import 'package:skulhub/models/institutional/section_model.dart';
import 'package:skulhub/models/institutional/study_year_model.dart';
import 'package:skulhub/models/institutional/track_major_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dropdown_search_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

import '../controllers/user_form_controller.dart';

class UserFormScreen extends StatefulWidget {
  final UserModel? user;
  const UserFormScreen({super.key, this.user});

  @override
  State<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends State<UserFormScreen> {
  late UserFormController controller;
  final InstitutionSettingController institutionController = Get.find<InstitutionSettingController>();

  @override
  void initState() {
    super.initState();
    controller = Get.put(UserFormController(userId: widget.user?.id));
  }

  @override
  void dispose() {
    Get.delete<UserFormController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('user_form').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: controller.firstLoading.value
            ? const LoadingAnimationWidget()
            : SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  vertical: kSpacing,
                  horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: kSpacing),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(kBorderRadius),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(kSpacing),
                    child: FormBuilder(
                      key: controller.formKey,
                      child: StaggeredGrid.count(
                        crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                        crossAxisSpacing: kSpacing,
                        mainAxisSpacing: kSpacing,
                        children: [
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildImageField()),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: _userType()),
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: FormBuilderTextField(
                              name: 'name',
                              controller: controller.nameController,
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                labelText: '${AppHelper.translate('name').toTitleCase()}*',
                                hintText: AppHelper.translate('name').toTitleCase(),
                                prefixIcon: Icon(EvaIcons.personOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                              ),
                              style: AppDecoration.inputTextStyle(context),
                              validator: FormBuilderValidators.required(errorText: AppHelper.translate('required').toSentenceCase()),
                            ),
                          ),
                          if (widget.user == null)
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 1,
                              child: FormBuilderTextField(
                                name: 'email',
                                controller: controller.emailController,
                                enabled: widget.user == null,
                                decoration: AppDecoration.customInputDecoration(
                                  context,
                                  labelText: '${AppHelper.translate('email').toTitleCase()}*',
                                  hintText: AppHelper.translate('email').toTitleCase(),
                                  prefixIcon: Icon(EvaIcons.emailOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                ),
                                style: AppDecoration.inputTextStyle(context),
                                validator: FormBuilderValidators.compose([
                                  FormBuilderValidators.required(errorText: AppHelper.translate('required').toSentenceCase()),
                                  FormBuilderValidators.email(errorText: AppHelper.translate('enter_valid_email_address').toSentenceCase()),
                                ]),
                              ),
                            ),
                          if (widget.user == null)
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 1,
                              child: FormBuilderTextField(
                                name: 'password',
                                controller: controller.passwordController,
                                decoration: AppDecoration.customInputDecoration(
                                  context,
                                  labelText: '${AppHelper.translate('password').toTitleCase()}*',
                                  hintText: AppHelper.translate('enter_your_password').toSentenceCase(),
                                  prefixIcon: Icon(EvaIcons.shieldOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                ),
                                style: AppDecoration.inputTextStyle(context),
                                validator: FormBuilderValidators.compose([
                                  FormBuilderValidators.required(errorText: AppHelper.translate('required').toSentenceCase()),
                                  FormBuilderValidators.minLength(8, errorText: AppHelper.translate('password_validation_digit', args: ['8']).toSentenceCase()),
                                ]),
                              ),
                            ),
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 1,
                            child: FormBuilderTextField(
                              name: 'phone',
                              controller: controller.phoneController,
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                labelText: AppHelper.translate('phone').toTitleCase(),
                                hintText: AppHelper.translate('phone').toTitleCase(),
                                prefixIcon: Icon(EvaIcons.phoneCallOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                              ),
                              style: AppDecoration.inputTextStyle(context),
                            ),
                          ),
                          StaggeredGridTile.fit(crossAxisCellCount: 1, child: _gender()),
                          StaggeredGridTile.fit(crossAxisCellCount: 1, child: _birthdateField()),
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 2,
                            child: FormBuilderTextField(
                              name: 'address',
                              controller: controller.addressController,
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                labelText: AppHelper.translate('address').toTitleCase(),
                                hintText: AppHelper.translate('address').toTitleCase(),
                                prefixIcon: Icon(Remix.map_pin_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                              ),
                              style: AppDecoration.inputTextStyle(context),
                            ),
                          ),
                          StaggeredGridTile.fit(crossAxisCellCount: 2, child: getExtraField()),
                          // ────────────────────── UPDATE EMAIL (only for edit) ──────────────────────
                          if (widget.user != null) ...[
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 2,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 20),
                                child: FormBuilder(
                                  key: controller.formUpdateEmailKey,
                                  child: FormBuilderTextField(
                                    name: 'update_email',
                                    controller: controller.updateEmailController,
                                    decoration: AppDecoration.customInputDecoration(
                                      context,
                                      labelText: AppHelper.translate('update_email').toTitleCase(),
                                      hintText: AppHelper.translate('enter_new_email').toSentenceCase(),
                                      prefixIcon: Icon(
                                        EvaIcons.emailOutline,
                                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                      ),
                                    ),
                                    style: AppDecoration.inputTextStyle(context),
                                    validator: FormBuilderValidators.compose([
                                      FormBuilderValidators.required(errorText: AppHelper.translate('required').toSentenceCase()),
                                      FormBuilderValidators.email(errorText: AppHelper.translate('enter_valid_email_address').toSentenceCase()),
                                    ]),
                                  ),
                                ),
                              ),
                            ),
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 2,
                              child: DynamicButton(
                                isLoading: controller.updateEmailLoading.value,
                                onTap: () => controller.updateEmail(context: context),
                                builder: (isHovered) => Text(
                                  AppHelper.translate('update_email').toTitleCase(),
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                backgroundColor: Colors.deepPurple,
                                hoverColor: Colors.deepPurple.withOpacity(0.8),
                                padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),

                            StaggeredGridTile.fit(
                              crossAxisCellCount: 2,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 20),
                                child: FormBuilder(
                                  key: controller.formUpdatePasswordKey,
                                  child: FormBuilderTextField(
                                    name: 'update_password',
                                    controller: controller.updatePasswordController,
                                    decoration: AppDecoration.customInputDecoration(
                                      context,
                                      labelText: AppHelper.translate('update_password').toTitleCase(),
                                      hintText: AppHelper.translate('enter_new_password').toSentenceCase(),
                                      prefixIcon: Icon(EvaIcons.shieldOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                    ),
                                    style: AppDecoration.inputTextStyle(context),
                                    validator: FormBuilderValidators.minLength(8, errorText: AppHelper.translate('password_validation_digit', args: ['8']).toSentenceCase()),
                                  ),
                                ),
                              ),
                            ),
                            StaggeredGridTile.fit(
                              crossAxisCellCount: 2,
                              child: DynamicButton(
                                isLoading: controller.isLoading.value,
                                onTap: () => controller.updatePassword(context: context),
                                builder: (isHovered) => Text(
                                  AppHelper.translate('update_password').toTitleCase(),
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                backgroundColor: Colors.orange,
                                hoverColor: Colors.orange.withOpacity(0.8),
                                padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ],
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 2,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                '* ${AppHelper.translate('is_required').toSentenceCase()}',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ),
                          StaggeredGridTile.fit(
                            crossAxisCellCount: 2,
                            child: Align(
                              alignment: Alignment.topRight,
                              child: DynamicButton(
                                isLoading: controller.isLoading.value,
                                onTap: controller.isLoading.value
                                    ? null
                                    : () async {
                                        bool success = await controller.saveData(context: context);
                                        if (success && context.mounted) {
                                          Navigator.pop(context);
                                        }
                                      },
                                builder: (isHovered) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Remix.save_line, color: Colors.white),
                                    const SizedBox(width: 5),
                                    Text(
                                      AppHelper.translate('save').toTitleCase(),
                                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                                backgroundColor: Theme.of(context).primaryColor,
                                hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                                padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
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
      ),
    );
  }

  Widget _buildImageField() => Center(
    child: ImageFieldWidget(
      imageUrl: controller.imageUrl.value,
      fileImage: controller.fileImage.value,
      width: 100,
      height: 100,
      borderRadius: 100,
      onTap: () => AppModal.show(
        context: context,
        builder: (ctx) => ImagePickerSheet(
          cameraTap: () async {
            Navigator.pop(ctx);
            var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
            if (getImage == null) return;
            controller.fileImage.value = getImage;
          },
          galleryTap: () async {
            Navigator.pop(ctx);
            var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
            if (getImage == null) return;
            controller.fileImage.value = getImage;
          },
        ),
        alignment: Alignment.bottomCenter,
      ),
    ),
  );

  Widget _userType() {
    UserType? type = controller.userType.value;
    return Center(
      child: Wrap(
        spacing: 5,
        runSpacing: 5,
        alignment: WrapAlignment.center,
        children: UserType.values.where((e) => e != UserType.adminDepartment).map((val) {
          return buildChoice(
            label: AppHelper.translate(UserModel.userTypeString(val)!).toSentenceCase(),
            selected: type == val,
            onSelect: widget.user != null
                ? null
                : (value) {
                    controller.userType.value = val;
                    if (val != UserType.student) {
                      controller.isParentDetailSelected.value = false;
                      controller.isGuardianDetailSelected.value = false;
                      controller.isDualAdmission.value = false;
                    }
                    if (val != UserType.teacher && val != UserType.staff) {
                      controller.isCounselor.value = false;
                      controller.canAccessReport.value = false;
                      controller.canManageFacilities.value = false;
                    }
                  },
          );
        }).toList(),
      ),
    );
  }

  Widget buildChoice({required String label, Function(bool)? onSelect, required bool selected}) => FilterChip(
    backgroundColor: Theme.of(context).cardColor,
    showCheckmark: false,
    selectedColor: Theme.of(context).colorScheme.primary.withOpacity(0.8),
    labelStyle: Theme.of(context).textTheme.bodySmall?.copyWith(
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

  Widget _gender() => FormBuilderDropdown<String>(
    name: 'gender',
    hint: Text(
      AppHelper.translate('select_gender').toSentenceCase(),
      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
    ),
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: AppHelper.translate('gender').toTitleCase(),
      prefixIcon: Icon(Remix.genderless_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
    ),
    items: ['male', 'female', 'other'].map((gender) {
      return DropdownMenuItem<String>(
        value: gender,
        child: Text(AppHelper.translate(gender).toSentenceCase(), style: AppDecoration.inputTextStyle(context)),
      );
    }).toList(),
    initialValue: controller.gender.value,
    onChanged: (value) => controller.gender.value = value,
  );

  Widget _birthdateField() => FormBuilderDateTimePicker(
    name: 'birthdate',
    initialValue: controller.birthdate.value != null ? controller.birthdate.value!.toDate() : null,
    inputType: InputType.date,
    format: DateFormat('dd/MM/yyyy'),
    decoration: AppDecoration.customInputDecoration(
      context,
      labelText: AppHelper.translate('birthdate').toTitleCase(),
      hintText: AppHelper.translate('birthdate').toTitleCase(),
      prefixIcon: Icon(EvaIcons.calendarOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
    ),
    style: AppDecoration.inputTextStyle(context),
    onChanged: (value) {
      controller.birthdate.value = value != null ? Timestamp.fromDate(value) : null;
    },
  );

  Widget getExtraField() => EasySeparatedColumn(
    separatorBuilder: (context, index) => const SizedBox(height: kSpacing),
    children: [
      // 1. TAMBAHKAN UserType.principal & UserType.staff agar memiliki field Registration ID (NIP/NIK)
      if (controller.userType.value == UserType.student || controller.userType.value == UserType.teacher || controller.userType.value == UserType.staff || controller.userType.value == UserType.principal)
        FormBuilderTextField(
          name: 'registration_id',
          controller: controller.regIdController,
          decoration: AppDecoration.customInputDecoration(
            context,
            labelText: AppHelper.translate('registration_id').toTitleCase(),
            hintText: AppHelper.translate('registration_id').toTitleCase(),
            prefixIcon: Icon(EvaIcons.behanceOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
          ),
          style: AppDecoration.inputTextStyle(context),
        ),

      if (controller.userType.value == UserType.teacher)
        FormBuilderTextField(
          name: 'teacher_code',
          controller: controller.teacherCodeController,
          decoration: AppDecoration.customInputDecoration(
            context,
            labelText: AppHelper.translate('teacher_code').toTitleCase(),
            hintText: AppHelper.translate('teacher_code').toTitleCase(),
            prefixIcon: Icon(EvaIcons.code, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
          ),
          style: AppDecoration.inputTextStyle(context),
          validator: FormBuilderValidators.maxLength(4, errorText: AppHelper.translate('teacher_code_max_length', args: ['4']).toSentenceCase()),
        ),

      // 2. TAMBAHKAN UserType.principal & UserType.staff agar bisa memasukkan posisi jabatannya
      if (controller.userType.value == UserType.parent || controller.userType.value == UserType.staff || controller.userType.value == UserType.principal)
        FormBuilderTextField(
          name: 'occupation',
          controller: controller.occupationController,
          decoration: AppDecoration.customInputDecoration(
            context,
            labelText: AppHelper.translate('occupation').toTitleCase(),
            hintText: AppHelper.translate('occupation').toTitleCase(),
            prefixIcon: Icon(EvaIcons.briefcaseOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
          ),
          style: AppDecoration.inputTextStyle(context),
        ),

      if (controller.userType.value == UserType.teacher || controller.userType.value == UserType.staff)
        Wrap(
          spacing: kSpacing,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => controller.isCounselor.value = !controller.isCounselor.value,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: controller.isCounselor.value,
                    onChanged: (value) => controller.isCounselor.value = value ?? false,
                  ),
                  Text(
                    AppHelper.translate('is_counselor').toTitleCase(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => controller.canAccessReport.value = !controller.canAccessReport.value,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: controller.canAccessReport.value,
                    onChanged: (value) => controller.canAccessReport.value = value ?? false,
                  ),
                  Text(
                    AppHelper.translate('can_access_report').toTitleCase(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => controller.canManageFacilities.value = !controller.canManageFacilities.value,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Checkbox(
                    value: controller.canManageFacilities.value,
                    onChanged: (value) => controller.canManageFacilities.value = value ?? false,
                  ),
                  Text(
                    AppHelper.translate('can_manage_facilities').toTitleCase(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
          ],
        ),

      if (controller.userType.value == UserType.student) ...[
        Row(
          children: [
            Checkbox(
              value: controller.isParentDetailSelected.value,
              onChanged: (value) => controller.isParentDetailSelected.value = value ?? false,
            ),
            Text(
              AppHelper.translate('parent_detail').toTitleCase(),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
            ),
            const SizedBox(width: kSpacing),
            Checkbox(
              value: controller.isGuardianDetailSelected.value,
              onChanged: (value) => controller.isGuardianDetailSelected.value = value ?? false,
            ),
            Text(
              AppHelper.translate('guardian_detail').toTitleCase(),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
            ),
          ],
        ),
        if (controller.isParentDetailSelected.value) ...[
          parentDetails(type: ParentType.father),
          parentDetails(type: ParentType.mother),
        ],
        if (controller.isGuardianDetailSelected.value) parentDetails(type: ParentType.guardian),
        _buildAdmissionDropdowns(isPrimary: true),
        if (institutionController.schoolSetting.value?.supportsDualPaths == true)
          Row(
            children: [
              Checkbox(
                value: controller.isDualAdmission.value,
                onChanged: (value) => controller.isDualAdmission.value = value ?? false,
              ),
              Text(
                AppHelper.translate('enable_remote_admission').toTitleCase(),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
              ),
            ],
          ),
        if (controller.isDualAdmission.value && institutionController.schoolSetting.value?.supportsDualPaths == true) _buildAdmissionDropdowns(isPrimary: false),
      ],
    ],
  );

  Widget parentDetails({required ParentType type}) {
    String typeToString = StudentParentModel.parentTypeString(type) ?? '';
    return EasySeparatedColumn(
      separatorBuilder: (context, index) => const SizedBox(height: 20),
      children: [
        DropdownSearchFieldWidget<UserModel>(
          labelText: AppHelper.translate('parent_type_account', args: [typeToString]).toTitleCase(),
          hintText: AppHelper.translate('select_parent_type_account', args: [typeToString]).toSentenceCase(),
          selectedValue: type == ParentType.father ? controller.father.value : (type == ParentType.mother ? controller.mother.value : controller.guardian.value),
          asyncItems: (type) async => controller.getParent(type),
          itemAsString: (UserModel item) => item.name ?? '',
          onChanged: (item) {
            if (item != null) {
              controller.autoUpdateParentValue(parent: item, type: type);
              if (type == ParentType.father) {
                controller.father.value = item;
              } else if (type == ParentType.mother) {
                controller.mother.value = item;
              } else {
                controller.guardian.value = item;
              }
            }
          },
          compareFn: (i, s) => i.id == s.id,
        ),
        ...(controller.parentTextController[type] ?? {}).entries.map((MapEntry<String, TextEditingController> entry) {
          return FormBuilderTextField(
            name: '${typeToString}_${entry.key}',
            controller: controller.parentTextController[type]?[entry.key],
            decoration: AppDecoration.customInputDecoration(
              context,
              labelText: '$typeToString ${AppHelper.translate(entry.key).toTitleCase()}',
              hintText: '$typeToString ${AppHelper.translate(entry.key).toTitleCase()}',
            ),
            style: AppDecoration.inputTextStyle(context),
          );
        }),
        Divider(height: kSpacing * 3, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ],
    );
  }

  Widget _buildAdmissionDropdowns({bool isPrimary = false}) {
    String labelPrefix = isPrimary ? 'Primary (In-Person)' : 'Secondary (Remote)';
    return EasySeparatedColumn(
      separatorBuilder: (context, index) => const SizedBox(height: kSpacing),
      children: [
        Text(
          AppHelper.translate('$labelPrefix Admission').toTitleCase(),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold),
        ),
        if (institutionController.schoolSetting.value?.type == 'university') ...[
          DropdownSearchFieldWidget<FacultyModel>(
            labelText: '${AppHelper.translate('faculty').toTitleCase()}*',
            hintText: AppHelper.translate('select_faculty').toSentenceCase(),
            selectedValue: isPrimary ? controller.selectedFaculty.value : controller.selectedFacultySecondary.value,
            asyncItems: (val) async => await controller.fetchFaculties(isPrimary: isPrimary),
            itemAsString: (FacultyModel item) => item.name ?? '',
            dropdownBuilder: (context, selectedItem) => Text(
              (isPrimary ? controller.selectedFaculty.value?.name : controller.selectedFacultySecondary.value?.name) ?? AppHelper.translate('select_faculty').toSentenceCase(),
              style: AppDecoration.inputTextStyle(context),
            ),
            onChanged: (item) async {
              if (isPrimary) {
                controller.selectedFaculty.value = item;
                controller.resetDownstreamSelectionsPrimary(facultyChanged: true);
              } else {
                controller.selectedFacultySecondary.value = item;
                controller.resetDownstreamSelectionsSecondary(facultyChanged: true);
              }
            },
            compareFn: (i, s) => i.id == s.id,
          ),
          DropdownSearchFieldWidget<DepartmentModel>(
            labelText: '${AppHelper.translate('department').toTitleCase()}*',
            hintText: AppHelper.translate('select_department').toSentenceCase(),
            selectedValue: isPrimary ? controller.selectedDepartment.value : controller.selectedDepartmentSecondary.value,
            asyncItems: (val) async => await controller.fetchDepartments(isPrimary: isPrimary),
            itemAsString: (DepartmentModel item) => item.name ?? '',
            enable: (isPrimary ? controller.selectedFaculty.value : controller.selectedFacultySecondary.value) != null,
            dropdownBuilder: (context, selectedItem) => Text(
              (isPrimary ? controller.selectedDepartment.value?.name : controller.selectedDepartmentSecondary.value?.name) ?? AppHelper.translate('select_department').toSentenceCase(),
              style: AppDecoration.inputTextStyle(context),
            ),
            onChanged: (item) async {
              if (isPrimary) {
                controller.selectedDepartment.value = item;
                controller.resetDownstreamSelectionsPrimary(departmentChanged: true);
              } else {
                controller.selectedDepartmentSecondary.value = item;
                controller.resetDownstreamSelectionsSecondary(departmentChanged: true);
              }
            },
            compareFn: (i, s) => i.id == s.id,
          ),
        ],
        DropdownSearchFieldWidget<TrackMajorModel>(
          labelText: '${AppHelper.translate('track_major').toTitleCase()}*',
          hintText: AppHelper.translate('select_track_major').toSentenceCase(),
          selectedValue: isPrimary ? controller.selectedTrackMajor.value : controller.selectedTrackMajorSecondary.value,
          asyncItems: (val) async => await controller.fetchTrackMajors(isPrimary: isPrimary),
          itemAsString: (TrackMajorModel item) => item.name ?? '',
          enable: institutionController.schoolSetting.value?.type == 'university' ? (isPrimary ? controller.selectedDepartment.value : controller.selectedDepartmentSecondary.value) != null : true,
          dropdownBuilder: (context, selectedItem) => Text(
            (isPrimary ? controller.selectedTrackMajor.value?.name : controller.selectedTrackMajorSecondary.value?.name) ?? AppHelper.translate('select_track_major').toSentenceCase(),
            style: AppDecoration.inputTextStyle(context),
          ),
          onChanged: (item) async {
            if (isPrimary) {
              controller.selectedTrackMajor.value = item;
              controller.resetDownstreamSelectionsPrimary(trackMajorChanged: true);
            } else {
              controller.selectedTrackMajorSecondary.value = item;
              controller.resetDownstreamSelectionsSecondary(trackMajorChanged: true);
            }
          },
          compareFn: (i, s) => i.id == s.id,
        ),
        DropdownSearchFieldWidget<StudyYearModel>(
          labelText: '${AppHelper.translate('study_year').toTitleCase()}*',
          hintText: AppHelper.translate('select_study_year').toSentenceCase(),
          selectedValue: isPrimary ? controller.selectedStudyYear.value : controller.selectedStudyYearSecondary.value,
          asyncItems: (val) async => await controller.fetchStudyYears(isPrimary: isPrimary),
          itemAsString: (StudyYearModel item) => item.name ?? '',
          dropdownBuilder: (context, selectedItem) => Text(
            (isPrimary ? controller.selectedStudyYear.value?.name : controller.selectedStudyYearSecondary.value?.name) ?? AppHelper.translate('select_study_year').toSentenceCase(),
            style: AppDecoration.inputTextStyle(context),
          ),
          onChanged: (item) async {
            if (isPrimary) {
              controller.selectedStudyYear.value = item;
              controller.resetDownstreamSelectionsPrimary(studyYearChanged: true);
            } else {
              controller.selectedStudyYearSecondary.value = item;
              controller.resetDownstreamSelectionsSecondary(studyYearChanged: true);
            }
          },
          compareFn: (i, s) => i.id == s.id,
        ),
        DropdownSearchFieldWidget<SectionModel>(
          labelText: '${AppHelper.translate('section').toTitleCase()}*',
          hintText: AppHelper.translate('select_section').toSentenceCase(),
          selectedValue: isPrimary ? controller.selectedSection.value : controller.selectedSectionSecondary.value,
          asyncItems: (val) async => await controller.fetchSections(isPrimary: isPrimary),
          itemAsString: (SectionModel item) => item.name ?? '',
          enable: (isPrimary ? controller.selectedTrackMajor.value : controller.selectedTrackMajorSecondary.value) != null && (isPrimary ? controller.selectedStudyYear.value : controller.selectedStudyYearSecondary.value) != null,
          dropdownBuilder: (context, selectedItem) => Text(
            (isPrimary ? controller.selectedSection.value?.name : controller.selectedSectionSecondary.value?.name) ?? AppHelper.translate('select_section').toSentenceCase(),
            style: AppDecoration.inputTextStyle(context),
          ),
          onChanged: (item) async {
            if (isPrimary) {
              controller.selectedSection.value = item;
              controller.resetDownstreamSelectionsPrimary(sectionChanged: true);
            } else {
              controller.selectedSectionSecondary.value = item;
              controller.resetDownstreamSelectionsSecondary(sectionChanged: true);
            }
          },
          compareFn: (i, s) => i.id == s.id,
        ),
        DropdownSearchFieldWidget<ClassroomModel>(
          labelText: '${AppHelper.translate('classroom').toTitleCase()}*',
          hintText: AppHelper.translate('select_classroom').toSentenceCase(),
          selectedValue: isPrimary ? controller.selectedClassroom.value : controller.selectedClassroomSecondary.value,
          asyncItems: (val) async => await controller.fetchClassrooms(isPrimary: isPrimary),
          itemAsString: (ClassroomModel item) => item.name ?? '',
          enable: (isPrimary ? controller.selectedSection.value : controller.selectedSectionSecondary.value) != null,
          dropdownBuilder: (context, selectedItem) => Text(
            (isPrimary ? controller.selectedClassroom.value?.name : controller.selectedClassroomSecondary.value?.name) ?? AppHelper.translate('select_classroom').toSentenceCase(),
            style: AppDecoration.inputTextStyle(context),
          ),
          onChanged: (item) {
            if (isPrimary) {
              controller.selectedClassroom.value = item;
            } else {
              controller.selectedClassroomSecondary.value = item;
            }
          },
          compareFn: (i, s) => i.id == s.id,
        ),
      ],
    );
  }
}
