import 'package:flutter/material.dart';
import 'package:get/get.dart';

class GlobalController extends GetxController {
  final scaffoldKey = GlobalKey<ScaffoldState>();
  final hideBottomNavbar = RxBool(false);

  void toggleDrawer() {
    if (scaffoldKey.currentState != null) {
      if (scaffoldKey.currentState!.isDrawerOpen) {
        scaffoldKey.currentState!.closeDrawer();
      } else {
        scaffoldKey.currentState!.openDrawer();
      }
    }
  }
}
