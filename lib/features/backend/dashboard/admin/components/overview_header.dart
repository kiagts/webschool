import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/utils/helpers/task_helper.dart';

import '../../../../../constans/app_constants.dart';
import '../../../../../controller/theme_controller.dart';

class OverviewHeader extends StatefulWidget {
  const OverviewHeader({
    super.key,
    required this.onSelected,
    this.axis = Axis.horizontal, // Updated to use super.key for Flutter 3.x
  });

  final Function(TaskType? task) onSelected;
  final Axis axis;

  @override
  State<OverviewHeader> createState() => _OverviewHeaderState();
}

class _OverviewHeaderState extends State<OverviewHeader> {
  final Rx<TaskType?> task = Rxn(null);
  @override
  Widget build(BuildContext context) {
    print('overview');

    return Obx(
      () => (widget.axis == Axis.horizontal)
          ? Row(
              children: [
                const Text("Task Overview", style: TextStyle(fontWeight: FontWeight.w600)),
                const Spacer(),
                ..._listButton(
                  task: task.value,
                  context: context,
                  onSelected: (value) {
                    task.value = value;
                    widget.onSelected(value);
                  },
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text("Task Overview", style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  child: Row(
                    children: _listButton(
                      task: task.value,
                      context: context,
                      onSelected: (value) {
                        task.value = value;
                        widget.onSelected(value);
                      },
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  List<Widget> _listButton({
    required TaskType? task,
    required Function(TaskType? value) onSelected,
    required BuildContext context,
  }) {
    return [
      _button(
        selected: task == null,
        label: "All",
        onPressed: () {
          onSelected(null);
        },
        context: context,
      ),
      _button(
        selected: task == TaskType.todo,
        label: "To do",
        onPressed: () {
          onSelected(TaskType.todo);
        },
        context: context,
      ),
      _button(
        selected: task == TaskType.inProgress,
        label: "In progress",
        onPressed: () {
          onSelected(TaskType.inProgress);
        },
        context: context,
      ),
      _button(
        selected: task == TaskType.done,
        label: "Done",
        onPressed: () {
          onSelected(TaskType.done);
        },
        context: context,
      ),
    ];
  }

  Widget _button({
    required bool selected,
    required String label,
    required VoidCallback onPressed, // Changed to VoidCallback for type safety
    required BuildContext context,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: Obx(
        () {
          final themeController = Get.find<ThemeController>();
          return ElevatedButton(
            onPressed: onPressed,
            style: ElevatedButton.styleFrom(
              //backgroundColor: themeController.isDark.value ? (selected ? Theme.of(context).canvasColor : Theme.of(context).cardColor) : (selected ? Theme.of(context).primaryColor : Theme.of(context).canvasColor), // Changed from primary to backgroundColor
              foregroundColor: selected ? kFontColorPallets[0] : kFontColorPallets[2], // Changed from onPrimary to foregroundColor
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            child: Text(label),
          );
        },
      ),
    );
  }
}
