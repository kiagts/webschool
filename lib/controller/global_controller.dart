import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:universal_platform/universal_platform.dart';

class GlobalController extends GetxController {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  final hideBottomNavbar = RxBool(false);

  @override
  void onInit() {
    super.onInit();
    checkForUpdate();
  }

  void toggleDrawer() {
    if (scaffoldKey.currentState != null) {
      if (scaffoldKey.currentState!.isDrawerOpen) {
        scaffoldKey.currentState!.closeDrawer();
      } else {
        scaffoldKey.currentState!.openDrawer();
      }
    }
  }

  Future<void> checkForUpdate() async {
    // 1. Check if the platform is Android
    if (UniversalPlatform.isAndroid) {
      try {
        // 2. Check for update availability
        final info = await InAppUpdate.checkForUpdate();

        // 3. If update is available, perform immediate update
        if (info.updateAvailability == UpdateAvailability.updateAvailable) {
          // 'performImmediateUpdate' blocks the UI until update is complete.
          // This effectively acts as an "auto update".
          await InAppUpdate.performImmediateUpdate();
        }
      } catch (e) {
        debugPrint("Failed to check for update: $e");
      }
    }
  }
}
