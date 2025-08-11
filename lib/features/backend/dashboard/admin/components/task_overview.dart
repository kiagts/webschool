import 'package:easy_sticky_header/easy_sticky_header.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/controller/theme_controller.dart';
import 'package:skulhub/shared_components/backend/task_card.dart';
import 'package:skulhub/utils/helpers/app_helpers.dart';
import 'package:staggered_grid_view/flutter_staggered_grid_view.dart';

class TaskOverview extends StatefulWidget {
  final Function(TaskType? task) onSelected;
  final Axis axis;
  final int crossAxisCount;
  final int crossAxisCellCount;

  const TaskOverview({
    super.key,
    required this.onSelected,
    this.axis = Axis.horizontal,
    this.crossAxisCount = 6,
    this.crossAxisCellCount = 2,
  });

  @override
  State<TaskOverview> createState() => _TaskOverviewState();
}

class _TaskOverviewState extends State<TaskOverview> {
  final Rx<TaskType?> task = Rxn(null);

  List<TaskCardData> getAllTask() {
    return [
      const TaskCardData(
        title: "Landing page UI Design",
        dueDay: 2,
        totalComments: 50,
        type: TaskType.todo,
        totalContributors: 30,
        profilContributors: [AssetImage(ImageRasterPath.avatar1), AssetImage(ImageRasterPath.avatar2), AssetImage(ImageRasterPath.avatar3), AssetImage(ImageRasterPath.avatar4)],
      ),
      const TaskCardData(
        title: "Landing page UI Design",
        dueDay: -1,
        totalComments: 50,
        totalContributors: 34,
        type: TaskType.inProgress,
        profilContributors: [AssetImage(ImageRasterPath.avatar5), AssetImage(ImageRasterPath.avatar6), AssetImage(ImageRasterPath.avatar7), AssetImage(ImageRasterPath.avatar8)],
      ),
      const TaskCardData(
        title: "Landing page UI Design",
        dueDay: 1,
        totalComments: 50,
        totalContributors: 34,
        type: TaskType.done,
        profilContributors: [AssetImage(ImageRasterPath.avatar5), AssetImage(ImageRasterPath.avatar3), AssetImage(ImageRasterPath.avatar4), AssetImage(ImageRasterPath.avatar2)],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        StickyContainerBuilder(
          index: 0,
          builder: (context, stickyAmount) {
            return Container(
              padding: const EdgeInsets.fromLTRB(kSpacing, kSpacing * 3, kSpacing, kSpacing),
              color: stickyAmount >= 1 ? Theme.of(context).canvasColor : Colors.transparent,
              child: Obx(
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
              ),
            );
          },
        ),
        StaggeredGridView.countBuilder(
          crossAxisCount: widget.crossAxisCount,
          itemCount: getAllTask().length,
          addAutomaticKeepAlives: false,
          padding: const EdgeInsets.symmetric(horizontal: kSpacing),
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemBuilder: (context, index) {
            return TaskCard(data: getAllTask()[index], onPressedMore: () {}, onPressedTask: () {}, onPressedContributors: () {}, onPressedComments: () {});
          },
          staggeredTileBuilder: (int index) => StaggeredTile.fit((index == 0) ? widget.crossAxisCount : widget.crossAxisCellCount),
        ),
      ],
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
              backgroundColor: themeController.isDark.value ? (selected ? Theme.of(context).cardColor : Theme.of(context).canvasColor) : (selected ? Theme.of(context).primaryColor : Theme.of(context).canvasColor), // Changed from primary to backgroundColor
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
