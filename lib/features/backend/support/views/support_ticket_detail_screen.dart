import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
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
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/storage_service.dart';

import '../controllers/support_ticket_detail_controller.dart';

import 'package:skulhub/models/user/user_model.dart';

class SupportTicketDetailScreen extends StatefulWidget {
  final String ticketId;
  const SupportTicketDetailScreen({super.key, required this.ticketId});

  @override
  State<SupportTicketDetailScreen> createState() => _SupportTicketDetailScreenState();
}

class _SupportTicketDetailScreenState extends State<SupportTicketDetailScreen> {
  late SupportTicketDetailController controller;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    controller = Get.put(SupportTicketDetailController(ticketId: widget.ticketId), tag: widget.ticketId);
    _setupScrollListener();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    Get.delete<SupportTicketDetailController>(tag: widget.ticketId);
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
  }

  @override
  Widget build(BuildContext context) {
    final user = controller.userController.userData.value;
    final theme = Theme.of(context);
    final primaryColor = theme.colorScheme.primary;
    final textStyle = theme.textTheme.bodySmall;
    final isMobile = ResponsiveBuilder.isMobile(context);
    final isAdmin = user?.role == 'admin' || user?.role == 'adminDepartment';

    Widget content = Obx(() {
      if (controller.isFetchingTicket.value) {
        return Scaffold(
          backgroundColor: theme.cardColor,
          body: const Center(child: LoadingAnimationWidget()),
        );
      }

      final activeTicket = controller.ticket.value;
      if (activeTicket == null) {
        return Scaffold(
          backgroundColor: theme.cardColor,
          body: Center(
            child: Text(
              AppHelper.translate('ticket_not_found').toSentenceCase(),
              style: textStyle?.copyWith(color: theme.disabledColor),
            ),
          ),
        );
      }

      return Scaffold(
        backgroundColor: isMobile ? theme.scaffoldBackgroundColor : Colors.transparent,
        appBar: AppBar(
          primary: isMobile,
          automaticallyImplyLeading: false,
          elevation: 0,
          toolbarHeight: 65,
          backgroundColor: theme.cardColor,
          titleSpacing: isMobile ? 8 : 24,
          shape: Border(
            bottom: BorderSide(color: theme.dividerColor.withOpacity(0.06), width: 1.5),
          ),
          leading: isMobile
              ? IconButton(
                  onPressed: () => context.pop(),
                  icon: const Icon(EvaIcons.arrowBackOutline),
                  splashRadius: 24,
                )
              : null,
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Remix.ticket_2_line, color: primaryColor, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      activeTicket.title.toTitleCase(),
                      style: textStyle?.copyWith(fontWeight: FontWeight.bold, fontSize: 15),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${activeTicket.userName} • ${activeTicket.userRole.toTitleCase()}',
                      style: TextStyle(fontSize: 11, color: theme.disabledColor, fontWeight: FontWeight.w500),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: InkWell(
                  onTap: isAdmin ? () => _showStatusBottomSheet(context) : null,
                  borderRadius: BorderRadius.circular(50),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(50),
                      color: controller.getStatusColor(controller.selectedStatus.value).withOpacity(0.12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          controller.selectedStatus.value?.toTitleCase() ?? 'Open',
                          style: textStyle?.copyWith(
                            color: controller.getStatusColor(controller.selectedStatus.value),
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        if (isAdmin) ...[
                          const SizedBox(width: 4),
                          Icon(
                            EvaIcons.arrowIosDownwardOutline,
                            size: 16,
                            color: controller.getStatusColor(controller.selectedStatus.value),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if ((activeTicket.notice ?? '').isNotEmpty)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.orange.withOpacity(0.2)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(EvaIcons.infoOutline, size: 18, color: Colors.orange),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        activeTicket.notice!,
                        style: textStyle?.copyWith(fontSize: 12, height: 1.4, color: theme.colorScheme.onSurface),
                      ),
                    ),
                  ],
                ),
              ),

            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                    itemCount: controller.messages.length,
                    reverse: true,
                    itemBuilder: (context, index) {
                      return Obx(() {
                        final message = controller.messages[index];
                        final sender = controller.users[message.senderId] ?? UserModel(id: message.senderId, name: 'Unknown');
                        final isMe = message.senderId == user?.id;

                        return Align(
                          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            // Hanya batas maksimal, biarkan IntrinsicWidth bekerja jika ukuran di bawah maxWidth
                            constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.75),
                            decoration: BoxDecoration(
                              color: isMe ? primaryColor : theme.scaffoldBackgroundColor,
                              border: isMe ? null : Border.all(color: theme.dividerColor.withOpacity(0.08)),
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(16),
                                topRight: const Radius.circular(16),
                                bottomLeft: isMe ? const Radius.circular(16) : const Radius.circular(4),
                                bottomRight: isMe ? const Radius.circular(4) : const Radius.circular(16),
                              ),
                            ),
                            child: IntrinsicWidth(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (!isMe) ...[
                                    Text(
                                      sender.name ?? '',
                                      style: textStyle?.copyWith(fontWeight: FontWeight.bold, fontSize: 11, color: primaryColor),
                                      textAlign: TextAlign.left,
                                    ),
                                    const SizedBox(height: 4),
                                  ],
                                  Text(
                                    message.message,
                                    style: textStyle?.copyWith(fontSize: 13, height: 1.4, color: isMe ? Colors.white : theme.colorScheme.onSurface),
                                    textAlign: TextAlign.left,
                                  ),
                                  if (message.imageUrl != null) ...[
                                    const SizedBox(height: 8),
                                    ConstrainedBox(
                                      constraints: const BoxConstraints(maxHeight: 150, maxWidth: 220),
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(8),
                                        child: PhotoViewerImage(
                                          placeholder: (p0, p1) => const LoadingAnimationWidget(),
                                          imageUrl: message.imageUrl ?? '',
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 6),
                                  // Tanggal tetap merapat ke kanan dan tidak memaksa gelembung melebar
                                  Text(
                                    DateFormat('HH:mm').format(message.sentAt.toDate()),
                                    style: textStyle?.copyWith(fontSize: 9, color: isMe ? Colors.white70 : theme.disabledColor),
                                    textAlign: TextAlign.right,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      });
                    },
                  );
                },
              ),
            ),
            Container(
              decoration: BoxDecoration(
                color: theme.cardColor,
                border: Border(top: BorderSide(color: theme.dividerColor.withOpacity(0.06), width: 1.5)),
              ),
              child: SafeArea(
                top: false,
                bottom: true,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Column(
                    children: [
                      if (controller.fileImage.value != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: theme.scaffoldBackgroundColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: theme.dividerColor.withOpacity(0.06)),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.network(controller.fileImage.value!.path, height: 45, width: 45, fit: BoxFit.cover),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  AppHelper.translate('image_attached').toTitleCase(),
                                  style: textStyle?.copyWith(fontSize: 12, fontWeight: FontWeight.w500),
                                ),
                              ),
                              IconButton(
                                icon: Icon(Remix.close_circle_fill, color: theme.disabledColor, size: 20),
                                onPressed: () => controller.fileImage.value = null,
                                splashRadius: 20,
                              ),
                            ],
                          ),
                        ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: TextField(
                              controller: controller.messageController,
                              style: AppDecoration.inputTextStyle(context),
                              enabled: controller.selectedStatus.value != 'closed',
                              textInputAction: TextInputAction.newline,
                              minLines: 1,
                              maxLines: 4,
                              decoration: AppDecoration.customInputDecoration(
                                context,
                                borderRadius: 24,
                                hintText: AppHelper.translate('type_message').toTitleCase(),
                                prefixIcon: IconButton(
                                  icon: const Icon(EvaIcons.imageOutline, size: 20),
                                  splashRadius: 20,
                                  onPressed: controller.selectedStatus.value == 'closed'
                                      ? null
                                      : () async {
                                          final image = await StorageService.getImage(source: ImageSource.gallery, context: context);
                                          if (image != null) controller.fileImage.value = image;
                                        },
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          DynamicButton(
                            onTap: controller.selectedStatus.value == 'closed' ? null : () => controller.sendMessage(context),
                            minimumSize: const Size(48, 48),
                            borderRadius: BorderRadius.circular(50),
                            builder: (isHovered) {
                              return const Icon(EvaIcons.paperPlaneOutline, color: Colors.white, size: 20);
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    });

    return MediaQuery.removePadding(
      context: context,
      removeTop: !isMobile,
      child: content,
    );
  }

  void _showStatusBottomSheet(BuildContext context) {
    final theme = Theme.of(context);

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (bottomSheetContext) {
        return Container(
          decoration: BoxDecoration(
            color: theme.cardColor,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    margin: const EdgeInsets.only(top: 12, bottom: 16),
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: theme.dividerColor.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          AppHelper.translate('change_status').toTitleCase(),
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: theme.colorScheme.onSurface),
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(bottomSheetContext),
                        icon: Icon(EvaIcons.close, size: 18, color: theme.disabledColor),
                        style: IconButton.styleFrom(backgroundColor: theme.scaffoldBackgroundColor),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: SupportTicketStatus.values.map((status) {
                      final statusString = SupportTicketModel.supportTicketStatusString(status);
                      final isSelected = controller.selectedStatus.value == statusString;

                      Color statusColor;
                      IconData statusIcon;

                      switch (statusString) {
                        case 'open':
                          statusColor = Colors.blue;
                          statusIcon = Remix.folder_open_line;
                          break;
                        case 'inProgress':
                          statusColor = Colors.orange;
                          statusIcon = Remix.time_line;
                          break;
                        case 'resolved':
                          statusColor = Colors.green;
                          statusIcon = Remix.check_double_line;
                          break;
                        case 'closed':
                          statusColor = Colors.red;
                          statusIcon = Remix.close_circle_line;
                          break;
                        default:
                          statusColor = Colors.grey;
                          statusIcon = Remix.ticket_line;
                      }

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: InkWell(
                          onTap: () async {
                            Navigator.pop(bottomSheetContext);
                            await controller.updateStatus(statusString!, context);
                          },
                          borderRadius: BorderRadius.circular(14),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isSelected ? statusColor.withOpacity(0.04) : theme.scaffoldBackgroundColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected ? statusColor.withOpacity(0.3) : theme.dividerColor.withOpacity(0.06),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 34,
                                  height: 34,
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: isSelected ? statusColor.withOpacity(0.12) : theme.cardColor,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(statusIcon, size: 18, color: isSelected ? statusColor : theme.disabledColor),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Text(
                                    AppHelper.translate(statusString ?? '').toTitleCase(),
                                    style: TextStyle(
                                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                                      fontSize: 13,
                                      color: isSelected ? statusColor : theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                                if (isSelected) Icon(EvaIcons.checkmarkCircle2, color: statusColor, size: 20) else Icon(EvaIcons.arrowIosForwardOutline, color: theme.disabledColor, size: 18),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
