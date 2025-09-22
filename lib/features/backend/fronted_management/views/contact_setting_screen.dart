import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/image_field_widget.dart';
import 'package:skulhub/shared_components/backend/widget/imaget_picker_sheet.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/constans/app_constants.dart';

import '../controllers/contact_page_setting_controller.dart';

class ContactSettingScreen extends StatefulWidget {
  const ContactSettingScreen({super.key});

  @override
  State<ContactSettingScreen> createState() => _ContactSettingScreenState();
}

class _ContactSettingScreenState extends State<ContactSettingScreen> with AutomaticKeepAliveClientMixin {
  late ContactPageSettingController controller;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    controller = Get.put(ContactPageSettingController());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Get.delete<ContactPageSettingController>();
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) {
        return mobileBuilder();
      },
      desktopBuilder: (context, constraints) {
        return desktopBuilder();
      },
    );
  }

  Widget mobileBuilder() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(kSpacing),
      child: form(),
    );
  }

  Widget desktopBuilder() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(kSpacing * 2),
      child: form(),
    );
  }

  Widget form() => Obx(
    () => FormBuilder(
      key: controller.formKey,
      child: StaggeredGrid.count(
        crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
        crossAxisSpacing: kSpacing * 2,
        mainAxisSpacing: kSpacing * 2,
        children: [
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: _buildImageField(
              label: AppHelper.translate('header_image').toTitleCase(),
              urlController: controller.headerImageController,
              fileImage: controller.headerImage,
            ),
          ),
          StaggeredGridTile.fit(
            crossAxisCellCount: 2,
            child: Align(
              alignment: Alignment.topRight,
              child: DynamicButton(
                isLoading: controller.isSaving.value,
                onTap: () => controller.save(context: context),
                builder: (isHovered) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Remix.save_line, color: Colors.white),
                    SizedBox(width: 5),
                    Text(
                      AppHelper.translate('save').toTitleCase(),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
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
  );

  Widget _buildImageField({
    required String label,
    required TextEditingController urlController,
    required Rx<XFile?> fileImage,
  }) => Column(
    children: [
      Text(label, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: kSpacing * 2),
      Center(
        child: ImageFieldWidget(
          imageUrl: urlController.text,
          fileImage: fileImage.value,
          width: 100,
          height: 100,
          borderRadius: 5,
          onTap: () => AppModal.show(
            context: context,
            builder: (ctx) => ImagePickerSheet(
              cameraTap: () async {
                var getImage = await StorageService.getImage(source: ImageSource.camera, context: context, disableCrop: true);
                if (getImage != null) fileImage.value = getImage;
                Navigator.pop(ctx);
              },
              galleryTap: () async {
                var getImage = await StorageService.getImage(source: ImageSource.gallery, context: context, disableCrop: true);
                if (getImage != null) fileImage.value = getImage;
                Navigator.pop(ctx);
              },
            ),
            alignment: Alignment.bottomCenter,
          ),
        ),
      ),
    ],
  );
}
