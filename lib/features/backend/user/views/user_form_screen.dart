import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_separator/easy_separator.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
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
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/constans/app_constants.dart';

import '../controllers/user_form_controller.dart';
import 'user_bulk_import_screen.dart';

class UserFormScreen extends StatefulWidget {
  final UserModel? user;
  const UserFormScreen({super.key, this.user});

  @override
  State<UserFormScreen> createState() => _UserFormScreenState();
}

class _UserFormScreenState extends State<UserFormScreen> {
  late UserFormController userFormController;

  @override
  void initState() {
    super.initState();
    userFormController = Get.put(UserFormController(userId: widget.user?.id));
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<UserFormController>();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('user_form').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: userFormController.firstLoading.value
            ? LoadingAnimationWidget()
            : SingleChildScrollView(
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
                        FormBuilder(
                          key: userFormController.formKey,
                          child: StaggeredGrid.count(
                            crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                            crossAxisSpacing: kSpacing,
                            mainAxisSpacing: kSpacing * 2,
                            children: [
                              StaggeredGridTile.fit(crossAxisCellCount: 2, child: _buildImageField()),
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 2,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  child: _userType(),
                                ),
                              ),
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 1,
                                child: FormBuilderTextField(
                                  name: 'name',
                                  controller: userFormController.nameController,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    labelText: '${AppHelper.translate('name').toTitleCase()}*',
                                    hintText: AppHelper.translate('name').toTitleCase(),
                                    prefixIcon: Icon(EvaIcons.personOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                  ),
                                  style: AppDecoration.inputTextStyle(context),
                                  validator: FormBuilderValidators.compose([
                                    FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                                  ]),
                                ),
                              ),
                              if (widget.user == null)
                                StaggeredGridTile.fit(
                                  crossAxisCellCount: 1,
                                  child: FormBuilderTextField(
                                    name: 'email',
                                    controller: userFormController.emailController,
                                    enabled: widget.user == null,
                                    decoration: AppDecoration.customInputDecoration(
                                      context,
                                      labelText: '${AppHelper.translate('email').toTitleCase()}*',
                                      hintText: AppHelper.translate('email').toTitleCase(),
                                      prefixIcon: Icon(EvaIcons.emailOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                    ),
                                    style: AppDecoration.inputTextStyle(context),
                                    validator: FormBuilderValidators.compose([
                                      FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                                      FormBuilderValidators.email(errorText: AppHelper.translate('enter_valid_email_address').toSentenceCase()),
                                    ]),
                                  ),
                                ),
                              if (widget.user == null)
                                StaggeredGridTile.fit(
                                  crossAxisCellCount: 1,
                                  child: ValueListenableBuilder(
                                    valueListenable: userFormController.passwordController,
                                    builder: (context, value, child) {
                                      return FormBuilderTextField(
                                        name: 'password',
                                        controller: userFormController.passwordController,
                                        decoration: AppDecoration.customInputDecoration(
                                          context,
                                          labelText: '${AppHelper.translate('password').toTitleCase()}*',
                                          hintText: AppHelper.translate('enter_your_password').toSentenceCase(),
                                          prefixIcon: Icon(EvaIcons.shieldOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                        ),
                                        style: AppDecoration.inputTextStyle(context),
                                        validator: FormBuilderValidators.compose([
                                          FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                                          FormBuilderValidators.minLength(8, errorText: AppHelper.translate('password_validation_digit', args: ['8']).toSentenceCase()),
                                        ]),
                                      );
                                    },
                                  ),
                                ),
                              StaggeredGridTile.fit(
                                crossAxisCellCount: 1,
                                child: FormBuilderTextField(
                                  name: 'phone',
                                  controller: userFormController.phoneController,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    hintText: AppHelper.translate('phone').toTitleCase(),
                                    labelText: AppHelper.translate('phone').toTitleCase(),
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
                                  controller: userFormController.addressController,
                                  decoration: AppDecoration.customInputDecoration(
                                    context,
                                    labelText: AppHelper.translate('address').toTitleCase(),
                                    hintText: AppHelper.translate('address').toTitleCase(),
                                    prefixIcon: Icon(Remix.map_pin_2_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                  ),
                                  style: AppDecoration.inputTextStyle(context),
                                ),
                              ),
                            ],
                          ),
                        ),
                        getExtraField(),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            '* ${AppHelper.translate('is_required')}',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500, fontStyle: FontStyle.italic),
                          ),
                        ),
                        Align(
                          alignment: Alignment.topRight,
                          child: Obx(
                            () => DynamicButton(
                              isLoading: userFormController.isLoading.value,
                              onTap: widget.user == null ? () => userFormController.addUser(context: context) : () => userFormController.editUser(context: context),
                              builder: (isHovered) => Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(EvaIcons.paperPlaneOutline, color: Colors.white),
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
                        if (widget.user != null) ...[
                          Divider(height: kSpacing * 4, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FormBuilder(
                                key: userFormController.formUpdatePasswordKey,
                                child: ValueListenableBuilder(
                                  valueListenable: userFormController.updatePasswordController,
                                  builder: (context, value, child) {
                                    return FormBuilderTextField(
                                      name: 'update_password',
                                      controller: userFormController.updatePasswordController,
                                      decoration: AppDecoration.customInputDecoration(
                                        context,
                                        labelText: AppHelper.translate('update_password').toTitleCase(),
                                        hintText: AppHelper.translate('enter_new_password').toSentenceCase(),
                                        prefixIcon: Icon(EvaIcons.shieldOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
                                      ),
                                      style: AppDecoration.inputTextStyle(context),
                                      validator: FormBuilderValidators.compose([
                                        FormBuilderValidators.minLength(8, errorText: AppHelper.translate('password_validation_digit', args: ['8']).toSentenceCase()),
                                      ]),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: kSpacing * 2),
                              DynamicButton(
                                isLoading: userFormController.updateLoading.value,
                                onTap: () => userFormController.updatePassword(context: context),
                                builder: (isHovered) => Text(
                                  AppHelper.translate('update_password').toTitleCase(),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                backgroundColor: Colors.orange,
                                hoverColor: Colors.orange.withOpacity(0.8),
                                padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                                borderRadius: BorderRadius.circular(5),
                              ),
                              const SizedBox(height: kSpacing * 4),
                              FormBuilder(
                                key: userFormController.formUpdateEmailKey,

                                child: ValueListenableBuilder(
                                  valueListenable: userFormController.updateEmailController,
                                  builder: (context, value, child) {
                                    return FormBuilderTextField(
                                      name: 'update_email',
                                      controller: userFormController.updateEmailController,
                                      decoration: AppDecoration.customInputDecoration(
                                        context,
                                        labelText: AppHelper.translate('update_email').toTitleCase(),
                                        hintText: AppHelper.translate('enter_new_email').toSentenceCase(),
                                        prefixIcon: const Icon(Remix.mail_line, color: Colors.grey),
                                      ),
                                      style: AppDecoration.inputTextStyle(context),
                                      validator: FormBuilderValidators.compose([
                                        FormBuilderValidators.email(errorText: AppHelper.translate('enter_valid_email_address').toSentenceCase()),
                                      ]),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: kSpacing * 2),
                              DynamicButton(
                                onTap: () => userFormController.updateEmail(context: context),
                                isLoading: userFormController.updateEmailLoading.value,
                                builder: (isHovered) => Text(
                                  AppHelper.translate('update_email').toTitleCase(),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w600, color: Colors.white),
                                ),
                                backgroundColor: Colors.green,
                                hoverColor: Colors.green.withOpacity(0.8),
                                padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildImageField() => Center(
    child: ImageFieldWidget(
      onTap: () => AppModal.show(
        context: context,
        builder: (ctx) => ImagePickerSheet(
          cameraTap: () async {
            Navigator.pop(context);
            var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
            if (getImage == null) return;
            userFormController.fileImage.value = getImage;
          },
          galleryTap: () async {
            Navigator.pop(context);
            var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context);
            if (getImage == null) return;
            userFormController.fileImage.value = getImage;
          },
        ),
        alignment: Alignment.bottomCenter,
      ),
      imageUrl: userFormController.imageUrl.value,
      fileImage: userFormController.fileImage.value,
      width: 100,
      height: 100,
      borderRadius: 100,
    ),
  );

  Widget _userType() {
    UserType? type = userFormController.userType.value;
    return Center(
      child: Wrap(
        spacing: 5,
        runSpacing: 5,
        alignment: WrapAlignment.center,
        children: UserType.values.where((e) => e != UserType.adminDepartment).map((val) {
          return buildChoice(
            label: AppHelper.translate('${UserModel.userTypeString(val)}').toSentenceCase(),
            selected: type == val,
            onSelect: widget.user != null ? null : (value) => userFormController.userType.value = val,
          );
        }).toList(),
      ),
    );
  }

  Widget _gender() => FormBuilderRadioGroup<String>(
    name: 'gender',
    initialValue: userFormController.gender.value,
    onChanged: (value) => userFormController.gender.value = value,
    decoration: AppDecoration.customInputDecoration(context, labelText: AppHelper.translate('gender').toSentenceCase()),
    options: [
      FormBuilderFieldOption(
        value: 'male',
        child: Text(
          AppHelper.translate('male').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
        ),
      ),
      FormBuilderFieldOption(
        value: 'female',
        child: Text(
          AppHelper.translate('female').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
        ),
      ),
    ],
    orientation: OptionsOrientation.horizontal,
  );

  Widget _classroomField() => DropdownSearchFieldWidget<ClassroomModel>(
    labelText: '${AppHelper.translate('classroom').toTitleCase()}*',
    hintText: AppHelper.translate('select_classroom').toSentenceCase(),
    selectedValue: userFormController.selectedClassroom.value,
    asyncItems: (filter) async => AcademyService.getClassroom(filter),
    itemAsString: (ClassroomModel item) => item.name ?? '',
    onChanged: (item) => userFormController.selectedClassroom.value = item,
    compareFn: (i, s) => i.id == s.id,
    enable: widget.user == null,
  );

  Widget buildChoice({required String label, Function(bool value)? onSelect, required bool selected}) => FilterChip(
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

  Widget _birthdateField() {
    return FormBuilderDateTimePicker(
      name: 'birthdate',
      initialValue: userFormController.birthdate.value?.toDate() ?? DateTime.now(),
      firstDate: DateTime(1800),
      lastDate: DateTime.now(),
      format: DateFormat('dd/MM/yyyy'),
      onChanged: (DateTime? value) {
        if (value != null) {
          userFormController.birthdate.value = Timestamp.fromDate(value);
        } else {
          userFormController.birthdate.value = null;
        }
      },
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: AppHelper.translate('birthdate').toTitleCase(),
        hintText: AppHelper.translate('birthdate').toTitleCase(),
        prefixIcon: Icon(EvaIcons.calendarOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ),
      style: AppDecoration.inputTextStyle(context),
    );
  }

  Widget getExtraField() {
    if (userFormController.userType.value == UserType.teacher) return teacherFields();
    if (userFormController.userType.value == UserType.student) return studentFields();
    if (userFormController.userType.value == UserType.parent) return parentFields();
    return const SizedBox();
  }

  Widget teacherFields() => Padding(
    padding: const EdgeInsets.only(top: kSpacing * 2),
    child: StaggeredGrid.count(
      crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
      crossAxisSpacing: kSpacing,
      mainAxisSpacing: kSpacing * 2,
      children: [
        StaggeredGridTile.fit(
          crossAxisCellCount: 1,
          child: FormBuilderTextField(
            name: 'registration_id',
            controller: userFormController.regIdController,
            decoration: AppDecoration.customInputDecoration(
              context,
              labelText: AppHelper.translate('registration_id').toTitleCase(),
              hintText: AppHelper.translate('registration_id').toTitleCase(),
              prefixIcon: Icon(EvaIcons.behanceOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
            ),
            style: AppDecoration.inputTextStyle(context),
          ),
        ),
        StaggeredGridTile.fit(
          crossAxisCellCount: 1,
          child: FormBuilderTextField(
            name: 'teacher_code',
            controller: userFormController.teacherCodeController,
            decoration: AppDecoration.customInputDecoration(
              context,
              labelText: AppHelper.translate('teacher_code').toTitleCase(),
              hintText: AppHelper.translate('teacher_code').toTitleCase(),
              prefixIcon: Icon(EvaIcons.code, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
            ),
            style: AppDecoration.inputTextStyle(context),
            validator: FormBuilderValidators.compose([
              FormBuilderValidators.maxLength(4, errorText: AppHelper.translate('teacher_code_max_length', args: ['4']).toSentenceCase()),
            ]),
          ),
        ),
      ],
    ),
  );

  Widget studentFields() => Padding(
    padding: const EdgeInsets.only(top: kSpacing * 2),
    child: StaggeredGrid.count(
      crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
      crossAxisSpacing: kSpacing,
      mainAxisSpacing: kSpacing * 2,
      children: [
        StaggeredGridTile.fit(crossAxisCellCount: 1, child: _classroomField()),
        StaggeredGridTile.fit(
          crossAxisCellCount: 1,
          child: FormBuilderTextField(
            name: 'registration_id',
            controller: userFormController.regIdController,
            decoration: AppDecoration.customInputDecoration(
              context,
              labelText: AppHelper.translate('registration_id').toTitleCase(),
              hintText: AppHelper.translate('registration_id').toTitleCase(),
              prefixIcon: Icon(EvaIcons.behanceOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
            ),
            style: AppDecoration.inputTextStyle(context),
          ),
        ),
        StaggeredGridTile.fit(
          crossAxisCellCount: 2,
          child: Row(
            children: <Widget>[
              Checkbox(
                value: userFormController.isParentDetailSelected.value,
                onChanged: (value) => userFormController.isParentDetailSelected.value = value!,
              ),
              Text(
                AppHelper.translate('parent_detail').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
              ),
              Checkbox(
                value: userFormController.isGuardianDetailSelected.value,
                onChanged: (value) => userFormController.isGuardianDetailSelected.value = value!,
              ),
              Text(
                AppHelper.translate('guardian_detail').toTitleCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
              ),
            ],
          ),
        ),
        if (userFormController.isParentDetailSelected.value) ...[
          StaggeredGridTile.fit(crossAxisCellCount: 1, child: parentDetails(type: ParentType.father)),
          StaggeredGridTile.fit(crossAxisCellCount: 1, child: parentDetails(type: ParentType.mother)),
        ],
        if (userFormController.isGuardianDetailSelected.value) ...[
          StaggeredGridTile.fit(crossAxisCellCount: 1, child: parentDetails(type: ParentType.guardian)),
        ],
      ],
    ),
  );

  Widget parentFields() => Padding(
    padding: const EdgeInsets.only(top: kSpacing * 2),
    child: FormBuilderTextField(
      name: 'occupation',
      controller: userFormController.occupationController,
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: AppHelper.translate('occupation').toTitleCase(),
        hintText: AppHelper.translate('occupation').toTitleCase(),
        prefixIcon: Icon(EvaIcons.briefcaseOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ),
      style: AppDecoration.inputTextStyle(context),
    ),
  );

  Widget parentDetails({required ParentType type}) {
    String typeToString = StudentParentModel.parentTypeString(type) ?? '';
    return EasySeparatedColumn(
      separatorBuilder: (context, index) => const SizedBox(height: 20),
      children: [
        DropdownSearchFieldWidget<UserModel>(
          labelText: AppHelper.translate('parent_type_account', args: [typeToString]).toTitleCase(),
          hintText: AppHelper.translate('select_parent_type_account', args: [typeToString]).toSentenceCase(),
          selectedValue: type == ParentType.father ? userFormController.father.value : (type == ParentType.mother ? userFormController.mother.value : userFormController.guardian.value),
          asyncItems: (type) async => userFormController.getParent(type),
          itemAsString: (UserModel item) => item.name ?? '',
          onChanged: (item) {
            if (item != null) {
              userFormController.autoUpdateParentValue(parent: item, type: type);
            }
            if (type == ParentType.father) {
              userFormController.father.value = item;
            } else if (type == ParentType.mother) {
              userFormController.mother.value = item;
            } else {
              userFormController.guardian.value = item;
            }
          },
          compareFn: (i, s) => i.id == s.id,
        ),
        ...(userFormController.parentTextController[type] ?? {}).entries.map((MapEntry<String, TextEditingController> entry) {
          return FormBuilderTextField(
            name: '${typeToString}_${entry.key}',
            controller: userFormController.parentTextController[type]?[entry.key],
            decoration: AppDecoration.customInputDecoration(
              context,
              labelText: '$typeToString ${AppHelper.translate(entry.key)}'.toTitleCase(),
              hintText: '$typeToString ${AppHelper.translate(entry.key)}'.toTitleCase(),
            ),
            style: AppDecoration.inputTextStyle(context),
          );
        }),
        Divider(height: kSpacing * 3, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ],
    );
  }
}
