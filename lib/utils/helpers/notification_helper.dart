import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/notification_item.dart';

class NotificationHelper {
  /// Navigates to the appropriate screen based on the notification's referenceType and extraData
  static void navigateTo(BuildContext context, NotificationItem notification) {
    switch (notification.referenceType) {
      case 'activity':
        final extraData = notification.extraData;
        final studyProgramId = extraData?['studyProgramId'] as String?;
        final classId = notification.classroomId;
        if (studyProgramId != null && notification.referenceId != null && classId != null) {
          context.push('${AppUrl.classroom}/$classId/study-program/$studyProgramId?activity=${notification.referenceId}');
        } else {
          debugPrint('Missing extraData fields for activity notification: $extraData');
        }
        break;
      default:
        debugPrint('Unhandled notification referenceType: ${notification.referenceType}');
        // Optionally navigate to a default screen or show a snackbar
        break;
    }
  }
}
