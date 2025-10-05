import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/whiteboard/image_content.dart';
import 'package:skulhub/models/activity/whiteboard/triangle.dart';
import 'package:skulhub/package/drawing_board/flutter_drawing_board.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/whiteboard_detail_controller.dart';

class WhiteboardDetailScreen extends StatefulWidget {
  final Activity activity;
  final String classroomId;
  final String programId;

  const WhiteboardDetailScreen({
    super.key,
    required this.activity,
    required this.classroomId,
    required this.programId,
  });

  @override
  State<WhiteboardDetailScreen> createState() => _WhiteboardDetailScreenState();
}

class _WhiteboardDetailScreenState extends State<WhiteboardDetailScreen> {
  late WhiteboardDetailController controller;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  List<String> _previousUserDrawingAccess = []; // To track previous state
  bool firstLoading = true;

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      WhiteboardDetailController(
        activity: widget.activity,
        classroomId: widget.classroomId,
        programId: widget.programId,
      ),
      tag: widget.activity.id,
    );

    // Listen to userDrawingAccess changes
    ever(controller.userDrawingAccess, (List<String> currentAccess) {
      final currentUserId = controller.user.value?.id;
      final hadAccessBefore = _previousUserDrawingAccess.contains(currentUserId);
      final hasAccessNow = currentAccess.contains(currentUserId);

      if (!firstLoading) {
        if (hadAccessBefore && !hasAccessNow) {
          AppSnackbar.warning(context, AppHelper.translate('drawing_access_revoked'));
        } else if (!hadAccessBefore && hasAccessNow) {
          AppSnackbar.success(context, AppHelper.translate('drawing_access_granted'));
        }
      }

      firstLoading = false;
      _previousUserDrawingAccess = List.from(currentAccess); // Update previous state
    });

    // Initialize previous state after first frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _previousUserDrawingAccess = List.from(controller.userDrawingAccess);
    });
  }

  @override
  void dispose() {
    Get.delete<WhiteboardDetailController>(tag: widget.activity.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.activity.id.isEmpty) {
      return const Scaffold(body: SizedBox.shrink());
    }

    return Scaffold(
      key: _scaffoldKey,
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        elevation: 0,
        leadingWidth: 100,
        leading: ValueListenableBuilder<DrawConfig>(
          valueListenable: controller.drawingController.drawConfig,
          builder: (context, config, child) {
            return Obx(
              () => Row(
                children: [
                  IconButton(
                    onPressed: () => AppRoutes.goBack(context: context),
                    icon: const Icon(Remix.close_line),
                  ),
                  IconButton(
                    onPressed: !controller.canDraw.value
                        ? null
                        : () {
                            showDialog(
                              context: context,
                              builder: (BuildContext context) {
                                return AlertDialog(
                                  backgroundColor: Colors.white,
                                  title: Text(AppHelper.translate('pick_a_color')),
                                  content: SingleChildScrollView(
                                    child: SizedBox(
                                      width: 500,
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Obx(
                                            () => Slider(
                                              value: controller.colorOpacity.value,
                                              onChanged: (double v) {
                                                controller.colorOpacity.value = v;
                                                controller.drawingController.setStyle(
                                                  color: controller.drawingController.drawConfig.value.color.withOpacity(v),
                                                );
                                              },
                                            ),
                                          ),
                                          Wrap(
                                            spacing: 8,
                                            runSpacing: 8,
                                            children: [
                                              GestureDetector(
                                                onTap: () {
                                                  controller.drawingController.setStyle(
                                                    color: Colors.black.withOpacity(controller.colorOpacity.value),
                                                  );
                                                  Navigator.of(context).pop();
                                                },
                                                child: Container(width: 40, height: 40, color: Colors.black),
                                              ),
                                              GestureDetector(
                                                onTap: () {
                                                  controller.drawingController.setStyle(
                                                    color: Colors.white.withOpacity(controller.colorOpacity.value),
                                                  );
                                                  Navigator.of(context).pop();
                                                },
                                                child: Container(width: 40, height: 40, color: Colors.white),
                                              ),
                                              ...[...Colors.primaries, ...Colors.accents].map((Color color) {
                                                return GestureDetector(
                                                  onTap: () {
                                                    controller.drawingController.setStyle(
                                                      color: color.withOpacity(controller.colorOpacity.value),
                                                    );
                                                    Navigator.of(context).pop();
                                                  },
                                                  child: Container(width: 40, height: 40, color: color),
                                                );
                                              }),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.of(context).pop(),
                                      child: Text(AppHelper.translate('cancel')),
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                    icon: const Icon(Remix.paint_fill),
                  ),
                ],
              ),
            );
          },
        ),
        actions: [
          Obx(
            () => Row(
              children: [
                IconButton(
                  onPressed: controller.currentSlideIndex.value == 0
                      ? null
                      : () {
                          controller.updateSlideIndex(controller.currentSlideIndex.value - 1);
                        },
                  icon: const Icon(Remix.arrow_left_s_line),
                ),
                Text('${controller.currentSlideIndex.value + 1}/${controller.slides.length}'),
                IconButton(
                  onPressed: controller.currentSlideIndex.value == controller.slides.length - 1
                      ? null
                      : () {
                          controller.updateSlideIndex(controller.currentSlideIndex.value + 1);
                        },
                  icon: const Icon(Remix.arrow_right_s_line),
                ),
              ],
            ),
          ),
          Obx(
            () => controller.user.value?.id == controller.adminUserId.value || controller.user.value?.role == 'admin'
                ? PopupMenuButton<String>(
                    icon: const Icon(
                      Remix.more_2_line,
                      size: 22,
                    ),
                    onSelected: (value) {
                      if (value == 'add') {
                        controller.addNewSlide();
                      } else if (value == 'delete') {
                        controller.deleteSlide(controller.currentSlideIndex.value);
                      } else if (value == 'clear') {
                        controller.drawingController.clear();
                        controller.saveToFirebase();
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem<String>(
                        value: 'add',
                        child: Text(AppHelper.translate('add_new_slide').toSentenceCase()),
                      ),
                      PopupMenuItem<String>(
                        value: 'delete',
                        child: Text(AppHelper.translate('delete_current_slide').toSentenceCase()),
                      ),
                      PopupMenuItem<String>(
                        value: 'clear',
                        child: Text(AppHelper.translate('clear_slide').toSentenceCase()),
                      ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
          IconButton(
            onPressed: () {
              SideSheet.right(
                body: (_) => _buildUserList(context),
                context: context,
                width: 300,
                sheetBorderRadius: 0,
                sheetColor: Theme.of(context).cardColor,
              );
            },
            icon: const Icon(Icons.people_alt_outlined, size: 22),
          ),
          SizedBox(width: kSpacing),
        ],
      ),
      body: Column(
        children: <Widget>[
          const SizedBox(height: 2),
          Expanded(
            child: Obx(
              () => Stack(
                children: [
                  DrawingBoard(
                    boardPanEnabled: true,
                    controller: controller.drawingController,
                    background: Container(width: 720, height: 720, color: Colors.white),
                    showDefaultActions: true,
                    showDefaultTools: true,
                    defaultToolsBuilder: (Type t, _) {
                      return DrawingBoard.defaultTools(t, controller.drawingController)
                        ..insert(
                          1,
                          DefToolItem(
                            icon: Icons.change_history_rounded,
                            isActive: t == Triangle,
                            onTap: () => controller.drawingController.setPaintContent(Triangle()),
                          ),
                        )
                        ..insert(
                          2,
                          DefToolItem(
                            icon: Icons.image_rounded,
                            isActive: t == ImageContent,
                            onTap: () => controller.pickCropAndUploadImage(context),
                          ),
                        );
                    },
                  ),
                  if (controller.firstLoading.value)
                    const LoadingAnimationWidget()
                  else if (!controller.presentationExists.value)
                    Center(
                      child: Text(
                        '${AppHelper.translate('presentation_does_not_exist')} ${controller.errorValue.value}',
                        style: const TextStyle(fontSize: 16),
                        textAlign: TextAlign.center,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserList(BuildContext context) {
    return Obx(() {
      // Create a sorted copy of accessedBy
      final sortedAccessedBy = List<Map<String, dynamic>>.from(controller.accessedBy);
      sortedAccessedBy.sort((a, b) {
        // Priority 1: Admin (adminUserId) first
        if (a['userId'] == controller.adminUserId) return -1;
        if (b['userId'] == controller.adminUserId) return 1;
        // Priority 2: Current user (userId) next
        if (a['userId'] == controller.user.value?.id) return -1;
        if (b['userId'] == controller.user.value?.id) return 1;
        // Priority 3: Sort remaining users by userId
        return a['userId'].compareTo(b['userId']);
      });

      return sortedAccessedBy.isEmpty
          ? Center(child: Text(AppHelper.translate('no_users_yet')))
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.people_alt_outlined, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          AppHelper.translate('users_list').toTitleCase(),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ],
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: sortedAccessedBy.length,
                        itemBuilder: (context, index) {
                          final user = sortedAccessedBy[index];
                          final lastAccessTime = DateTime.parse(user['timestamp']);
                          final isActive = user['isActive'] == true;
                          final hasDrawingAccess = controller.userDrawingAccess.contains(user['userId']);
                          final isAdmin = controller.user.value?.id == controller.adminUserId || controller.user.value?.role == 'admin';
                          return ListTile(
                            title: Text(
                              user['name'],
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Row(
                              children: [
                                if (user['userId'] == controller.adminUserId) ...[
                                  const Icon(Icons.security, size: 16, color: Colors.blue),
                                  const SizedBox(width: 5),
                                ] else if (hasDrawingAccess) ...[
                                  Icon(Icons.draw, size: 16, color: Theme.of(context).primaryColor),
                                  const SizedBox(width: 5),
                                ],
                                CircleAvatar(
                                  backgroundColor: isActive ? Colors.green : Colors.grey.shade400,
                                  radius: 4,
                                ),
                                const SizedBox(width: 5),
                                if (isActive) ...[
                                  Text(
                                    AppHelper.translate('active'),
                                    style: const TextStyle(color: Colors.green, fontSize: 10),
                                  ),
                                ] else ...[
                                  Text(
                                    lastAccessTime.toLocal().toString().split('.')[0],
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                ],
                              ],
                            ),
                            contentPadding: EdgeInsets.zero,
                            minVerticalPadding: 0,
                            visualDensity: const VisualDensity(vertical: -4),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (isAdmin && user['userId'] != controller.adminUserId)
                                  PopupMenuButton<String>(
                                    color: Theme.of(context).cardColor,
                                    surfaceTintColor: Theme.of(context).cardColor,
                                    icon: const Icon(
                                      Remix.more_2_line,
                                      size: 18,
                                    ),
                                    onSelected: (value) {
                                      if (value == 'grant') {
                                        controller.grantDrawingAccess(user['userId']);
                                      } else if (value == 'revoke') {
                                        controller.revokeDrawingAccess(user['userId']);
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      if (!hasDrawingAccess)
                                        PopupMenuItem<String>(
                                          value: 'grant',
                                          child: Text(AppHelper.translate('grant_drawing_access').toSentenceCase()),
                                        ),
                                      if (hasDrawingAccess)
                                        PopupMenuItem<String>(
                                          value: 'revoke',
                                          child: Text(AppHelper.translate('revoke_drawing_access').toSentenceCase()),
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
    });
  }
}
