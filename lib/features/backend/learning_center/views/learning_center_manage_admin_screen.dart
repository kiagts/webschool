import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/models/learning_center/learning_center_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/constans/app_constants.dart';

import '../controllers/learning_center_manage_admin_controller.dart';

class LearningCenterManageAdminScreen extends StatefulWidget {
  final LearningCenter learningCenter;
  const LearningCenterManageAdminScreen({super.key, required this.learningCenter});

  @override
  State<LearningCenterManageAdminScreen> createState() => _LearningCenterManageAdminScreenState();
}

class _LearningCenterManageAdminScreenState extends State<LearningCenterManageAdminScreen> {
  late LearningCenterManageAdminController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(LearningCenterManageAdminController(learningCenter: widget.learningCenter));
  }

  @override
  void dispose() {
    Get.delete<LearningCenterManageAdminController>();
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
                          child: controller.users.isEmpty
                              ? Center(
                                  child: Text(
                                    AppHelper.translate('no_users_found'),
                                    style: AppDecoration.inputTextStyle(context),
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
                                        title: Text(
                                          user['name'] ?? AppHelper.translate('unknown'),
                                          style: Theme.of(context).textTheme.bodySmall,
                                        ),
                                        subtitle: Text(
                                          user['email'] ?? AppHelper.translate('unknown'),
                                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                                          ),
                                        ),
                                        trailing: Switch(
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
                                  Icon(Remix.save_line, color: Colors.white),
                                  SizedBox(width: 5),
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
}
