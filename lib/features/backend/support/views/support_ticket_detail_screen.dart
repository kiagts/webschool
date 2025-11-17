import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/support_ticket/support_ticket_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import '../controllers/support_ticket_detail_controller.dart';
import 'package:skulhub/models/user/user_model.dart';

class SupportTicketDetailScreen extends StatefulWidget {
  final SupportTicketModel ticket;
  const SupportTicketDetailScreen({super.key, required this.ticket});

  @override
  State<SupportTicketDetailScreen> createState() => _SupportTicketDetailScreenState();
}

class _SupportTicketDetailScreenState extends State<SupportTicketDetailScreen> {
  late SupportTicketDetailController controller;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    controller = Get.put(SupportTicketDetailController(ticket: widget.ticket));
    _setupScrollListener();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    Get.delete<SupportTicketDetailController>();
    super.dispose();
  }

  void _setupScrollListener() {
    _scrollController.addListener(() {
      if (_scrollController.offset >= _scrollController.position.maxScrollExtent - 50 && !_scrollController.position.outOfRange) {
        controller.fetchMoreMessages();
      }
    });

    controller.messages.listen((messages) {
      if (_scrollController.hasClients && !controller.firstLoad.value) {
        final isAtBottom = _scrollController.offset <= _scrollController.position.minScrollExtent + 50;
        if (isAtBottom) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _scrollController.animateTo(
              _scrollController.position.minScrollExtent,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOut,
            );
          });
        }
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.minScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = controller.userController.userData.value;
    final Color primaryColor = Theme.of(context).colorScheme.primary;
    final textStyle = Theme.of(context).textTheme.bodyMedium;

    final isAdmin = user?.role == 'admin' || user?.role == 'adminDepartment';

    return Obx(
      () => Scaffold(
        backgroundColor: Theme.of(context).cardColor,
        appBar: AppBar(
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: InkWell(
                hoverColor: Colors.transparent,
                splashColor: Colors.transparent,
                onTap: isAdmin ? () => _showStatusChangeDialog(context) : null,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(50),
                    color: controller.getStatusColor(controller.selectedStatus.value),
                  ),
                  child: Text(
                    controller.selectedStatus.value?.toTitleCase() ?? 'Open',
                    style: textStyle?.copyWith(color: Colors.white),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Theme(
              data: Theme.of(context).copyWith(
                dividerColor: Colors.transparent, // Remove border
                expansionTileTheme: const ExpansionTileThemeData(
                  shape: Border(), // No border when collapsed
                  collapsedShape: Border(), // No border when expanded
                ),
              ),
              child: ExpansionTile(
                backgroundColor: primaryColor,
                collapsedBackgroundColor: primaryColor,
                collapsedIconColor: Colors.white,
                iconColor: Colors.white,

                //tilePadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                title: Text(
                  widget.ticket.title.toTitleCase(),
                  style: textStyle?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: Colors.white,
                  ),
                ),

                childrenPadding: const EdgeInsets.only(left: kSpacing * 1.5, right: kSpacing, bottom: kSpacing),

                children: [
                  Align(
                    alignment: Alignment.topLeft,
                    child: Text(
                      widget.ticket.notice ?? '',
                      style: textStyle?.copyWith(fontSize: 13, color: Colors.white),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.all(10),
                itemCount: controller.messages.length,
                reverse: true,
                itemBuilder: (context, index) {
                  return Obx(
                    () {
                      final message = controller.messages[index];
                      final sender = controller.users[message.senderId] ?? UserModel(id: message.senderId, name: 'Unknown');
                      final isMe = message.senderId == user?.id;
                      return Align(
                        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 10),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration: BoxDecoration(
                            color: isMe ? Colors.teal : Theme.of(context).colorScheme.secondary,
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(12),
                              topRight: const Radius.circular(12),
                              bottomLeft: isMe ? const Radius.circular(12) : Radius.zero,
                              bottomRight: isMe ? Radius.zero : const Radius.circular(12),
                            ),
                            // boxShadow: [
                            //   BoxShadow(
                            //     color: Colors.grey.withOpacity(0.2),
                            //     blurRadius: 3,
                            //     offset: const Offset(0, 1),
                            //   ),
                            // ],
                          ),
                          child: Column(
                            crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${sender.name}',
                                style: textStyle?.copyWith(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.white),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                message.message,
                                style: textStyle?.copyWith(fontSize: 14, color: Colors.white),
                              ),
                              if (message.imageUrl != null) ...[
                                const SizedBox(height: 8),
                                SizedBox(
                                  height: 120,
                                  width: 120,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(5),
                                    child: PhotoViewerImage(
                                      placeholder: (p0, p1) {
                                        return LoadingAnimationWidget();
                                      },

                                      imageUrl: message.imageUrl ?? '',
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 4),
                              Text(
                                DateFormat('HH:mm').format(message.sentAt.toDate()),
                                style: textStyle?.copyWith(fontSize: 10, color: Colors.white),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  if (controller.fileImage.value != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          Image.network(controller.fileImage.value!.path, height: 50, width: 50, fit: BoxFit.cover),
                          const SizedBox(width: 10),
                          IconButton(
                            icon: const Icon(Remix.close_line),
                            onPressed: () => controller.fileImage.value = null,
                          ),
                        ],
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 50,
                          child: TextField(
                            controller: controller.messageController,
                            style: AppDecoration.inputTextStyle(context),
                            enabled: controller.selectedStatus.value != 'closed',
                            decoration: AppDecoration.customInputDecoration(
                              context,
                              borderRadius: 50,
                              hintText: AppHelper.translate('type_message').toTitleCase(),
                              prefixIcon: IconButton(
                                icon: const Icon(EvaIcons.imageOutline),
                                onPressed: controller.selectedStatus.value == 'closed'
                                    ? null
                                    : () async {
                                        final image = await StorageService.getImage(source: ImageSource.gallery, context: context);
                                        if (image != null) controller.fileImage.value = image;
                                      },
                              ),
                            ),
                            maxLines: null,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),

                      DynamicButton(
                        onTap: controller.selectedStatus.value == 'closed' ? null : () => controller.sendMessage(context),
                        minimumSize: Size(50, 50),
                        borderRadius: BorderRadius.circular(50),
                        builder: (isHovered) {
                          return Icon(EvaIcons.paperPlaneOutline, color: Colors.white);
                        },
                      ),
                      // IconButton(
                      //   icon: Icon(EvaIcons.paperPlaneOutline, color: primaryColor),
                      //   onPressed: controller.selectedStatus.value == 'closed' ? null : () => controller.sendMessage(context),
                      // ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showStatusChangeDialog(BuildContext context) {
    final textStyle = Theme.of(context).textTheme.bodyMedium;

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: Theme.of(context).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kBorderRadius)),
        title: Text(
          AppHelper.translate('change_status').toTitleCase(),
          style: textStyle?.copyWith(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: SupportTicketStatus.values.map((status) {
            final statusString = SupportTicketModel.supportTicketStatusString(status);
            return ListTile(
              title: Text(status.name.toTitleCase(), style: textStyle),
              contentPadding: EdgeInsets.zero,
              onTap: () async {
                await controller.updateStatus(statusString!, dialogContext);
                if (dialogContext.mounted) {
                  dialogContext.pop();
                }
              },
            );
          }).toList(),
        ),
        actions: [
          TextButton(
            onPressed: () => dialogContext.pop(),
            child: Text(
              AppHelper.translate('cancel').toTitleCase(),
              style: textStyle,
            ),
          ),
        ],
      ),
    );
  }
}
