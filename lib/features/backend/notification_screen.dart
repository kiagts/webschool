import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/notification_controller.dart';
import 'package:skulhub/models/notification_item.dart'; // UPDATED IMPORT
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/helpers/notification_helper.dart';
import 'package:intl/intl.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final notificationController = Get.find<NotificationController>();
    final userId = Get.find<FirestoreReferences>().auth.currentUser?.uid;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? Theme.of(context).scaffoldBackgroundColor : const Color(0xFFF9FAFB),
      appBar: AppBar(
        title: Text(
          AppHelper.translate('notification').toTitleCase(),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        backgroundColor: Theme.of(context).appBarTheme.backgroundColor,
        // actions: [
        //   IconButton(
        //     icon: const Icon(EvaIcons.checkmarkCircle2Outline),
        //     tooltip: "Mark all as read",
        //     onPressed: () {
        //       // Optional: Add a method in your controller to mark all as read
        //       // notificationController.markAllAsRead();
        //     },
        //   ),
        //   const SizedBox(width: 8),
        // ],
      ),
      body: Obx(() {
        final notifications = notificationController.notifications;

        if (notifications.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).primaryColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(EvaIcons.bellOffOutline, size: 40, color: Theme.of(context).primaryColor),
                ),
                const SizedBox(height: 16),
                Text(
                  AppHelper.translate("no_notifications_yet"),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "We'll let you know when something arrives.",
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.grey,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: EdgeInsets.symmetric(
            vertical: kSpacing,
            horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
          ),
          itemCount: notifications.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final notification = notifications[index];
            final isRead = notification.readByIds.contains(userId);

            return _NotificationCard(
              notification: notification,
              isRead: isRead,
              isDark: isDark,
              onTap: () {
                if (!isRead) {
                  notificationController.markAsRead(notification.id);
                }
                NotificationHelper.navigateTo(context, notification);
              },
            );
          },
        );
      }),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final NotificationItem notification; // UPDATED TYPE
  final bool isRead;
  final bool isDark;
  final VoidCallback onTap;

  const _NotificationCard({
    required this.notification,
    required this.isRead,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Determine icon and color based on notification category (using 'category' field from NotificationItem)
    final category = notification.category.toLowerCase();
    IconData iconData = EvaIcons.bellOutline;
    Color typeColor = Theme.of(context).primaryColor;

    if (category.contains('alert') || category.contains('warning')) {
      iconData = EvaIcons.alertTriangleOutline;
      typeColor = Colors.orange;
    } else if (category.contains('success') || category.contains('approve') || category.contains('payment')) {
      iconData = EvaIcons.checkmarkCircle2Outline;
      typeColor = Colors.green;
    } else if (category.contains('reject') || category.contains('error')) {
      iconData = EvaIcons.closeCircleOutline;
      typeColor = Colors.red;
    }

    // Background color logic
    final bgColor = isDark ? (isRead ? Theme.of(context).cardColor : const Color(0xFF2C2C2C)) : (isRead ? Colors.white : Colors.blue.withOpacity(0.05));

    final borderColor = isDark ? Colors.white10 : Colors.grey.withOpacity(0.2);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isRead ? borderColor : typeColor.withOpacity(0.3),
            width: 1,
          ),
          boxShadow: isRead
              ? null
              : [
                  BoxShadow(
                    color: typeColor.withOpacity(0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Leading Icon
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isRead ? (isDark ? Colors.white10 : Colors.grey.shade100) : typeColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                iconData,
                color: isRead ? Colors.grey : typeColor,
                size: 20,
              ),
            ),
            const SizedBox(width: 16),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            fontWeight: isRead ? FontWeight.w600 : FontWeight.bold,
                            color: isRead ? null : (isDark ? Colors.white : Colors.black87),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (!isRead)
                        Container(
                          margin: const EdgeInsets.only(left: 8),
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: typeColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    notification.message,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: isDark ? Colors.white70 : Colors.black54,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),

                  // Timestamp
                  Text(
                    _formatDate(notification.createdAt),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.grey,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(dynamic date) {
    if (date == null) return '';
    DateTime dt;
    // Handle Firestore Timestamp or standard DateTime
    if (date.runtimeType.toString() == 'Timestamp') {
      dt = date.toDate();
    } else if (date is DateTime) {
      dt = date;
    } else {
      return '';
    }

    return DateFormat('MMM d, y • h:mm a').format(dt);
  }
}
