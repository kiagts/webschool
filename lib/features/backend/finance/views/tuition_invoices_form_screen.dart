// screens/finance/tuition_invoices_form_screen.dart

import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import '../controllers/tuition_invoices_form_controller.dart';

class TuitionInvoicesFormScreen extends StatefulWidget {
  final InstitutionInvoiceModel? invoiceData;
  const TuitionInvoicesFormScreen({super.key, this.invoiceData});

  @override
  State<TuitionInvoicesFormScreen> createState() => _TuitionInvoicesFormScreenState();
}

class _TuitionInvoicesFormScreenState extends State<TuitionInvoicesFormScreen> {
  late TuitionInvoicesFormController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.put(TuitionInvoicesFormController(invoiceData: widget.invoiceData));
  }

  @override
  void dispose() {
    Get.delete<TuitionInvoicesFormController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(
      () {
        if (controller.isLoading.value) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(
              widget.invoiceData == null ? AppHelper.translate('create_invoice').toTitleCase() : AppHelper.translate('edit_invoice').toTitleCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
          body: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              vertical: kSpacing,
              horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
            ),
            child: Container(
              padding: const EdgeInsets.symmetric(vertical: kSpacing),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(kBorderRadius),
              ),
              child: Padding(
                padding: const EdgeInsets.all(kSpacing),
                child: FormBuilder(
                  key: controller.formKey,
                  child: StaggeredGrid.count(
                    crossAxisCount: ResponsiveBuilder.isDesktop(context) ? 2 : 1,
                    crossAxisSpacing: kSpacing,
                    mainAxisSpacing: kSpacing * 2,
                    children: [
                      // --- Title ---
                      StaggeredGridTile.fit(
                        crossAxisCellCount: ResponsiveBuilder.isDesktop(context) ? 1 : 1,
                        child: _buildTextField(
                          context,
                          name: 'title',
                          label: AppHelper.translate('invoice_title').toTitleCase(),
                          initialValue: controller.title.value,
                          onChanged: (v) => controller.title.value = v ?? '',
                          validator: FormBuilderValidators.required(),
                          icon: Remix.file_list_3_line,
                        ),
                      ),

                      // --- Amount & Currency ---
                      StaggeredGridTile.fit(
                        crossAxisCellCount: ResponsiveBuilder.isDesktop(context) ? 1 : 1,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: _buildTextField(
                                context,
                                name: 'amount',
                                label: AppHelper.translate('amount').toTitleCase(),
                                initialValue: controller.amount.value == 0.0 ? '' : controller.amount.value.toString(),
                                onChanged: (v) {
                                  controller.amount.value = double.tryParse(v ?? '0.0') ?? 0.0;
                                },
                                keyboardType: TextInputType.number,
                                validator: FormBuilderValidators.compose([
                                  FormBuilderValidators.required(),
                                  FormBuilderValidators.numeric(),
                                  FormBuilderValidators.min(0.01),
                                ]),
                                icon: Remix.money_cny_box_line,
                              ),
                            ),
                            const SizedBox(width: kSpacing / 2),
                            Expanded(
                              flex: 1,
                              child: _buildCurrencyField(context, controller),
                            ),
                          ],
                        ),
                      ),

                      // --- Issued Date ---
                      StaggeredGridTile.fit(
                        crossAxisCellCount: ResponsiveBuilder.isDesktop(context) ? 1 : 1,
                        child: _buildIssuedDateField(context, controller),
                      ),

                      // --- Due Date ---
                      StaggeredGridTile.fit(
                        crossAxisCellCount: ResponsiveBuilder.isDesktop(context) ? 1 : 1,
                        child: _buildDueDateField(context, controller),
                      ),

                      // --- Running Year ---
                      StaggeredGridTile.fit(
                        crossAxisCellCount: ResponsiveBuilder.isDesktop(context) ? 1 : 1,
                        child: _buildRunningYearField(),
                      ),

                      // --- Publication Status ---
                      StaggeredGridTile.fit(
                        crossAxisCellCount: ResponsiveBuilder.isDesktop(context) ? 1 : 1,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 8.0),
                          child: _buildPublishedToggle(context, controller),
                        ),
                      ),

                      // --- Description (Full width) ---
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 2,
                        child: _buildTextField(
                          context,
                          name: 'description',
                          label: AppHelper.translate('description').toTitleCase(),
                          initialValue: controller.description.value,
                          onChanged: (v) => controller.description.value = v ?? '',
                          maxLines: 3,
                          icon: Remix.article_line,
                          validator: null,
                        ),
                      ),

                      // --- Target Type Selection (Full width) ---
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 2,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppHelper.translate('target_students').toTitleCase(),
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            const SizedBox(height: kSpacing / 2),
                            _buildTargetTypeRadio(context, controller), // UPDATED CALL
                          ],
                        ),
                      ),

                      // --- Conditional Targets (Full width) ---
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 2,
                        child: Obx(() => _buildConditionalTargets(context, controller)),
                      ),

                      // --- Required Text & Button ---
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 2,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            '* ${AppHelper.translate('is_required')}',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ),
                      ),
                      StaggeredGridTile.fit(
                        crossAxisCellCount: 2,
                        child: Align(
                          alignment: Alignment.topRight,
                          child: DynamicButton(
                            isLoading: controller.isSaving.value,
                            onTap: controller.isSaving.value ? null : () => controller.submit(context),
                            builder: (isHovered) => Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Remix.save_line, color: Colors.white),
                                const SizedBox(width: 5),
                                Text(
                                  widget.invoiceData == null ? AppHelper.translate('create_invoice').toTitleCase() : AppHelper.translate('save_changes').toTitleCase(),
                                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                            backgroundColor: Theme.of(context).primaryColor,
                            hoverColor: Theme.of(context).primaryColor.withOpacity(0.8),
                            padding: const EdgeInsets.symmetric(horizontal: kSpacing, vertical: 18),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // --- Helper Widgets ---

  Widget _buildTextField(
    BuildContext context, {
    required String name,
    required String label,
    String? initialValue,
    required Function(String?) onChanged,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    FormFieldValidator<String>? validator,
    IconData? icon,
  }) {
    return FormBuilderTextField(
      name: name,
      initialValue: initialValue,
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: validator != null ? '$label*' : label,
        prefixIcon: icon != null ? Icon(icon, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)) : null,
      ),
      style: AppDecoration.inputTextStyle(context),
      keyboardType: keyboardType,
      maxLines: maxLines,
      onChanged: onChanged,
      validator: validator,
    );
  }

  Widget _buildCurrencyField(BuildContext context, TuitionInvoicesFormController controller) {
    return FormBuilderDropdown<String>(
      name: 'currency',
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: '${AppHelper.translate('currency').toTitleCase()}*',
      ),
      initialValue: controller.currency.value,
      items: ['IDR', 'USD']
          .map(
            (c) => DropdownMenuItem(
              value: c,
              child: Text(c, style: AppDecoration.inputTextStyle(context)),
            ),
          )
          .toList(),
      onChanged: (v) => controller.currency.value = v ?? 'IDR',
      validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
    );
  }

  Widget _buildRunningYearField() => Obx(
    () => FormBuilderDropdown<String>(
      name: 'running_year',
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: '${AppHelper.translate('running_year').toTitleCase()}*',
        hintText: AppHelper.translate('select_running_year').toSentenceCase(),
        prefixIcon: Icon(Remix.calendar_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ),
      items: controller.runningYears.map((year) {
        return DropdownMenuItem<String>(
          value: year,
          child: Text(year, style: AppDecoration.inputTextStyle(context)),
        );
      }).toList(),
      initialValue: controller.selectedRunningYear.value,
      onChanged: (value) {
        controller.selectedRunningYear.value = value;
      },
      validator: FormBuilderValidators.required(errorText: AppHelper.translate('required')),
    ),
  );

  Widget _buildIssuedDateField(BuildContext context, TuitionInvoicesFormController controller) {
    return FormBuilderDateTimePicker(
      name: 'issued_at',
      inputType: InputType.date,
      format: DateFormat('dd MMM yyyy'),
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: '${AppHelper.translate('issued_date').toTitleCase()}*',
        prefixIcon: Icon(Remix.calendar_event_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ),
      initialValue: controller.issuedAt.value,
      style: AppDecoration.inputTextStyle(context),
      onChanged: (v) => controller.issuedAt.value = v ?? DateTime.now(),
      validator: FormBuilderValidators.required(),
    );
  }

  Widget _buildDueDateField(BuildContext context, TuitionInvoicesFormController controller) {
    return FormBuilderDateTimePicker(
      name: 'due_date',
      inputType: InputType.date,
      format: DateFormat('dd MMM yyyy'),
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: AppHelper.translate('due_date').toTitleCase(),
        prefixIcon: Icon(Remix.calendar_check_line, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
      ),
      initialValue: controller.dueDate.value,
      style: AppDecoration.inputTextStyle(context),
      onChanged: (v) => controller.dueDate.value = v,
    );
  }

  Widget _buildPublishedToggle(BuildContext context, TuitionInvoicesFormController controller) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(AppHelper.translate('publish_status').toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
        Obx(
          () => Switch(
            value: controller.isPublished.value,
            onChanged: (v) => controller.isPublished.value = v,
            thumbIcon: MaterialStateProperty.resolveWith<Icon?>((Set<MaterialState> states) {
              if (states.contains(MaterialState.selected)) {
                return const Icon(Remix.check_line, color: Colors.white);
              }
              return const Icon(Remix.draft_line, color: Colors.white);
            }),
          ),
        ),
        Text(
          controller.isPublished.value ? AppHelper.translate('published').toTitleCase() : AppHelper.translate('unpublished_draft').toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: controller.isPublished.value ? Colors.green : Colors.orange,
          ),
        ),
      ],
    );
  }

  // UPDATED: Using standard Flutter ChoiceChip instead of FormBuilderChoiceChip
  Widget _buildTargetTypeRadio(BuildContext context, TuitionInvoicesFormController controller) {
    return Obx(
      () => Wrap(
        spacing: 8.0,
        runSpacing: 4.0,
        alignment: WrapAlignment.start,
        children: InvoiceTargetType.values.map((type) {
          final isSelected = controller.targetType.value == type;

          return ChoiceChip(
            label: Text(
              type.name.toTitleCase(),
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                // Change text color based on selection status
                color: isSelected ? Colors.white : Theme.of(context).colorScheme.onSurface,
              ),
            ),
            selected: isSelected,
            selectedColor: Theme.of(context).primaryColor,

            // Set background color when not selected (e.g., card color or a light variant)
            backgroundColor: Theme.of(context).cardColor,

            // Customize shape for better visual feedback
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
              side: BorderSide(
                color: isSelected ? Theme.of(context).primaryColor : Theme.of(context).colorScheme.onSurface.withOpacity(0.2),
              ),
            ),

            onSelected: (selected) {
              if (selected) {
                // ESSENTIAL: Update the Rx variable directly
                controller.targetType.value = type;
                // Clear other selections when target type changes
                controller.selectedStudents.clear();
                controller.selectedClassrooms.clear();
              }
            },
          );
        }).toList(),
      ),
    );
  }

  // NEW HELPER: For direct multi-select using DropdownSearch.multiSelection (No FormBuilderField wrapper)
  Widget _buildDropdownSearchMulti<T extends Object>({
    required BuildContext context,
    required String label,
    required String hintText,
    required RxList<T> selectedList,
    required List<T> itemList,
    required String Function(T) itemAsString,
    required bool Function(T, T) compareFn,
  }) {
    final dropDownDecoration = AppDecoration.customInputDecoration(
      context,
      labelText: '$label*', // Indicate required status
      hintText: hintText,
    );

    return DropdownSearch<T>.multiSelection(
      items: (filter, loadProps) => itemList,

      // Use the RxList content for selectedItems (wrapped in Obx in _buildConditionalTargets)
      selectedItems: selectedList.toList(),

      onChanged: (value) {
        // ESSENTIAL: Update the controller's RxList state directly.
        selectedList.assignAll(value ?? []);
      },

      itemAsString: itemAsString,
      compareFn: compareFn,

      decoratorProps: DropDownDecoratorProps(
        decoration: dropDownDecoration,
      ),

      popupProps: PopupPropsMultiSelection.menu(
        showSearchBox: true,
        menuProps: const MenuProps(backgroundColor: Colors.transparent, elevation: 0, margin: EdgeInsets.only(top: 16)),
        containerBuilder: (context, popupWidget) => Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            shape: BoxShape.rectangle,
            border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
            borderRadius: BorderRadius.circular(8),
          ),
          child: popupWidget,
        ),
        searchFieldProps: TextFieldProps(
          decoration: AppDecoration.customInputDecoration(
            context,
            hintText: AppHelper.translate('search_here').toSentenceCase(),
          ),
        ),
        showSelectedItems: true,
        loadingBuilder: (context, searchEntry) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(8.0),
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        },
        itemBuilder: (context, item, isDisabled, isSelected) {
          return ListTile(
            title: Text(itemAsString(item), maxLines: 1, overflow: TextOverflow.ellipsis),
            trailing: isSelected ? const Icon(Icons.check) : const SizedBox.shrink(),
          );
        },
      ),

      dropdownBuilder: (context, selectedItems) {
        if (selectedItems.isEmpty) {
          return Text(hintText, style: AppDecoration.inputTextStyle(context)?.copyWith(color: Theme.of(context).hintColor));
        }
        return Wrap(
          spacing: 8.0,
          runSpacing: 4.0,
          children: selectedItems.map((item) => Chip(label: Text(itemAsString(item)))).toList(),
        );
      },
    );
  }

  Widget _buildConditionalTargets(BuildContext context, TuitionInvoicesFormController controller) {
    final type = controller.targetType.value;

    if (type == InvoiceTargetType.byStudent) {
      return _buildDropdownSearchMulti<UserModel>(
        context: context,
        label: AppHelper.translate('select_students').toTitleCase(),
        hintText: AppHelper.translate('select_students').toSentenceCase(),
        itemList: controller.allStudents,
        selectedList: controller.selectedStudents,
        itemAsString: (item) => item.name ?? '',
        compareFn: (i, s) => i.id == s.id,
      );
    } else if (type == InvoiceTargetType.byClassroom) {
      return _buildDropdownSearchMulti<ClassroomModel>(
        context: context,
        label: AppHelper.translate('select_classrooms').toTitleCase(),
        hintText: AppHelper.translate('select_classrooms').toSentenceCase(),
        itemList: controller.allClassrooms,
        selectedList: controller.selectedClassrooms,
        itemAsString: (item) => item.name ?? '',
        compareFn: (i, s) => i.id == s.id,
      );
    }

    // InvoiceTargetType.allStudents
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Text(AppHelper.translate('invoice_will_be_applied_to_all_students').toSentenceCase(), style: TextStyle(color: Theme.of(context).colorScheme.primary)),
    );
  }
}
