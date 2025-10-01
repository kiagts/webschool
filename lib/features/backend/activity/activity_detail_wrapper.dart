import 'package:flutter/material.dart';

class ActivityDetailWrapper extends StatefulWidget {
  final String studyProgramId;
  final String classroomId;
  final String activityId;
  const ActivityDetailWrapper({
    super.key,
    required this.studyProgramId,
    required this.classroomId,
    required this.activityId,
  });

  @override
  State<ActivityDetailWrapper> createState() => _ActivityDetailWrapperState();
}

class _ActivityDetailWrapperState extends State<ActivityDetailWrapper> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: Center(child: Text(widget.activityId)),
    );
  }
}
