import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/config/themes/app_theme.dart'; // Assuming this exists based on quiz_detail
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_modal.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../controllers/institution_invoice_form_controller.dart';

class InstitutionInvoiceFormScreen extends StatefulWidget {
  final InstitutionInvoiceModel? invoiceData;
  const InstitutionInvoiceFormScreen({super.key, this.invoiceData});

  @override
  State<InstitutionInvoiceFormScreen> createState() => _InstitutionInvoiceFormScreenState();
}

class _InstitutionInvoiceFormScreenState extends State<InstitutionInvoiceFormScreen> {
  late InstitutionInvoiceFormController controller;
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    controller = Get.put(InstitutionInvoiceFormController(invoiceData: widget.invoiceData));
  }

  @override
  void dispose() {
    Get.delete<InstitutionInvoiceFormController>();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      // --- Custom App Bar ---
      appBar: AppBar(
        title: Text(
          widget.invoiceData == null ? AppHelper.translate('create_new_invoice').toTitleCase() : AppHelper.translate('edit_invoice').toTitleCase(),
          style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        centerTitle: true,
        elevation: 0,
        backgroundColor: theme.scaffoldBackgroundColor,
        leading: Padding(
          padding: const EdgeInsets.all(8.0),
          child: CircleAvatar(
            backgroundColor: theme.cardColor,
            child: BackButton(color: theme.colorScheme.onSurface),
          ),
        ),
      ),

      // --- Bottom Action Bar ---
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: theme.cardColor,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(
                foregroundColor: theme.hintColor,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              ),
              child: Text(AppHelper.translate('cancel').toTitleCase(), style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 16),
            Obx(
              () => DynamicButton(
                isLoading: controller.isSaving.value,
                onTap: controller.isSaving.value ? null : () => controller.submit(context),
                builder: (isHovered) => Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(widget.invoiceData == null ? EvaIcons.paperPlaneOutline : EvaIcons.saveOutline, color: Colors.white),
                    const SizedBox(width: 12),
                    Text(
                      widget.invoiceData == null ? 'CREATE INVOICE' : 'SAVE CHANGES',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500, letterSpacing: 1.0, fontSize: 14),
                    ),
                  ],
                ),
                backgroundColor: theme.primaryColor,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ],
        ),
      ),

      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: LoadingAnimationWidget());
        }

        return SingleChildScrollView(
          controller: _scrollController,
          padding: EdgeInsets.symmetric(horizontal: isDesktop ? 40 : kSpacing, vertical: kSpacing),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 800),
              child: FormBuilder(
                key: controller.formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. General Info Section
                    _buildSectionHeader(context, 'general_information', EvaIcons.fileTextOutline),
                    _buildSoftCard(
                      context: context,
                      child: Column(
                        children: [
                          _buildTextField(
                            context,
                            name: 'title',
                            label: AppHelper.translate('invoice_title'),
                            initialValue: controller.title.value,
                            onChanged: (v) => controller.title.value = v ?? '',
                            validator: FormBuilderValidators.required(),
                            icon: EvaIcons.textOutline,
                          ),
                          const SizedBox(height: 20),
                          _buildTextField(
                            context,
                            name: 'description',
                            label: AppHelper.translate('description'),
                            initialValue: controller.description.value,
                            onChanged: (v) => controller.description.value = v ?? '',
                            maxLines: 3,
                            isRequired: false,
                            icon: EvaIcons.menu2Outline,
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: _buildDatePicker(
                                  context,
                                  name: 'issued_at',
                                  label: AppHelper.translate('issued_date'),
                                  initialValue: controller.issuedAt.value,
                                  onChanged: (v) => controller.issuedAt.value = v ?? DateTime.now(),
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                child: _buildDatePicker(
                                  context,
                                  name: 'due_date',
                                  label: AppHelper.translate('due_date'),
                                  initialValue: controller.dueDate.value,
                                  onChanged: (v) => controller.dueDate.value = v,
                                  isRequired: false,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 30),

                    // 2. Financials Section
                    _buildSectionHeader(context, 'financial_details', EvaIcons.creditCardOutline),
                    _buildSoftCard(
                      context: context,
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                flex: 2,
                                child: _buildTextField(
                                  context,
                                  name: 'amount',
                                  label: AppHelper.translate('total_amount'),
                                  initialValue: controller.amount.value == 0.0 ? '' : controller.amount.value.toStringAsFixed(0),
                                  onChanged: (v) => controller.amount.value = double.tryParse(v ?? '0') ?? 0.0,
                                  keyboardType: TextInputType.number,
                                  validator: FormBuilderValidators.compose([
                                    FormBuilderValidators.required(),
                                    FormBuilderValidators.numeric(),
                                    FormBuilderValidators.min(1),
                                  ]),
                                  icon: EvaIcons.pricetagsOutline,
                                ),
                              ),
                              const SizedBox(width: 16),
                              Expanded(
                                flex: 1,
                                child: FormBuilderDropdown<String>(
                                  name: 'currency',
                                  initialValue: controller.currency.value,
                                  decoration: AppDecoration.customInputDecoration(context, labelText: 'Currency*'),
                                  items: ['IDR', 'USD'].map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
                                  onChanged: (v) => controller.currency.value = v ?? 'IDR',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Obx(
                            () => FormBuilderDropdown<String>(
                              name: 'running_year',
                              decoration: AppDecoration.customInputDecoration(context, labelText: '${AppHelper.translate('running_year').toTitleCase()}*', prefixIcon: const Icon(EvaIcons.calendarOutline)),
                              initialValue: controller.selectedRunningYear.value,
                              items: controller.runningYears.map((y) => DropdownMenuItem(value: y, child: Text(y))).toList(),
                              onChanged: (v) => controller.selectedRunningYear.value = v,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 30),

                    // 3. Target Audience Section
                    _buildSectionHeader(context, 'target_audience', EvaIcons.peopleOutline),
                    _buildSoftCard(
                      context: context,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildTargetTypePills(context),
                          const SizedBox(height: 24),
                          Divider(color: theme.dividerColor.withOpacity(0.5)),
                          const SizedBox(height: 24),

                          // Conditional Content
                          Obx(() {
                            final type = controller.targetType.value;
                            if (type == InvoiceTargetType.allStudents) {
                              return _buildInfoBox(context, 'This invoice will be sent to ALL active students for the selected academic year.', Colors.blue);
                            } else if (type == InvoiceTargetType.byClassroom) {
                              return _buildClassroomSelector(context);
                            } else {
                              return _buildStudentSelector(context);
                            }
                          }),
                        ],
                      ),
                    ),

                    const SizedBox(height: 30),

                    // 4. Status
                    _buildSectionHeader(context, 'status', EvaIcons.toggleRightOutline),
                    _buildSoftCard(
                      context: context,
                      padding: EdgeInsets.zero,
                      child: SwitchListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                        title: Text(
                          controller.isPublished.value ? 'Published & Active' : 'Draft Mode',
                          style: TextStyle(fontWeight: FontWeight.bold, color: controller.isPublished.value ? Colors.green : theme.hintColor),
                        ),
                        subtitle: Text(controller.isPublished.value ? 'Invoice is visible to students/parents.' : 'Invoice is hidden.', style: theme.textTheme.bodySmall),
                        value: controller.isPublished.value,
                        activeColor: Colors.green,
                        onChanged: (val) => controller.isPublished.value = val,
                      ),
                    ),

                    const SizedBox(height: 100), // Spacing for FAB
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  // --- WIDGETS HELPERS (Based on Quiz Detail Style) ---

  Widget _buildSectionHeader(BuildContext context, String titleKey, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 8),
      child: Row(
        children: [
          Icon(icon, size: 20, color: Theme.of(context).primaryColor),
          const SizedBox(width: 10),
          Text(
            AppHelper.translate(titleKey).toUpperCase(),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.bold,
              letterSpacing: 1.2,
              color: Theme.of(context).hintColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSoftCard({
    required BuildContext context,
    required Widget child,
    EdgeInsetsGeometry? padding,
  }) {
    return Container(
      padding: padding ?? const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 20,
            offset: const Offset(0, 10),
            spreadRadius: 0,
          ),
        ],
      ),
      child: child,
    );
  }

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
    bool isRequired = true,
  }) {
    return FormBuilderTextField(
      name: name,
      initialValue: initialValue,
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: isRequired ? '$label*' : label,
        prefixIcon: icon != null ? Icon(icon, size: 20, color: Theme.of(context).hintColor) : null,
      ),
      style: AppDecoration.inputTextStyle(context),
      keyboardType: keyboardType,
      maxLines: maxLines,
      onChanged: onChanged,
      validator: validator,
    );
  }

  Widget _buildDatePicker(BuildContext context, {required String name, required String label, required DateTime? initialValue, required Function(DateTime?) onChanged, bool isRequired = true}) {
    return FormBuilderDateTimePicker(
      name: name,
      inputType: InputType.date,
      format: DateFormat('dd MMM yyyy'),
      initialValue: initialValue,
      decoration: AppDecoration.customInputDecoration(
        context,
        labelText: isRequired ? '$label*' : label,
        suffixIcon: const Icon(EvaIcons.calendarOutline, size: 20),
      ),
      onChanged: onChanged,
      validator: isRequired ? FormBuilderValidators.required() : null,
    );
  }

  Widget _buildTargetTypePills(BuildContext context) {
    return Obx(
      () => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: InvoiceTargetType.values.map((type) {
            final isSelected = controller.targetType.value == type;
            return Expanded(
              child: GestureDetector(
                onTap: () {
                  controller.targetType.value = type;
                  if (type != InvoiceTargetType.byStudent) controller.selectedStudents.clear();
                  if (type != InvoiceTargetType.byClassroom) controller.selectedClassrooms.clear();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: isSelected ? Theme.of(context).primaryColor : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: isSelected ? [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.3), blurRadius: 8, offset: const Offset(0, 2))] : null,
                  ),
                  child: Text(
                    _formatTargetType(type),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: isSelected ? Colors.white : Theme.of(context).hintColor,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  String _formatTargetType(InvoiceTargetType type) {
    switch (type) {
      case InvoiceTargetType.allStudents:
        return 'All Students';
      case InvoiceTargetType.byClassroom:
        return 'Classrooms';
      case InvoiceTargetType.byStudent:
        return 'Specific Students';
    }
  }

  Widget _buildInfoBox(BuildContext context, String text, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(EvaIcons.infoOutline, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w500, height: 1.5),
            ),
          ),
        ],
      ),
    );
  }

  // --- SELECTION LOGIC (Classrooms & Students) ---

  // 1. CLASSROOM SELECTOR
  Widget _buildClassroomSelector(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Selected Classrooms (${controller.selectedClassrooms.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
            TextButton.icon(
              onPressed: () => _showClassroomPicker(context),
              icon: const Icon(EvaIcons.plusCircleOutline, size: 16),
              label: const Text('Manage'),
              style: TextButton.styleFrom(padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (controller.selectedClassrooms.isEmpty)
          _buildEmptyState(context, "No classrooms selected", onTap: () => _showClassroomPicker(context))
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: controller.selectedClassrooms.map((classroom) {
              return Chip(
                label: Text(classroom.name ?? 'Unnamed'),
                deleteIcon: const Icon(EvaIcons.close, size: 16),
                onDeleted: () => controller.selectedClassrooms.remove(classroom),
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                  side: BorderSide(color: Theme.of(context).dividerColor),
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  // 2. STUDENT SELECTOR
  Widget _buildStudentSelector(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Selected Students (${controller.selectedStudents.length})', style: const TextStyle(fontWeight: FontWeight.bold)),
            TextButton.icon(
              onPressed: () => _showStudentPicker(context),
              icon: const Icon(EvaIcons.plusCircleOutline, size: 16),
              label: const Text('Manage'),
              style: TextButton.styleFrom(padding: EdgeInsets.zero, tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (controller.selectedStudents.isEmpty)
          _buildEmptyState(context, "No students selected", onTap: () => _showStudentPicker(context))
        else
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.5)),
              borderRadius: BorderRadius.circular(16),
              color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
            ),
            constraints: const BoxConstraints(maxHeight: 250),
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: controller.selectedStudents.length,
              separatorBuilder: (_, __) => Divider(height: 1, indent: 60, color: Theme.of(context).dividerColor.withOpacity(0.5)),
              itemBuilder: (ctx, index) {
                final student = controller.selectedStudents[index];
                return ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 16,
                    backgroundImage: (student.image != null && student.image!.isNotEmpty) ? NetworkImage(student.image!) : null,
                    child: (student.image == null || student.image!.isEmpty) ? Text(student.name?[0] ?? 'S', style: const TextStyle(fontSize: 12)) : null,
                  ),
                  title: Text(student.name ?? 'Unknown', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  trailing: IconButton(
                    icon: const Icon(EvaIcons.trash2Outline, color: Colors.redAccent, size: 18),
                    onPressed: () => controller.selectedStudents.removeAt(index),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context, String text, {required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 24),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor, style: BorderStyle.solid),
          borderRadius: BorderRadius.circular(16),
          color: Theme.of(context).scaffoldBackgroundColor,
        ),
        child: Column(
          children: [
            Icon(EvaIcons.plusSquareOutline, color: Theme.of(context).hintColor, size: 32),
            const SizedBox(height: 8),
            Text(text, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  // --- DIALOG TRIGGERS ---

  void _showStudentPicker(BuildContext context) {
    AppModal.show(
      context: context,
      builder: (_) => StudentPickerDialog(
        alreadySelectedIds: controller.selectedStudents.map((s) => s.id!).toList(),
        onSelectionChanged: (List<UserModel> newSelection) {
          controller.selectedStudents.assignAll(newSelection);
        },
      ),
    );
  }

  void _showClassroomPicker(BuildContext context) {
    AppModal.show(
      context: context,
      builder: (_) => ClassroomMultiPickerDialog(
        alreadySelectedIds: controller.selectedClassrooms.map((c) => c.id!).toList(),
        onSelectionChanged: (List<ClassroomModel> newSelection) {
          controller.selectedClassrooms.assignAll(newSelection);
        },
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// CLASSROOM MULTI-PICKER DIALOG (New)
// -----------------------------------------------------------------------------

class ClassroomMultiPickerDialog extends StatefulWidget {
  final List<String> alreadySelectedIds;
  final Function(List<ClassroomModel>) onSelectionChanged;

  const ClassroomMultiPickerDialog({super.key, required this.alreadySelectedIds, required this.onSelectionChanged});

  @override
  State<ClassroomMultiPickerDialog> createState() => _ClassroomMultiPickerDialogState();
}

class _ClassroomMultiPickerDialogState extends State<ClassroomMultiPickerDialog> {
  List<ClassroomModel> _allClassrooms = [];
  List<ClassroomModel> _filteredClassrooms = [];
  final Set<String> _selectedIds = {};
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _selectedIds.addAll(widget.alreadySelectedIds);
    _fetchClassrooms();
    _searchCtrl.addListener(_onSearch);
  }

  Future<void> _fetchClassrooms() async {
    try {
      // Using AcademyService as requested, assuming it returns List<ClassroomModel>
      final classrooms = await AcademyService.getClassroom();
      if (mounted) {
        setState(() {
          _allClassrooms = classrooms;
          _filteredClassrooms = classrooms;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching classrooms: $e");
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onSearch() {
    final query = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      _filteredClassrooms = _allClassrooms.where((c) => (c.name?.toLowerCase().contains(query) ?? false)).toList();
    });
  }

  void _toggleSelection(ClassroomModel classroom) {
    if (classroom.id == null) return;
    setState(() {
      if (_selectedIds.contains(classroom.id)) {
        _selectedIds.remove(classroom.id);
      } else {
        _selectedIds.add(classroom.id!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Select Classrooms", style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(EvaIcons.close)),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _searchCtrl,
            decoration: AppDecoration.customInputDecoration(context, hintText: "Search...", prefixIcon: const Icon(EvaIcons.searchOutline)),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredClassrooms.isEmpty
                ? Center(
                    child: Text("No classrooms found.", style: TextStyle(color: Theme.of(context).hintColor)),
                  )
                : ListView.builder(
                    itemCount: _filteredClassrooms.length,
                    itemBuilder: (ctx, i) {
                      final room = _filteredClassrooms[i];
                      final isSelected = _selectedIds.contains(room.id);
                      return CheckboxListTile(
                        value: isSelected,
                        title: Text(room.name ?? "Unknown", style: const TextStyle(fontWeight: FontWeight.w600)),
                        activeColor: Theme.of(context).primaryColor,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        onChanged: (_) => _toggleSelection(room),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "${_selectedIds.length} selected",
                style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
              ),
              DynamicButton(
                onTap: () {
                  final selectedModels = _allClassrooms.where((c) => _selectedIds.contains(c.id)).toList();
                  widget.onSelectionChanged(selectedModels);
                  Navigator.pop(context);
                },
                builder: (_) => const Text(
                  "Confirm",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
                backgroundColor: Theme.of(context).primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                borderRadius: BorderRadius.circular(12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// STUDENT PICKER DIALOG (Reused from previous logic)
// -----------------------------------------------------------------------------

class StudentPickerDialog extends StatefulWidget {
  final List<String> alreadySelectedIds;
  final Function(List<UserModel>) onSelectionChanged;

  const StudentPickerDialog({super.key, required this.alreadySelectedIds, required this.onSelectionChanged});

  @override
  State<StudentPickerDialog> createState() => _StudentPickerDialogState();
}

class _StudentPickerDialogState extends State<StudentPickerDialog> {
  final dbRefs = Get.find<FirestoreReferences>();

  List<UserModel> _allStudents = [];
  List<UserModel> _filteredStudents = [];
  final Set<String> _selectedIds = {};
  final TextEditingController _searchCtrl = TextEditingController();
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _selectedIds.addAll(widget.alreadySelectedIds);
    _fetchActiveStudents();
    _searchCtrl.addListener(_onSearch);
  }

  Future<void> _fetchActiveStudents() async {
    try {
      final snapshot = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'student').orderBy('name').get();

      final students = snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();

      if (mounted) {
        setState(() {
          _allStudents = students;
          _filteredStudents = students;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _onSearch() {
    final query = _searchCtrl.text.toLowerCase().trim();
    setState(() {
      _filteredStudents = _allStudents.where((s) => (s.name?.toLowerCase().contains(query) ?? false)).toList();
    });
  }

  void _toggleSelection(UserModel user) {
    setState(() {
      if (_selectedIds.contains(user.id)) {
        _selectedIds.remove(user.id);
      } else {
        _selectedIds.add(user.id!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 500, maxHeight: 600),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text("Select Students", style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
              IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(EvaIcons.close)),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _searchCtrl,
            decoration: AppDecoration.customInputDecoration(context, hintText: "Search...", prefixIcon: const Icon(EvaIcons.searchOutline)),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _filteredStudents.isEmpty
                ? Center(
                    child: Text("No students found.", style: TextStyle(color: Theme.of(context).hintColor)),
                  )
                : ListView.builder(
                    itemCount: _filteredStudents.length,
                    itemBuilder: (ctx, i) {
                      final student = _filteredStudents[i];
                      final isSelected = _selectedIds.contains(student.id);
                      return CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(student.name ?? "Unknown"),
                        value: isSelected,
                        activeColor: Theme.of(context).primaryColor,
                        secondary: CircleAvatar(
                          radius: 16,
                          backgroundColor: Theme.of(context).primaryColor.withOpacity(0.1),
                          backgroundImage: (student.image?.isNotEmpty ?? false) ? NetworkImage(student.image!) : null,
                          child: (student.image?.isEmpty ?? true) ? Text(student.name?[0] ?? 'S', style: TextStyle(color: Theme.of(context).primaryColor)) : null,
                        ),
                        onChanged: (_) => _toggleSelection(student),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "${_selectedIds.length} selected",
                style: TextStyle(fontWeight: FontWeight.bold, color: Theme.of(context).primaryColor),
              ),
              DynamicButton(
                onTap: () {
                  final selectedModels = _allStudents.where((s) => _selectedIds.contains(s.id)).toList();
                  widget.onSelectionChanged(selectedModels);
                  Navigator.pop(context);
                },
                builder: (_) => const Text(
                  "Confirm",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
                backgroundColor: Theme.of(context).primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                borderRadius: BorderRadius.circular(12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
