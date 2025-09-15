import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import 'loading_animation_widget.dart';

class DropdownSearchFieldWidget<T> extends StatelessWidget {
  final String labelText;
  final String hintText;
  final T? selectedValue;
  final List<T>? items;
  final Future<List<T>> Function(String)? asyncItems;
  final String Function(T) itemAsString;
  final void Function(T?)? onChanged;
  final bool Function(T, T) compareFn;
  final bool enable;
  final bool hideLabel;
  final bool showSearch;
  final Widget Function(BuildContext, T?)? dropdownBuilder;

  const DropdownSearchFieldWidget({
    super.key,
    required this.labelText,
    required this.hintText,
    required this.selectedValue,
    this.items,
    this.asyncItems,
    required this.itemAsString,
    this.onChanged,
    required this.compareFn,
    this.enable = true,
    this.hideLabel = false,
    this.showSearch = true,
    this.dropdownBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!hideLabel) ...[
          Text(labelText.toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
        ],
        DropdownSearch<T>(
          // asyncItems: asyncItems,
          // items: items ?? [],
          items: (filter, loadProps) async {
            if (asyncItems == null) return [];
            return asyncItems!(filter);
          },
          onChanged: onChanged,
          itemAsString: itemAsString,
          selectedItem: selectedValue,
          enabled: enable,

          decoratorProps: DropDownDecoratorProps(
            decoration: AppDecoration.customInputDecoration(
              context,
              hintText: dropdownBuilder == null ? hintText : null,
            ),
          ),
          compareFn: compareFn,
          dropdownBuilder: dropdownBuilder,
          popupProps: PopupProps.menu(
            showSearchBox: showSearch,
            menuProps: MenuProps(backgroundColor: Colors.transparent, elevation: 0, margin: EdgeInsets.only(top: 16)),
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
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 15),
                border: OutlineInputBorder(borderSide: BorderSide.none, borderRadius: BorderRadius.circular(5)),
                filled: false,
                fillColor: Colors.blueGrey.shade50,
                hintText: AppHelper.translate('search_here').toSentenceCase(),

                hintStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5)),
              ),
            ),
            showSelectedItems: true,
            loadingBuilder: (context, searchEntry) {
              return LoadingAnimationWidget();
            },
            itemBuilder: (context, item, isDisabled, isSelected) {
              return ListTile(
                title: Text(itemAsString(item), maxLines: 1, overflow: TextOverflow.ellipsis),
                trailing: isSelected ? const Icon(Icons.check) : const SizedBox.shrink(),
              );
            },
          ),
        ),
      ],
    );
  }
}
