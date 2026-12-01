import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import '../controllers/support_ticket_list_controller.dart';

class DepartmentFilterDialog {
  final SupportTicketListController controller;
  final BuildContext context;

  DepartmentFilterDialog({required this.controller, required this.context});

  void show() {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kBorderRadius)),
        backgroundColor: Theme.of(context).cardColor,
        title: Text(
          AppHelper.translate('filter_department').toTitleCase(),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        content: SizedBox(
          width: 400,
          height: 300, // Fixed height for scrollable list
          child: Obx(
            () => ListView.builder(
              itemCount: controller.departments.length + 1, // +1 for "All" option
              itemBuilder: (context, index) {
                if (index == 0) {
                  // "All" option
                  return _buildDepartmentFilterItem(null, AppHelper.translate('all'), context);
                }
                final dept = controller.departments[index - 1];
                return _buildDepartmentFilterItem(dept.id, dept.name, context);
              },
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppHelper.translate('cancel').toTitleCase()),
          ),
        ],
      ),
    );
  }

  Widget _buildDepartmentFilterItem(String? deptId, String? name, BuildContext dialogContext) {
    Color primary = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: kSpacing * 1.5),
      child: InkWell(
        splashColor: Colors.transparent,
        hoverColor: Colors.transparent,
        onTap: () {
          controller.selectedDepartmentFilter.value = deptId;
          controller.refreshData();
          Navigator.pop(dialogContext); // Close dialog after selection
        },
        splashFactory: InkRipple.splashFactory,
        customBorder: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        child: Text(name ?? '', style: Theme.of(context).textTheme.bodySmall?.copyWith(color: controller.selectedDepartmentFilter.value == deptId ? primary : null)),
      ),
    );
  }
}
