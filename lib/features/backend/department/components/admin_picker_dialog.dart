import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/Get.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class AdminPickerDialog extends StatefulWidget {
  final RxList<UserModel> selectedAdmins;
  final Function(List<UserModel>) onAdminsSelected;

  const AdminPickerDialog({
    super.key,
    required this.selectedAdmins,
    required this.onAdminsSelected,
  });

  @override
  State<AdminPickerDialog> createState() => _AdminPickerDialogState();
}

class _AdminPickerDialogState extends State<AdminPickerDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<UserModel> _selectedAdmins = [];
  List<UserModel> _admins = [];
  List<UserModel> _filteredAdmins = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _selectedAdmins = [...widget.selectedAdmins.value];
    _fetchAdmins();
    _searchController.addListener(() {
      setState(() {
        _filteredAdmins = _admins.where((admin) {
          final name = admin.name?.toLowerCase() ?? '';
          return name.contains(_searchController.text.toLowerCase());
        }).toList();
      });
    });
  }

  Future<void> _fetchAdmins() async {
    try {
      final admins = await UserService.getUserByType('teacher');
      setState(() {
        _admins = admins;
        _filteredAdmins = admins;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_admins').toSentenceCase());
      }
      debugPrint('Error fetching admins: $e');
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: 600),
      margin: EdgeInsets.all(kSpacing),
      padding: EdgeInsets.all(kSpacing * 2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(kBorderRadius),
        color: Theme.of(context).cardColor,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate('select_your_teacher').toTitleCase(),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: kSpacing),
          TextField(
            controller: _searchController,
            style: AppDecoration.inputTextStyle(context),
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: AppHelper.translate('search').toSentenceCase(),
              borderRadius: 30,
              prefixIcon: Icon(
                EvaIcons.searchOutline,
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
              ),
            ),
          ),
          const SizedBox(height: 16),
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: 300),
            child: _isLoading
                ? LoadingAnimationWidget()
                : ListView.separated(
                    itemCount: _filteredAdmins.length,
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    separatorBuilder: (context, index) => Divider(
                      height: 1,
                      color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                    ),
                    itemBuilder: (context, index) {
                      final admin = _filteredAdmins[index];
                      final isSelected = _selectedAdmins.map((e) => e.id).contains(admin.id);
                      return ListTile(
                        title: Text(
                          admin.name ?? AppHelper.translate('unknown'),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isSelected ? Theme.of(context).colorScheme.primary : null,
                          ),
                        ),
                        trailing: Checkbox(
                          value: isSelected,
                          onChanged: (value) {
                            setState(() {
                              if (value == true) {
                                if (!_selectedAdmins.map((e) => e.id).contains(admin.id)) {
                                  _selectedAdmins.add(admin);
                                }
                              } else {
                                _selectedAdmins.removeWhere((e) => e.id == admin.id);
                              }
                            });
                          },
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () {
                widget.onAdminsSelected(_selectedAdmins.toList());
                Navigator.pop(context);
              },
              child: Text(
                AppHelper.translate('done').toTitleCase(),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
