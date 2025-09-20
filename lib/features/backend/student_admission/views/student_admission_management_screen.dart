import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/user/views/user_form_screen.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class StudentAdmissionManagementScreen extends StatefulWidget {
  const StudentAdmissionManagementScreen({super.key});

  @override
  State<StudentAdmissionManagementScreen> createState() => _StudentAdmissionManagementScreenState();
}

class _StudentAdmissionManagementScreenState extends State<StudentAdmissionManagementScreen> with AutomaticKeepAliveClientMixin {
  late TextEditingController _searchTextController;
  Timer? _debounceTimer;

  @override
  bool get wantKeepAlive => true; // Keep the state alive across tab switches

  @override
  void initState() {
    super.initState();
    // Initialize TextEditingController
    _searchTextController = TextEditingController();
  }

  // Handle search text changes with debounce
  void _onSearchTextChanged(String text) {
    // Cancel any existing timer
    _debounceTimer?.cancel();
    // Update search query
    //controller.searchQuery.value = text;
    // Set a new timer to debounce updates
    _debounceTimer = Timer(Duration(milliseconds: 500), () {
      //controller.updateDisplayItems();
    });
  }

  @override
  void dispose() {
    // Cancel debounce timer
    _debounceTimer?.cancel();
    // Dispose TextEditingController
    _searchTextController.dispose();
    // Defer controller deletion to after the current frame
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // if (Get.isRegistered<StudyProgramListController>(tag: 'list')) {
      //   Get.delete<StudyProgramListController>(tag: 'list', force: true);
      // }
    });
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Required for AutomaticKeepAliveClientMixin
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) {
        return mobileBuilder();
      },
      desktopBuilder: (context, constraints) {
        return desktopBuilder();
      },
    );
  }

  Widget mobileBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(width: 180, child: searchWidget()),
              topMenu(isMobile: true),
            ],
          ),
        ),
        // Obx(
        //       () => controller.isLoading.value
        //       ? SizedBox(height: 160, child: LoadingAnimationWidget())
        //       : controller.displayItems.isEmpty
        //       ? SizedBox(
        //     height: 250,
        //     child: Center(
        //       child: Text(
        //         AppHelper.translate('no_study_programs').toSentenceCase(),
        //         style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
        //       ),
        //     ),
        //   )
        //       : SingleChildScrollView(
        //     padding: EdgeInsets.all(kSpacing),
        //     child: listItems(),
        //   ),
        // ),
      ],
    );
  }

  Widget desktopBuilder() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.all(kSpacing),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(width: 240, child: searchWidget()),
              topMenu(),
            ],
          ),
        ),
        // Expanded(
        //   child: Obx(
        //         () => controller.isLoading.value
        //         ? LoadingAnimationWidget()
        //         : controller.displayItems.isEmpty
        //         ? Center(
        //       child: Text(
        //         AppHelper.translate('no_study_programs').toSentenceCase(),
        //         style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
        //       ),
        //     )
        //         : SingleChildScrollView(
        //       padding: EdgeInsets.all(kSpacing),
        //       child: listItems(),
        //     ),
        //   ),
        // ),
      ],
    );
  }

  Widget searchWidget() => SizedBox(
    height: 38,
    child: TextField(
      controller: _searchTextController,
      onChanged: _onSearchTextChanged,
      style: AppDecoration.inputTextStyle(context),
      decoration: AppDecoration.customInputDecoration(
        context,
        bgColor: Theme.of(context).canvasColor,
        hintText: AppHelper.translate('search_here').toSentenceCase(),
        borderRadius: 30,
        prefixIcon: Icon(EvaIcons.searchOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        suffixIcon: IconButton(
          onPressed: () {
            _searchTextController.clear();
            //controller.searchQuery.value = '';
            _debounceTimer?.cancel();
            //controller.updateDisplayItems();
          },
          icon: Icon(EvaIcons.refreshOutline, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4)),
        ),
      ),
    ),
  );

  Widget topMenu({bool isMobile = false}) {
    Color primary = Theme.of(context).colorScheme.primary;
    TextStyle? body = Theme.of(context).textTheme.bodyMedium;
    return Wrap(
      spacing: kSpacing,
      children: [
        DynamicButton(
          onTap: () async {
            final result = await AppRoutes.pushGlobalScreen(
              child: const UserFormScreen(),
            );
            //if (result != null) await controller.refreshData();
          },
          builder: (isHovered) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(EvaIcons.plus, color: Colors.white),
                if (!isMobile) ...[
                  SizedBox(width: 4),
                  Text(AppHelper.translate('add_new').toTitleCase(), style: body?.copyWith(color: Colors.white, fontSize: 13)),
                ],
              ],
            );
          },
          backgroundColor: primary,
          hoverColor: primary.withOpacity(0.8),
        ),
        DynamicButton(
          onTap: () async {
            final result = await AppRoutes.pushGlobalScreen(
              child: const UserFormScreen(),
            );
            //if (result != null) await controller.refreshData();
          },
          builder: (isHovered) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Remix.file_excel_2_line, color: Colors.white),
                if (!isMobile) ...[
                  SizedBox(width: 4),
                  Text(AppHelper.translate('bulk_import').toTitleCase(), style: body?.copyWith(color: Colors.white, fontSize: 13)),
                ],
              ],
            );
          },
          backgroundColor: Colors.blueAccent,
          hoverColor: Colors.blueAccent.withOpacity(0.8),
        ),
      ],
    );
  }
}
