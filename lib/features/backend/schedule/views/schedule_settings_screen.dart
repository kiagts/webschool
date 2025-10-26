import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/schedule/teacher_schedule_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/schedule_management_controller.dart';

class ScheduleSettingsScreen extends StatefulWidget {
  final ScheduleManagementController controller;
  const ScheduleSettingsScreen({super.key, required this.controller});

  @override
  State<ScheduleSettingsScreen> createState() => _ScheduleSettingsScreenState();
}

class _ScheduleSettingsScreenState extends State<ScheduleSettingsScreen> {
  late List<bool> isDaySelected;
  late List<int> slotCounts;
  late List<List<TimeRange>> timeRangesPerDay;
  late List<List<BreakConfig>> breaksPerDay;
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    isDaySelected = List.generate(widget.controller.days.length, (index) => widget.controller.dayConfigs[index].isActive);
    slotCounts = List.generate(widget.controller.days.length, (index) => widget.controller.dayConfigs[index].slots);
    timeRangesPerDay = List.generate(widget.controller.days.length, (index) => List.from(widget.controller.dayConfigs[index].timeRanges));

    breaksPerDay = List.generate(widget.controller.days.length, (index) => List.from(widget.controller.dayConfigs[index].breaks));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppHelper.translate('schedule_settings').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
        child: Container(
          padding: EdgeInsets.symmetric(vertical: kSpacing),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(kBorderRadius),
          ),
          child: Padding(
            padding: EdgeInsets.all(kSpacing),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...List.generate(widget.controller.days.length, (index) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Checkbox(
                            value: isDaySelected[index],
                            onChanged: (value) {
                              setState(() {
                                isDaySelected[index] = value ?? false;
                                if (!isDaySelected[index]) {
                                  slotCounts[index] = 0;
                                  timeRangesPerDay[index].clear();
                                  breaksPerDay[index].clear();
                                } else if (slotCounts[index] == 0) {
                                  slotCounts[index] = 10;
                                  timeRangesPerDay[index] = List.generate(
                                    slotCounts[index],
                                    (i) => TimeRange(
                                      startTime: TimeOfDay(hour: 7 + (i ~/ 2), minute: i % 2 == 0 ? 0 : 30),
                                      endTime: TimeOfDay(hour: 7 + ((i + 1) ~/ 2), minute: (i + 1) % 2 == 0 ? 0 : 30),
                                    ),
                                  );
                                }
                              });
                            },
                          ),
                          Text(widget.controller.days[index], style: Theme.of(context).textTheme.titleMedium),
                          const SizedBox(width: 16),
                          if (isDaySelected[index])
                            SizedBox(
                              width: 120,
                              child: TextField(
                                decoration: AppDecoration.customInputDecoration(
                                  context,
                                  hintText: AppHelper.translate('slots').toSentenceCase(),
                                  borderRadius: 8,
                                ),
                                style: AppDecoration.inputTextStyle(context),
                                keyboardType: TextInputType.number,
                                controller: TextEditingController(text: slotCounts[index].toString())..selection = TextSelection.collapsed(offset: slotCounts[index].toString().length),
                                textDirection: TextDirection.ltr,
                                onChanged: (value) {
                                  int? slots = int.tryParse(value);
                                  if (slots != null && slots > 0 && slots <= 20) {
                                    setState(() {
                                      slotCounts[index] = slots;
                                      while (timeRangesPerDay[index].length < slots) {
                                        final lastTime = timeRangesPerDay[index].isEmpty ? const TimeOfDay(hour: 7, minute: 0) : timeRangesPerDay[index].last.endTime;
                                        timeRangesPerDay[index].add(
                                          TimeRange(
                                            startTime: lastTime,
                                            endTime: TimeOfDay(
                                              hour: lastTime.hour + (lastTime.minute + 40) ~/ 60,
                                              minute: (lastTime.minute + 40) % 60,
                                            ),
                                          ),
                                        );
                                      }
                                      timeRangesPerDay[index] = timeRangesPerDay[index].take(slots).toList();
                                      breaksPerDay[index].removeWhere((b) => b.afterSlot >= slots);
                                    });
                                  }
                                },
                              ),
                            ),
                        ],
                      ),
                      if (isDaySelected[index]) ...[
                        Padding(
                          padding: const EdgeInsets.only(left: 16.0, top: 8.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ResponsiveBuilder.isDesktop(context)
                                  ? ConstrainedBox(
                                      constraints: const BoxConstraints(maxWidth: 500),
                                      child: _buildSlotsTable(context, index),
                                    )
                                  : _buildSlotsTable(context, index),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(left: 16.0, top: 8.0),
                          child: Column(
                            spacing: kSpacing,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ...breaksPerDay[index].map((breakConfig) {
                                final TextEditingController breakNameController = TextEditingController(text: breakConfig.name);
                                return Row(
                                  children: [
                                    Expanded(
                                      child: TextField(
                                        decoration: AppDecoration.customInputDecoration(
                                          context,
                                          hintText: AppHelper.translate('break_name').toSentenceCase(),
                                          borderRadius: 8,
                                        ),
                                        style: AppDecoration.inputTextStyle(context),
                                        controller: breakNameController,
                                        textDirection: TextDirection.ltr,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    DropdownButton<int>(
                                      value: breakConfig.afterSlot,
                                      items: List.generate(
                                        slotCounts[index],
                                        (i) => DropdownMenuItem<int>(
                                          value: i,
                                          child: Text(
                                            AppHelper.translate('after_slot_${i + 1}').toSentenceCase(),
                                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                                          ),
                                        ),
                                      ),
                                      onChanged: (value) {
                                        if (value != null && !breaksPerDay[index].any((b) => b.afterSlot == value && b != breakConfig)) {
                                          setState(() {
                                            breaksPerDay[index][breaksPerDay[index].indexOf(breakConfig)] = BreakConfig(
                                              afterSlot: value,
                                              name: breakNameController.text,
                                              color: breakConfig.color,
                                            );
                                          });
                                        }
                                      },
                                      underline: SizedBox(),
                                      padding: EdgeInsets.symmetric(horizontal: kSpacing),
                                    ),
                                    const SizedBox(width: 8),
                                    GestureDetector(
                                      onTap: () async {
                                        final newColor = await showDialog<Color>(
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            title: Text(AppHelper.translate('pick_a_color').toSentenceCase()),
                                            content: SingleChildScrollView(
                                              child: MaterialPicker(
                                                pickerColor: breakConfig.color,
                                                onColorChanged: (color) => Navigator.pop(context, color),
                                              ),
                                            ),
                                            actions: [
                                              DynamicButton(
                                                onTap: () => Navigator.pop(context),
                                                builder: (isHovered) => Text(
                                                  AppHelper.translate('cancel').toSentenceCase(),
                                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                                                ),
                                                minimumSize: const Size(80, 40),
                                                borderRadius: BorderRadius.circular(8),
                                                backgroundColor: Theme.of(context).canvasColor,
                                                hoverColor: Theme.of(context).canvasColor,
                                              ),
                                            ],
                                          ),
                                        );
                                        if (newColor != null) {
                                          setState(() {
                                            breaksPerDay[index][breaksPerDay[index].indexOf(breakConfig)] = BreakConfig(
                                              afterSlot: breakConfig.afterSlot,
                                              name: breakNameController.text,
                                              color: newColor,
                                            );
                                          });
                                        }
                                      },
                                      child: Container(
                                        width: 24,
                                        height: 24,
                                        color: breakConfig.color,
                                        margin: const EdgeInsets.symmetric(horizontal: 8),
                                      ),
                                    ),
                                    IconButton(
                                      onPressed: () {
                                        setState(() {
                                          breaksPerDay[index].remove(breakConfig);
                                        });
                                      },
                                      icon: Icon(EvaIcons.trashOutline),
                                    ),
                                  ],
                                );
                              }),
                              Padding(
                                padding: const EdgeInsets.only(top: 8.0),
                                child: DynamicButton(
                                  onTap: () {
                                    if (breaksPerDay[index].length < slotCounts[index]) {
                                      setState(() {
                                        int nextSlot = 0;
                                        while (breaksPerDay[index].any((b) => b.afterSlot == nextSlot)) {
                                          nextSlot++;
                                        }
                                        breaksPerDay[index].add(
                                          BreakConfig(
                                            afterSlot: nextSlot,
                                            name: AppHelper.translate('break_${breaksPerDay[index].length + 1}').toSentenceCase(),
                                            color: Colors.grey[400]!,
                                          ),
                                        );
                                      });
                                    }
                                  },
                                  builder: (isHovered) => Text(
                                    AppHelper.translate('add_break').toSentenceCase(),
                                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
                                  ),
                                  minimumSize: const Size(100, 40),
                                  borderRadius: BorderRadius.circular(8),
                                  backgroundColor: Colors.red,
                                  hoverColor: Colors.red,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  );
                }),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    DynamicButton(
                      onTap: () => AppRoutes.goBack(context: context),
                      builder: (isHovered) => Text(
                        AppHelper.translate('cancel').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13),
                      ),
                      minimumSize: const Size(100, 40),
                      borderRadius: BorderRadius.circular(8),
                      backgroundColor: Theme.of(context).canvasColor,
                      hoverColor: Theme.of(context).canvasColor,
                    ),
                    const SizedBox(width: 16),
                    DynamicButton(
                      onTap: () async {
                        setState(() {
                          isSaving = true;
                        });
                        try {
                          for (int i = 0; i < widget.controller.days.length; i++) {
                            widget.controller.dayConfigs[i].isActive = isDaySelected[i];
                            widget.controller.dayConfigs[i].slots = slotCounts[i];
                            widget.controller.dayConfigs[i].timeRanges = timeRangesPerDay[i];
                            widget.controller.dayConfigs[i].breaks = breaksPerDay[i];
                          }
                          await widget.controller.saveDayConfigsToFirestore();
                          await widget.controller.updateScheduleBasedOnDayConfigs();
                          AppRoutes.goBack(context: context);
                          AppSnackbar.success(context, AppHelper.translate('settings_updated').toSentenceCase());
                        } catch (e) {
                          AppSnackbar.error(context, AppHelper.translate('failed_to_save_settings').toSentenceCase() + ': $e');
                        } finally {
                          setState(() {
                            isSaving = false;
                          });
                        }
                      },
                      builder: (isHovered) => Text(
                        AppHelper.translate('save').toSentenceCase(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
                      ),
                      minimumSize: const Size(100, 40),
                      borderRadius: BorderRadius.circular(8),
                      isLoading: isSaving,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSlotsTable(BuildContext context, int index) {
    return Table(
      columnWidths: const {
        0: FractionColumnWidth(1 / 3),
        1: FractionColumnWidth(1 / 3),
        2: FractionColumnWidth(1 / 3),
      },
      border: TableBorder.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
      children: [
        TableRow(
          children: [
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text(
                AppHelper.translate('slot').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text(
                AppHelper.translate('start_time').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Text(
                AppHelper.translate('end_time').toSentenceCase(),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
        ...List.generate(slotCounts[index], (slotIndex) {
          return TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  '${AppHelper.translate('slot').toSentenceCase()} ${slotIndex + 1}',
                  style: Theme.of(context).textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: TextButton(
                  onPressed: () async {
                    final newStartTime = await showTimePicker(
                      context: context,
                      initialTime: timeRangesPerDay[index][slotIndex].startTime,
                    );
                    if (newStartTime != null) {
                      setState(() {
                        timeRangesPerDay[index][slotIndex] = TimeRange(
                          startTime: newStartTime,
                          endTime: timeRangesPerDay[index][slotIndex].endTime,
                        );
                      });
                    }
                  },
                  child: Text(
                    timeRangesPerDay[index][slotIndex].startTime.format(context),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      fontStyle: FontStyle.italic,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: TextButton(
                  onPressed: () async {
                    final newEndTime = await showTimePicker(
                      context: context,
                      initialTime: timeRangesPerDay[index][slotIndex].endTime,
                    );
                    if (newEndTime != null) {
                      setState(() {
                        timeRangesPerDay[index][slotIndex] = TimeRange(
                          startTime: timeRangesPerDay[index][slotIndex].startTime,
                          endTime: newEndTime,
                        );
                      });
                    }
                  },
                  child: Text(
                    timeRangesPerDay[index][slotIndex].endTime.format(context),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      fontStyle: FontStyle.italic,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ],
          );
        }),
      ],
    );
  }
}
