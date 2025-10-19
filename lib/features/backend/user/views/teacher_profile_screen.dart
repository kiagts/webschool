import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/constans/app_constants.dart';

class TeacherProfileScreen extends StatefulWidget {
  final UserModel userData;
  const TeacherProfileScreen({super.key, required this.userData});

  @override
  State<TeacherProfileScreen> createState() => _TeacherProfileScreenState();
}

class _TeacherProfileScreenState extends State<TeacherProfileScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Text(
          '${AppHelper.translate('teacher')} ${AppHelper.translate('profile')}'.toTitleCase(),
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 15, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: EdgeInsets.symmetric(vertical: kSpacing, horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing),
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
              ),
              child: ImageWidget(
                imageUrl: widget.userData.image,
                bgColor: AppHelper.getBgImageColor(widget.userData.id),
                initial: AppHelper.getInitials(widget.userData.name),
                height: 100,
                width: 100,
                borderRadius: 100,
              ),
            ),
          ),
          const SizedBox(height: 20),
          info(),
        ],
      ),
    );
  }

  Widget info() => Wrap(
    runSpacing: 15,
    children: [
      itemInfo(field: AppHelper.translate('name'), description: widget.userData.name ?? ''),
      itemInfo(field: AppHelper.translate('registration_id'), description: widget.userData.regId ?? ''),
      itemInfo(field: AppHelper.translate('gender'), description: widget.userData.gender ?? ''),
      itemInfo(
        field: AppHelper.translate('birthdate'),
        description: AppHelper.dateFormat(timestamp: widget.userData.birthdate, format: 'dd MMMM yyyy'),
      ),
      itemInfo(field: AppHelper.translate('phone'), description: widget.userData.phone ?? ''),
      itemInfo(field: AppHelper.translate('address'), description: widget.userData.address ?? ''),
    ],
  );

  Widget itemInfo({required String field, required String description}) => FractionallySizedBox(
    widthFactor: ResponsiveBuilder.isDesktop(context) ? .5 : 1,
    child: Row(
      children: [
        Expanded(
          flex: 1,
          child: Text(field.toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.bold)),
        ),
        Expanded(flex: 2, child: Text(': $description', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13))),
      ],
    ),
  );
}
