import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/constans/app_constants.dart';

import '../controllers/co_curriculum_manage_admin_controller.dart';

class CoCurriculumManageAdminScreen extends StatefulWidget {
  final CoCurriculumModel data;
  const CoCurriculumManageAdminScreen({super.key, required this.data});

  @override
  State<CoCurriculumManageAdminScreen> createState() => _CoCurriculumManageAdminScreenState();
}

class _CoCurriculumManageAdminScreenState extends State<CoCurriculumManageAdminScreen> {
  late CoCurriculumManageAdminController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(CoCurriculumManageAdminController(data: widget.data));
  }

  @override
  void dispose() {
    Get.delete<CoCurriculumManageAdminController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => Scaffold(
        appBar: AppBar(
          title: Text(
            AppHelper.translate('manage_admins').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
          ),
        ),
        body: controller.isLoading.value
            ? const LoadingAnimationWidget()
            : SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  vertical: kSpacing,
                  horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
                ),
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: kSpacing),
                  decoration: BoxDecoration(
                    color: Theme.of(context).cardColor,
                    borderRadius: BorderRadius.circular(kBorderRadius),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(kSpacing),
                    child: StaggeredGrid.count(
                      crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                      crossAxisSpacing: kSpacing,
                      mainAxisSpacing: kSpacing * 2,
                      children: [
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${widget.data.name} Supervisor',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                AppHelper.translate('assign_teachers_or_admins').toSentenceCase(),
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Divider(color: Theme.of(context).dividerColor.withOpacity(0.1)),
                            ],
                          ),
                        ),
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 2,
                          child: controller.users.isEmpty
                              ? Center(
                                  child: Padding(
                                    padding: const EdgeInsets.all(24.0),
                                    child: Text(
                                      AppHelper.translate('no_users_found'),
                                      style: AppDecoration.inputTextStyle(context),
                                    ),
                                  ),
                                )
                              : ListView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: controller.users.length,
                                  itemBuilder: (context, index) {
                                    final user = controller.users[index];
                                    return Obx(
                                      () => ListTile(
                                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                        leading: CircleAvatar(
                                          backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                                          backgroundImage: user['image'] != null && user['image'].toString().isNotEmpty ? NetworkImage(user['image']) : null,
                                          child: user['image'] == null || user['image'].toString().isEmpty
                                              ? Text(
                                                  AppHelper.getInitials(user['name'] ?? ''),
                                                  style: TextStyle(
                                                    color: Theme.of(context).primaryColor,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                )
                                              : null,
                                        ),
                                        title: Text(
                                          user['name'] ?? AppHelper.translate('unknown'),
                                          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                                        ),
                                        subtitle: Text(
                                          user['email'] ?? AppHelper.translate('unknown'),
                                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                                            fontSize: 12,
                                          ),
                                        ),
                                        trailing: Switch(
                                          activeColor: Theme.of(context).primaryColor,
                                          value: user['isAdmin'].value,
                                          onChanged: (value) => controller.toggleAdminStatus(user['id'], value),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                        StaggeredGridTile.fit(
                          crossAxisCellCount: 2,
                          child: Align(
                            alignment: Alignment.topRight,
                            child: DynamicButton(
                              isLoading: controller.isLoading.value,
                              onTap: controller.pendingChanges.isEmpty ? null : () => controller.saveChanges(context),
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
    );
  }
}
