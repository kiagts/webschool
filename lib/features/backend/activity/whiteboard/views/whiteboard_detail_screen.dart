import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/whiteboard/image_content.dart';
import 'package:skulhub/models/activity/whiteboard/triangle.dart';
import 'package:skulhub/package/drawing_board/flutter_drawing_board.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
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
  List<String> _previousUserDrawingAccess = [];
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

    // ── Snackbar when drawing access changes ───────────────────────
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
      _previousUserDrawingAccess = List.from(currentAccess);
    });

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
                              builder: (BuildContext ctx) {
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
                                              _colorBox(Colors.black),
                                              _colorBox(Colors.white),
                                              ...[...Colors.primaries, ...Colors.accents].map((c) => _colorBox(c)),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.of(ctx).pop(),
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
          // ── Slide navigation (visible to EVERYONE) ─────────────────────
          Obx(() {
            final bool isAdmin = controller.isAdmin;
            return Row(
              children: [
                if (isAdmin)
                  IconButton(
                    onPressed: (controller.currentSlideIndex.value == 0 || (!isAdmin && !controller.presentationExists.value))
                        ? null
                        : () {
                            controller.updateSlideIndex(controller.currentSlideIndex.value - 1);
                          },
                    icon: const Icon(Remix.arrow_left_s_line),
                  ),

                Text('${controller.currentSlideIndex.value + 1}/${controller.whiteboard.value?.slides.length}'),

                if (isAdmin)
                  IconButton(
                    onPressed: (controller.currentSlideIndex.value == (controller.whiteboard.value?.slides ?? []).length - 1 || (!isAdmin && !controller.presentationExists.value))
                        ? null
                        : () {
                            controller.updateSlideIndex(controller.currentSlideIndex.value + 1);
                          },
                    icon: const Icon(Remix.arrow_right_s_line),
                  ),
              ],
            );
          }),

          // ── Admin menu (add / delete / clear) ───────────────────────
          Obx(
            () => controller.isAdmin
                ? PopupMenuButton<String>(
                    icon: const Icon(Remix.more_2_line, size: 22),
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

          // ── Users list side-sheet ─────────────────────────────────────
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
          const SizedBox(width: kSpacing),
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
                    // ← UPDATED: Show background image (fixed)
                    background: Obx(() {
                      final url = controller.currentBackgroundUrl.value;
                      return Container(
                        width: 500,
                        height: 500,
                        color: Colors.white,
                        child: url.isEmpty
                            ? SizedBox.shrink()
                            : ImageWidget(
                                imageUrl: url,
                                height: 500,
                                width: 500,
                              ),
                      );
                    }),
                    showDefaultActions: true,
                    showDefaultTools: true,
                    // ← UPDATED: Only draggable image tool (admin + regular users)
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
                            onTap: () => controller.addDraggableImage(context), // ← draggable
                          ),
                        );
                    },
                  ),

                  // ← NEW: Admin background buttons (top-right)
                  Obx(() {
                    final bool showBgButtons = controller.isAdmin && controller.whiteboard.value != null;
                    if (!showBgButtons) return const SizedBox.shrink();

                    final bool hasBg = (controller.whiteboard.value!.slides[controller.currentSlideIndex.value].backgroundUrl ?? '') != "";

                    return Positioned(
                      top: 12,
                      right: 12,
                      child: Column(
                        children: [
                          // Set background
                          FloatingActionButton.small(
                            heroTag: 'set_bg',
                            backgroundColor: Theme.of(context).primaryColor,
                            onPressed: () => controller.setSlideBackground(context),
                            child: const Icon(Icons.wallpaper, size: 20),
                          ),
                          const SizedBox(height: 8),
                          // Remove background (only if exists)
                          if (hasBg)
                            FloatingActionButton.small(
                              heroTag: 'remove_bg',
                              backgroundColor: Colors.red.shade400,
                              onPressed: controller.removeSlideBackground,
                              child: const Icon(Icons.close, size: 18),
                            ),
                        ],
                      ),
                    );
                  }),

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

  // ── Helper for color picker ───────────────────────────────────────
  Widget _colorBox(Color color) {
    return GestureDetector(
      onTap: () {
        controller.drawingController.setStyle(
          color: color.withOpacity(controller.colorOpacity.value),
        );
        Navigator.of(context).pop();
      },
      child: Container(width: 40, height: 40, color: color),
    );
  }

  // ── Users side-sheet (unchanged) ─────────────────────────────────────
  Widget _buildUserList(BuildContext context) {
    return Obx(() {
      final sortedAccessedBy = List<Map<String, dynamic>>.from(controller.accessedBy);
      sortedAccessedBy.sort((a, b) {
        if (a['userId'] == controller.adminUserId) return -1;
        if (b['userId'] == controller.adminUserId) return 1;
        if (a['userId'] == controller.user.value?.id) return -1;
        if (b['userId'] == controller.user.value?.id) return 1;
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
                          final isAdmin = controller.isAdmin;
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
                                    icon: const Icon(Remix.more_2_line, size: 18),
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
