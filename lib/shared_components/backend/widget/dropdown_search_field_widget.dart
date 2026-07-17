import 'package:dropdown_search/dropdown_search.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

import 'loading_animation_widget.dart';

class DropdownSearchFieldWidget<T> extends StatelessWidget {
  final String? labelText;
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
    this.labelText,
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
    final primaryColor = Theme.of(context).primaryColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white70 : Colors.black87;

    return DropdownSearch<T>(
      items: (filter, loadProps) async {
        if (asyncItems == null) return [];
        return asyncItems!(filter);
      },
      onChanged: onChanged,
      itemAsString: itemAsString,
      selectedItem: selectedValue,
      enabled: enable,

      // 1. Mengunci sifat bawaan TextField agar compact
      decoratorProps: DropDownDecoratorProps(
        baseStyle: TextStyle(fontSize: 12, color: textColor, overflow: TextOverflow.ellipsis),
        textAlignVertical: TextAlignVertical.center,
        decoration:
            AppDecoration.customInputDecoration(
              context,
              labelText: labelText,
              hintText: null, // Dihandle oleh builder di bawah
            ).copyWith(
              isDense: true,
              // Memaksa padding bawaan menjadi lebih tipis
              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            ),
      ),
      compareFn: compareFn,

      // 2. Mengambil alih Dropdown Builder secara internal
      dropdownBuilder: (context, selectedItem) {
        // Jika form parent mengirimkan builder custom, kita "paksa" agar tetap 1 baris
        if (dropdownBuilder != null) {
          return DefaultTextStyle(
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurface,
              overflow: TextOverflow.ellipsis,
            ),
            maxLines: 1,
            child: dropdownBuilder!(context, selectedItem) ?? const SizedBox.shrink(),
          );
        }

        // Jika tidak ada custom builder, gunakan default kita yang sudah dijamin 1 baris
        return Text(
          selectedItem != null ? itemAsString(selectedItem) : hintText,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            color: selectedItem != null ? Theme.of(context).colorScheme.onSurface : Theme.of(context).hintColor,
          ),
        );
      },

      popupProps: PopupProps.menu(
        showSearchBox: showSearch,
        menuProps: const MenuProps(
          backgroundColor: Colors.transparent,
          elevation: 0,
          margin: EdgeInsets.only(top: 8),
        ),
        containerBuilder: (context, popupWidget) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            shape: BoxShape.rectangle,
            border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.08)),
            borderRadius: BorderRadius.circular(6),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: popupWidget,
        ),
        searchFieldProps: TextFieldProps(
          style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurface),
          padding: const EdgeInsets.all(8),
          decoration:
              AppDecoration.customInputDecoration(
                context,
                hintText: AppHelper.translate('search_here').toSentenceCase(),
              ).copyWith(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
        ),
        showSelectedItems: true,
        loadingBuilder: (context, searchEntry) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: LoadingAnimationWidget(),
            ),
          );
        },
        itemBuilder: (context, item, isDisabled, isSelected) {
          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isSelected ? primaryColor.withOpacity(0.08) : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    itemAsString(item),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: isSelected ? primaryColor : textColor,
                      fontWeight: isSelected ? FontWeight.w500 : FontWeight.w400,
                    ),
                  ),
                ),
                if (isSelected)
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(left: 8),
                    decoration: BoxDecoration(
                      color: primaryColor,
                      shape: BoxShape.circle,
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
