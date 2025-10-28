import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/notification_controller.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/notification_helper.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final notificationController = Get.find<NotificationController>();
    final userId = Get.find<FirestoreReferences>().auth.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: Text('Notifications', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700)),
        centerTitle: true,
      ),
      body: Container(
        color: Theme.of(context).cardColor,
        margin: EdgeInsets.symmetric(horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
        child: Obx(() {
          final notifications = notificationController.notifications;
          if (notifications.isEmpty) {
            return Center(
              child: Text(
                'No notifications',
                style: TextStyle(fontSize: 16, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
            );
          }
          return ListView.builder(
            padding: EdgeInsets.symmetric(vertical: kSpacing),
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final notification = notifications[index];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.symmetric(horizontal: kSpacing),
                    tileColor: notification.readByIds.contains(userId) ? Colors.transparent : Theme.of(context).primaryColor.withOpacity(0.2),
                    title: Text(
                      notification.title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: notification.readByIds.contains(userId) ? FontWeight.normal : FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      notification.message,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 13),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onTap: () {
                      if (!notification.readByIds.contains(userId)) {
                        notificationController.markAsRead(notification.id);
                      }
                      NotificationHelper.navigateTo(context, notification);
                    },
                  ),
                  if (index + 1 < notifications.length) Divider(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1), height: 1),
                ],
              );
            },
          );
        }),
      ),
    );
  }
}
