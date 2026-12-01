import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';

import '../../../../../controller/theme_controller.dart';
import '../../../../../constans/app_constants.dart';

/// Generic model for filter options
class FilterOption<T> {
  final T? value;
  final String label;

  FilterOption({required this.label, this.value});
}

class HorizontalFilterMenu<T> extends StatefulWidget {
  const HorizontalFilterMenu({
    super.key,
    required this.options,
    required this.onSelected,
    this.initialValue,
    this.title,
    this.scrollable = true,
    this.axis = Axis.horizontal,
  });

  final List<FilterOption<T>> options;
  final ValueChanged<T?> onSelected; // Notifies when selection changes
  final T? initialValue;
  final String? title;
  final bool scrollable;
  final Axis axis;

  @override
  State<HorizontalFilterMenu<T>> createState() => _HorizontalFilterMenuState<T>();
}

class _HorizontalFilterMenuState<T> extends State<HorizontalFilterMenu<T>> {
  late Rx<T?> selected;

  @override
  void initState() {
    super.initState();
    selected = Rx<T?>(widget.initialValue);
  }

  @override
  Widget build(BuildContext context) {
    final themeController = Get.find<ThemeController>();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,

      children: [
        if (widget.title != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(widget.title!, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        Obx(() {
          final buttons = Row(
            children: widget.options.map((option) {
              final bool isSelected = selected.value == option.value;
              return Container(
                color: Colors.orange,
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 3),

                child: ElevatedButton(
                  onPressed: () {
                    if (selected.value != option.value) {
                      selected.value = option.value;
                      widget.onSelected(option.value); // Notify parent
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: themeController.isDark.value ? (isSelected ? Theme.of(context).cardColor : Theme.of(context).canvasColor) : (isSelected ? Theme.of(context).primaryColor : Theme.of(context).canvasColor), // Changed from primary to backgroundColor
                    foregroundColor: isSelected ? kFontColorPallets[0] : kFontColorPallets[2], // Changed from onPrimary to foregroundColor
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(10, 30),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                  ),
                  child: Text(option.label),
                ),
              );
            }).toList(),
          );

          return widget.scrollable
              ? SingleChildScrollView(
                  scrollDirection: widget.axis,
                  padding: EdgeInsets.zero,
                  physics: const BouncingScrollPhysics(),
                  child: buttons,
                )
              : buttons;
        }),
      ],
    );
  }
}
