import 'package:get/Get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class SecurityService {
  static Future<bool> ensureAuthorizedAccess({
    required String classroomId,
    required String? authorId, // for teacher validation
  }) async {
    final InstitutionSettingController setting = Get.find();
    final FirestoreReferences firestoreRefs = Get.find<FirestoreReferences>();

    final currentUser = Get.find<UserController>().userData.value;
    final currentRole = currentUser?.role ?? '';
    final currentUserId = currentUser?.id ?? 'xxx';

    // ✅ Bypass all checks if admin
    if (currentRole == 'admin') {
      return true;
    }

    // Default to unauthorized
    bool isAuthorized = false;

    // ✅ Role-specific validation
    final Map<String, Future<bool> Function()> handlers = {
      'student': () async {
        final snapshot = await firestoreRefs.studentAdmissionRef.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety).where('classroom_id', isEqualTo: classroomId).where('user_id', isEqualTo: currentUserId).limit(1).get();
        return snapshot.docs.isNotEmpty;
      },
      'teacher': () async {
        // ✅ Allow only if teacher is the classroom or study program author
        return authorId == currentUserId;
      },
    };

    // ✅ Execute the handler for the current role
    final handler = handlers[currentRole];
    if (handler != null) {
      isAuthorized = await handler();
    }

    return isAuthorized;
  }
}
