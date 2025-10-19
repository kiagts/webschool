import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:easy_separator/easy_separator.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';

import '../controllers/user_account_controller.dart';

class UserAccountScreen extends StatefulWidget {
  const UserAccountScreen({super.key});

  @override
  State<UserAccountScreen> createState() => _UserAccountScreenState();
}

class _UserAccountScreenState extends State<UserAccountScreen> {
  late UserAccountController userFormController;

  @override
  void initState() {
    super.initState();
    userFormController = Get.put(UserAccountController());
  }

  @override
  void dispose() {
    super.dispose();
    Get.delete<UserAccountController>();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          leading: IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Remix.arrow_left_s_line)),
          title: Text(
            AppHelper.translate('user_account').toTitleCase(),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: FormBuilder(
          key: userFormController.formKey,
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
            child: EasySeparatedColumn(
              crossAxisAlignment: CrossAxisAlignment.start,
              separatorBuilder: (context, index) => const SizedBox(height: 20),
              children: [
                _buildImageField(),
                FormBuilderTextField(
                  name: 'name',
                  controller: userFormController.nameController,
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    labelText: '${AppHelper.translate('name').toTitleCase()}*',
                    hintText: AppHelper.translate('name').toTitleCase(),
                    prefixIcon: const Icon(Remix.user_line, color: Colors.grey),
                  ),
                  style: AppDecoration.inputTextStyle(context),
                  validator: FormBuilderValidators.compose([
                    FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                  ]),
                ),
                _gender(),
                _birthdateField(),
                FormBuilderTextField(
                  name: 'email',
                  enabled: false,
                  controller: userFormController.emailController,
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    labelText: '${AppHelper.translate('email').toTitleCase()}*',
                    hintText: AppHelper.translate('email').toTitleCase(),
                    prefixIcon: const Icon(Remix.mail_line, color: Colors.grey),
                  ),
                  style: AppDecoration.inputTextStyle(context),
                  validator: FormBuilderValidators.compose([
                    FormBuilderValidators.required(errorText: AppHelper.translate('required')),
                    FormBuilderValidators.email(errorText: AppHelper.translate('enter_valid_email_address').toSentenceCase()),
                  ]),
                ),
                FormBuilderTextField(
                  name: 'phone',
                  controller: userFormController.phoneController,
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    hintText: AppHelper.translate('phone').toTitleCase(),
                    prefixIcon: const Icon(Remix.phone_line, color: Colors.grey),
                  ),
                  style: AppDecoration.inputTextStyle(context),
                ),
                FormBuilderTextField(
                  name: 'address',
                  controller: userFormController.addressController,
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    hintText: AppHelper.translate('address').toTitleCase(),
                    prefixIcon: const Icon(Remix.map_pin_2_line, color: Colors.grey),
                  ),
                  style: AppDecoration.inputTextStyle(context),
                ),
                FormBuilderTextField(
                  name: 'description',
                  controller: userFormController.descriptionController,
                  decoration: AppDecoration.customInputDecoration(
                    context,
                    hintText: AppHelper.translate('description').toTitleCase(),
                  ),
                  style: AppDecoration.inputTextStyle(context),
                  maxLines: 5,
                ),
                Text(
                  '* ${AppHelper.translate('is_required')}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.bold, fontStyle: FontStyle.italic),
                ),
                DynamicButton(
                  onTap: () => userFormController.save(context: context),
                  builder: (isHovered) => Text(
                    AppHelper.translate('save').toTitleCase(),
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  backgroundColor: Theme.of(context).primaryColor,
                  hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                  padding: EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                  borderRadius: BorderRadius.circular(5),
                ),
              ],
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
            Navigator.pop(ctx);
            var getImage = await StorageService.getImage(source: ImageSource.camera, context: context);
            if (getImage == null) return;
            userFormController.fileImage.value = getImage;
          },
          galleryTap: () async {
            Navigator.pop(ctx);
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

  Widget _gender() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        AppHelper.translate('gender').toTitleCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
      ),
      Row(
        children: <Widget>[
          FormBuilderRadioGroup<String>(
            name: 'gender',
            initialValue: userFormController.gender.value,
            onChanged: (value) => userFormController.gender.value = value,
            decoration: InputDecoration(
              border: InputBorder.none,
              contentPadding: EdgeInsets.zero,
            ),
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
          ),
        ],
      ),
    ],
  );

  Widget buildChoice({required String label, Function(bool value)? onSelect, required bool selected}) => ChoiceChip(
    label: Text(
      label,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        fontSize: 13,
        color: selected ? Colors.white : Colors.grey,
      ),
    ),
    checkmarkColor: Colors.white,
    selected: selected,
    selectedColor: Theme.of(context).primaryColor,
    onSelected: onSelect,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10), side: BorderSide.none),
    backgroundColor: Colors.blueGrey.shade100,
    side: BorderSide.none,
    disabledColor: Colors.blueGrey.shade100,
  );

  Widget _birthdateField() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        AppHelper.translate('birthdate').toTitleCase(),
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
      ),
      const SizedBox(height: 5),
      GestureDetector(
        onTap: () async {
          var showDate = await showDatePicker(
            context: context,
            initialDate: userFormController.birthdate.value?.toDate() ?? DateTime.now(),
            firstDate: DateTime(1800),
            lastDate: DateTime.now(),
          );
          if (showDate == null) return;
          userFormController.birthdate.value = Timestamp.fromDate(showDate);
        },
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 15),
          decoration: BoxDecoration(color: Colors.blueGrey.shade50, borderRadius: BorderRadius.circular(10)),
          child: Row(
            children: [
              const Icon(Remix.calendar_line, color: Colors.grey),
              const SizedBox(width: 15),
              if (userFormController.birthdate.value == null) ...[
                Text(
                  AppHelper.translate('select_birthdate').toSentenceCase(),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.grey),
                ),
              ] else ...[
                Text(
                  AppHelper.dateFormat(timestamp: userFormController.birthdate.value, format: 'dd/MM/YYYY'),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                ),
              ],
            ],
          ),
        ),
      ),
    ],
  );
}
