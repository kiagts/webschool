import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/user/views/parent_profile_screen.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class StudentProfileScreen extends StatefulWidget {
  final UserModel userData;
  const StudentProfileScreen({super.key, required this.userData});

  @override
  State<StudentProfileScreen> createState() => _StudentProfileScreenState();
}

class _StudentProfileScreenState extends State<StudentProfileScreen> {
  final dbRefs = Get.find<FirestoreReferences>();
  UserModel? user = Get.find<UserController>().userData.value;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: AppBar(
        title: Text(
          '${AppHelper.translate('student')} ${AppHelper.translate('profile')}'.toTitleCase(),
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
          const SizedBox(height: 30),
          if (user?.role == 'teacher' || user?.role == 'admin') ...[
            parentInfo(title: AppHelper.translate('father_information'), type: 'father'),
            parentInfo(title: AppHelper.translate('mother_information'), type: 'mother'),
            if ((widget.userData.guardianDetail?['name'] ?? '') != '') ...[
              parentInfo(title: AppHelper.translate('guardian_information'), type: 'guardian'),
            ],
          ],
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

  Widget parentInfo({required String title, required String type}) {
    Map mapData = type == 'father' ? (widget.userData.fatherDetail ?? {}) : (type == 'mother' ? (widget.userData.motherDetail ?? {}) : (widget.userData.guardianDetail ?? {}));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(thickness: 0.2, height: 30),
        Text(title.toTitleCase(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13)),
        const SizedBox(height: 15),
        Wrap(
          runSpacing: 15,
          children: [
            itemInfo(field: AppHelper.translate('name'), description: mapData['name'] ?? ''),
            itemInfo(field: AppHelper.translate('phone'), description: mapData['phone'] ?? ''),
            itemInfo(field: AppHelper.translate('address'), description: mapData['address'] ?? ''),
            itemInfo(field: AppHelper.translate('occupation'), description: mapData['occupation'] ?? ''),
          ],
        ),
        const SizedBox(height: 15),
        Center(
          child: FutureBuilder(
            future: dbRefs.studentParentRef.where('relation_type', isEqualTo: type).where('student_id', isEqualTo: widget.userData.id ?? fiEqualSafety).get(),
            builder: (context, snapshot) {
              if (snapshot.hasData && snapshot.data != null) {
                if (snapshot.data!.size > 0) {
                  StudentParentModel dataSP = StudentParentModel.fromFirestore(snapshot.data!.docs.first);

                  return FutureBuilder<DocumentSnapshot>(
                    future: dbRefs.userRef.doc(dataSP.parentId).get(),
                    builder: (context, userSnapshot) {
                      if (userSnapshot.hasData && userSnapshot.data != null) {
                        if (userSnapshot.data!.exists) {
                          UserModel dataP = UserModel.fromFirestore(userSnapshot.data!);
                          return FloatingActionButton.small(
                            heroTag: type,
                            onPressed: () => AppRoutes.pushGlobalScreen(
                              child: ParentProfileScreen(userData: dataP),
                            ),
                            backgroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(50)),
                            child: const Icon(Remix.arrow_right_s_line),
                          );
                        }
                      }

                      return FloatingActionButton.small(
                        heroTag: type,
                        onPressed: null,
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(50)),
                        child: const Icon(Remix.arrow_right_s_line),
                      );
                    },
                  );
                }
                return const SizedBox.shrink();
              }

              return FloatingActionButton.small(
                heroTag: type,
                onPressed: null,
                backgroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(50)),
                child: const Padding(
                  padding: EdgeInsets.all(8.0),
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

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
