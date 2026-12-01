import 'package:material_ui/material_ui.dart';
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

class _ContactSettingScreenState extends State<ContactSettingScreen> {
  late ContactPageSettingController controller;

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
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => _buildMobileLayout(),
      desktopBuilder: (context, constraints) => _buildDesktopLayout(),
    );
  }

  // --- MOBILE LAYOUT ---
  Widget _buildMobileLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Text(
          AppHelper.translate('contact_setting').toTitleCase(),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        backgroundColor: Theme.of(context).cardColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(kSpacing),
        physics: const BouncingScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            form(),
            const SafeArea(top: false, child: SizedBox(height: 40)),
          ],
        ),
      ),
    );
  }

  // --- DESKTOP LAYOUT ---
  Widget _buildDesktopLayout() {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        title: Text(
          AppHelper.translate('contact_setting').toTitleCase(),
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        foregroundColor: Theme.of(context).colorScheme.onSurface,
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(kSpacing, 0, kSpacing, kSpacing),
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 24, offset: const Offset(0, -4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppHelper.translate('contact_setting_overview').toTitleCase(),
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, fontSize: 20),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          AppHelper.translate('manage_contact_page_content').toSentenceCase(),
                          style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5), fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, thickness: 1, color: Theme.of(context).dividerColor.withOpacity(0.3)),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(24),
                      physics: const BouncingScrollPhysics(),
                      child: form(),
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

  Widget form() => Obx(
    () => StaggeredGrid.count(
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
            alignment: Alignment.centerRight,
            child: DynamicButton(
              isLoading: controller.isSaving.value,
              onTap: () => controller.save(context: context),
              builder: (isHovered) => Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Remix.save_line, color: Colors.white),
                  const SizedBox(width: 6),
                  Text(
                    AppHelper.translate('save').toTitleCase(),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
              backgroundColor: Theme.of(context).primaryColor,
              hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
              padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    ),
  );

  Widget _buildImageField({
    required String label,
    required TextEditingController urlController,
    required Rx<XFile?> fileImage,
  }) => Column(
    children: [
      Text(label, style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: kSpacing * 2),
      Center(
        child: ImageFieldWidget(
          imageUrl: urlController.text,
          fileImage: fileImage.value,
          width: 120,
          height: 120,
          borderRadius: 12,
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
