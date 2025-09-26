import 'package:flutter/material.dart';
import 'package:get/get.dart';

class ClassQuizConfigController extends GetxController {
  final String classId;
  final BuildContext context;
  final DateTime? initialStartTime;
  final DateTime? initialEndTime;

  final startTime = Rxn<DateTime>();
  final endTime = Rxn<DateTime>();

  ClassQuizConfigController({
    required this.classId,
    required this.context,
    this.initialStartTime,
    this.initialEndTime,
  });

  @override
  void onInit() {
    super.onInit();
    startTime.value = initialStartTime;
    endTime.value = initialEndTime;
  }
}
