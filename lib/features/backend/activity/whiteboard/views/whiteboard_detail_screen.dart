import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/models/activity/whiteboard/image_content.dart';
import 'package:skulhub/models/activity/whiteboard/triangle.dart';
import 'package:skulhub/models/activity/whiteboard/whiteboard_model.dart';
import 'package:skulhub/package/drawing_board/flutter_drawing_board.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/backend/widget/side_sheet.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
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

    ever(controller.userDrawingAccess, (List<String> currentAccess) {
      final currentUserId = controller.user.value?.id;
      final hadAccessBefore = _previousUserDrawingAccess.contains(currentUserId);
      final hasAccessNow = currentAccess.contains(currentUserId);

      if (!firstLoading && mounted) {
        if (hadAccessBefore && !hasAccessNow) {
          AppSnackbar.warning(
            context,
            AppHelper.translate('drawing_access_revoked'),
          );
        } else if (!hadAccessBefore && hasAccessNow) {
          AppSnackbar.success(
            context,
            AppHelper.translate('drawing_access_granted'),
          );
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

  BoxDecoration _softDecoration(
    BuildContext context, {
    Color? color,
    double radius = 16,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return BoxDecoration(
      color: color ?? Theme.of(context).cardColor.withOpacity(0.95),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: isDark ? Colors.white.withOpacity(0.1) : Theme.of(context).dividerColor.withOpacity(0.12),
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(isDark ? 0.25 : 0.06),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.activity.id.isEmpty) {
      return const Scaffold(body: SizedBox.shrink());
    }

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      key: _scaffoldKey,
      resizeToAvoidBottomInset: false,
      backgroundColor: theme.scaffoldBackgroundColor,
      // No AppBar or Back Button — handled seamlessly by ActivityDetailWrapper
      body: Stack(
        children: <Widget>[
          // 1. MAIN CANVAS
          Positioned.fill(
            child: Obx(
              () => Stack(
                children: [
                  DrawingBoard(
                    boardPanEnabled: true,
                    controller: controller.drawingController,
                    background: Obx(() {
                      final url = controller.currentBackgroundUrl.value;
                      return Container(
                        width: 500,
                        height: 500,
                        color: Colors.white,
                        child: url.isEmpty
                            ? const SizedBox.shrink()
                            : ImageWidget(
                                imageUrl: url,
                                height: 500,
                                width: 500,
                              ),
                      );
                    }),
                    showDefaultActions: true,
                    showDefaultTools: true,
                    defaultToolsBuilder: (Type t, _) {
                      return DrawingBoard.defaultTools(
                          t,
                          controller.drawingController,
                        )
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
                            onTap: () => controller.addDraggableImage(context),
                          ),
                        );
                    },
                  ),
                  if (controller.firstLoading.value)
                    Container(
                      color: theme.scaffoldBackgroundColor,
                      child: const LoadingAnimationWidget(),
                    )
                  else if (!controller.presentationExists.value)
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(24),
                        decoration: _softDecoration(context),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Remix.error_warning_line,
                              size: 40,
                              color: theme.colorScheme.error,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              '${AppHelper.translate('presentation_does_not_exist')}\n${controller.errorValue.value}',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // 2. FLOATING CANVAS TOOLS HUD BAR (NO BACK BUTTON)
          Positioned(
            top: 10,
            left: 12,
            right: 12,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // LEFT: Color Picker
                Container(
                  decoration: _softDecoration(context),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: ValueListenableBuilder<DrawConfig>(
                    valueListenable: controller.drawingController.drawConfig,
                    builder: (context, config, child) {
                      return Obx(
                        () => IconButton(
                          onPressed: !controller.canDraw.value ? null : () => _showColorPickerDialog(context),
                          icon: Icon(
                            Remix.palette_line,
                            color: config.color == Colors.white && !isDark ? Colors.black : config.color,
                          ),
                          tooltip: AppHelper.translate('pick_a_color'),
                          iconSize: 18,
                          visualDensity: VisualDensity.compact,
                        ),
                      );
                    },
                  ),
                ),

                const Spacer(),

                // CENTER: Slide Navigation Pill
                Obx(() {
                  if (!controller.presentationExists.value) {
                    return const SizedBox.shrink();
                  }

                  return Container(
                    decoration: _softDecoration(context, radius: 30),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: (controller.isAdmin && controller.currentSlideIndex.value > 0)
                              ? () => controller.updateSlideIndex(
                                  controller.currentSlideIndex.value - 1,
                                )
                              : null,
                          icon: const Icon(Remix.arrow_left_s_line),
                          visualDensity: VisualDensity.compact,
                          iconSize: 18,
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            '${controller.currentSlideIndex.value + 1} / ${controller.whiteboard.value?.slides.length ?? 1}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: (controller.isAdmin && controller.currentSlideIndex.value < (controller.whiteboard.value?.slides.length ?? 1) - 1)
                              ? () => controller.updateSlideIndex(
                                  controller.currentSlideIndex.value + 1,
                                )
                              : null,
                          icon: const Icon(Remix.arrow_right_s_line),
                          visualDensity: VisualDensity.compact,
                          iconSize: 18,
                        ),
                      ],
                    ),
                  );
                }),

                const Spacer(),

                // RIGHT: Actions & Users
                Container(
                  decoration: _softDecoration(context),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Obx(() {
                        if (!controller.isAdmin) {
                          return const SizedBox.shrink();
                        }

                        return PopupMenuButton<String>(
                          icon: const Icon(Remix.more_2_fill, size: 18),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          color: theme.cardColor,
                          style: const ButtonStyle(
                            visualDensity: VisualDensity(vertical: -4),
                          ),
                          padding: const EdgeInsets.all(5),
                          surfaceTintColor: theme.cardColor,
                          onSelected: (value) {
                            switch (value) {
                              case 'add_slide':
                                controller.addNewSlide();
                                break;
                              case 'delete_slide':
                                controller.deleteSlide(
                                  controller.currentSlideIndex.value,
                                );
                                break;
                              case 'set_bg':
                                controller.setSlideBackground(context);
                                break;
                              case 'remove_bg':
                                controller.removeSlideBackground();
                                break;
                              case 'clear':
                                controller.drawingController.clear();
                                controller.writeDrawingToFirebase();
                                break;
                            }
                          },
                          itemBuilder: (context) {
                            final wb = controller.whiteboard.value;
                            final hasSlides = (wb?.slides.length ?? 0) > 1;
                            final index = controller.currentSlideIndex.value;
                            final hasBg = (index >= 0 && index < (wb?.slides.length ?? 0)) ? (wb!.slides[index].backgroundUrl?.isNotEmpty ?? false) : false;

                            return [
                              PopupMenuItem(
                                value: 'add_slide',
                                child: _buildPopupItem(
                                  Icons.add_to_photos_outlined,
                                  AppHelper.translate('new_slide'),
                                ),
                              ),
                              if (hasSlides)
                                PopupMenuItem(
                                  value: 'delete_slide',
                                  child: _buildPopupItem(
                                    Icons.delete_outline,
                                    AppHelper.translate('delete_slide'),
                                    isDestructive: true,
                                  ),
                                ),
                              PopupMenuItem(
                                value: 'set_bg',
                                child: _buildPopupItem(
                                  hasBg ? Icons.image : Icons.add_photo_alternate_outlined,
                                  hasBg
                                      ? AppHelper.translate(
                                          'replace_background',
                                        )
                                      : AppHelper.translate('add_background'),
                                ),
                              ),
                              if (hasBg)
                                PopupMenuItem(
                                  value: 'remove_bg',
                                  child: _buildPopupItem(
                                    Icons.layers_clear,
                                    AppHelper.translate('remove_background'),
                                    isDestructive: true,
                                  ),
                                ),
                              PopupMenuItem(
                                value: 'clear',
                                child: _buildPopupItem(
                                  Icons.cleaning_services_outlined,
                                  AppHelper.translate('clear_canvas'),
                                ),
                              ),
                            ];
                          },
                        );
                      }),
                      IconButton(
                        onPressed: () {
                          SideSheet.right(
                            body: (_) => _buildUserList(context),
                            context: context,
                            width: 320,
                            sheetBorderRadius: 0,
                            sheetColor: theme.cardColor,
                          );
                        },
                        icon: const Icon(Remix.group_line),
                        tooltip: AppHelper.translate('participants'),
                        iconSize: 18,
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 3. OVERLAY LOADING INDICATOR (For Image Uploads)
          Obx(() {
            return Positioned.fill(
              child: controller.isAddingImage.value
                  ? Container(
                      color: Colors.black.withOpacity(0.5),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const LoadingAnimationWidget(),
                            const SizedBox(height: 16),
                            Text(
                              AppHelper.translate('uploading_image'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildPopupItem(
    IconData icon,
    String text, {
    bool isDestructive = false,
  }) {
    return Row(
      children: [
        Icon(icon, size: 19, color: isDestructive ? AppTheme.red : null),
        const SizedBox(width: 12),
        Text(
          text,
          style: TextStyle(color: isDestructive ? AppTheme.red : null),
        ),
      ],
    );
  }

  void _showColorPickerDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          backgroundColor: Theme.of(context).cardColor,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: Text(
            AppHelper.translate('pick_a_color'),
            style: const TextStyle(fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Obx(
                  () => Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            AppHelper.translate('opacity'),
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),
                          Text(
                            "${(controller.colorOpacity.value * 100).toInt()}%",
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      SliderTheme(
                        data: SliderThemeData(
                          activeTrackColor: Theme.of(context).primaryColor,
                          thumbColor: Theme.of(context).primaryColor,
                          trackHeight: 4,
                        ),
                        child: Slider(
                          value: controller.colorOpacity.value,
                          onChanged: (double v) {
                            controller.colorOpacity.value = v;
                            controller.drawingController.setStyle(
                              color: controller.drawingController.drawConfig.value.color.withOpacity(v),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  alignment: WrapAlignment.center,
                  children: [
                    _colorCircle(Colors.black),
                    _colorCircle(Colors.white, border: true),
                    _colorCircle(Colors.red),
                    _colorCircle(Colors.orange),
                    _colorCircle(Colors.amber),
                    _colorCircle(Colors.green),
                    _colorCircle(Colors.cyan),
                    _colorCircle(Colors.blue),
                    _colorCircle(Colors.blueAccent),
                    _colorCircle(Colors.purple),
                  ],
                ),
              ],
            ),
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              style: TextButton.styleFrom(foregroundColor: Colors.grey),
              child: Text(AppHelper.translate('close').toUpperCase()),
            ),
          ],
        );
      },
    );
  }

  Widget _colorCircle(Color color, {bool border = false}) {
    return GestureDetector(
      onTap: () {
        controller.drawingController.setStyle(
          color: color.withOpacity(controller.colorOpacity.value),
        );
        Navigator.of(context).pop();
      },
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: border ? Border.all(color: Colors.grey.shade300) : null,
          boxShadow: [
            BoxShadow(
              color: color.withOpacity(0.4),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserList(BuildContext context) {
    return Obx(() {
      final rawList = List<UserAccess>.from(controller.accessedBy);
      rawList.sort((a, b) => b.timestamp.compareTo(a.timestamp));

      final uniqueUsersMap = <String, UserAccess>{};
      for (var user in rawList) {
        if (!uniqueUsersMap.containsKey(user.userId)) {
          uniqueUsersMap[user.userId] = user;
        }
      }

      final sortedAccessedBy = uniqueUsersMap.values.toList();

      sortedAccessedBy.sort((a, b) {
        if (a.userId == controller.adminUserId.value) return -1;
        if (b.userId == controller.adminUserId.value) return 1;
        if (a.userId == controller.user.value?.id) return -1;
        if (b.userId == controller.user.value?.id) return 1;
        return a.userId.compareTo(b.userId);
      });

      return Container(
        color: Theme.of(context).cardColor,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      AppHelper.translate('users_list').toUpperCase(),
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                        color: Theme.of(context).hintColor,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).dividerColor.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        "${sortedAccessedBy.length}",
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).textTheme.bodySmall?.color,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: Theme.of(context).dividerColor),
              Expanded(
                child: sortedAccessedBy.isEmpty
                    ? Center(
                        child: Text(
                          AppHelper.translate('no_users_yet'),
                          style: TextStyle(color: Theme.of(context).hintColor),
                        ),
                      )
                    : ListView.builder(
                        padding: EdgeInsets.zero,
                        itemCount: sortedAccessedBy.length,
                        itemBuilder: (context, index) {
                          return _buildUserTile(
                            context,
                            sortedAccessedBy[index],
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

  Widget _buildUserTile(BuildContext context, UserAccess user) {
    return Obx(() {
      final lastAccessTime = user.timestamp.toDate();
      final isActive = user.isActive;
      final isAdmin = controller.isAdmin;
      final isMe = user.userId == controller.user.value?.id;
      final isUserAdmin = user.userId == controller.adminUserId.value;
      final hasDrawingAccess = controller.userDrawingAccess.contains(user.userId);

      final theme = Theme.of(context);

      return ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        horizontalTitleGap: 12,
        leading: Stack(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: isUserAdmin ? AppTheme.primaryGradient.colors.first.withOpacity(0.1) : theme.dividerColor.withOpacity(0.3),
              child: Text(
                user.name.isNotEmpty ? user.name[0].toUpperCase() : '?',
                style: TextStyle(
                  color: isUserAdmin ? AppTheme.primaryGradient.colors.first : theme.textTheme.bodySmall?.color,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ),
            if (isActive)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: AppTheme.green,
                    shape: BoxShape.circle,
                    border: Border.all(color: theme.cardColor, width: 2),
                  ),
                ),
              ),
          ],
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                isMe ? "${user.name} (${AppHelper.translate('you')})" : user.name,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: isMe ? FontWeight.bold : FontWeight.normal,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isUserAdmin) ...[
              const SizedBox(width: 6),
              Tooltip(
                message: AppHelper.translate('admin_host'),
                triggerMode: TooltipTriggerMode.tap,
                child: const Icon(
                  Icons.verified,
                  size: 14,
                  color: AppTheme.blue,
                ),
              ),
            ],
          ],
        ),
        subtitle: hasDrawingAccess
            ? Row(
                children: [
                  Icon(Icons.edit, size: 10, color: theme.primaryColor),
                  const SizedBox(width: 4),
                  Text(
                    AppHelper.translate('can_draw'),
                    style: TextStyle(
                      fontSize: 10,
                      color: theme.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              )
            : Text(
                !isActive
                    ? AppHelper.translate(
                        'last_seen',
                        args: [_formatTime(lastAccessTime)],
                      )
                    : AppHelper.translate('online'),
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 10,
                  color: theme.hintColor,
                ),
              ),
        trailing: (isAdmin && !isUserAdmin)
            ? PopupMenuButton<String>(
                icon: Icon(Icons.more_horiz, size: 18, color: theme.hintColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                color: theme.cardColor,
                elevation: 4,
                onSelected: (value) {
                  if (value == 'grant') {
                    controller.grantDrawingAccess(user.userId);
                  } else if (value == 'revoke') {
                    controller.revokeDrawingAccess(user.userId);
                  }
                },
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: hasDrawingAccess ? 'revoke' : 'grant',
                    height: 32,
                    child: Row(
                      children: [
                        Icon(
                          hasDrawingAccess ? Icons.block : Icons.edit,
                          size: 16,
                          color: hasDrawingAccess ? AppTheme.red : AppTheme.green,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          hasDrawingAccess ? AppHelper.translate('revoke') : AppHelper.translate('allow_draw'),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ],
                    ),
                  ),
                ],
              )
            : null,
      );
    });
  }

  String _formatTime(DateTime dt) {
    return "${dt.hour}:${dt.minute.toString().padLeft(2, '0')}";
  }
}
