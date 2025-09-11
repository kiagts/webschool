import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_decoration.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/features/backend/study_program/views/study_program_curriculum_screen.dart';
import 'package:skulhub/features/backend/study_program/views/study_program_form_screen.dart';
import 'package:skulhub/models/study_program.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class StudyProgramListScreen extends StatelessWidget {
  const StudyProgramListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final firestoreRefs = FirestoreReferences.instance;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          AppHelper.translate('study_programs').toTitleCase(),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add),
            onPressed: () => AppRoutes.pushGlobalScreen(child: StudyProgramFormScreen()),
            tooltip: AppHelper.translate('add_study_program').toTitleCase(),
          ),
        ],
      ),
      body: FutureBuilder<QuerySnapshot>(
        future: firestoreRefs.studyProgramRef.get(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return LoadingAnimationWidget();
          }
          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(child: Text(AppHelper.translate('no_study_programs').toSentenceCase()));
          }

          final studyPrograms = snapshot.data!.docs.map((doc) => StudyProgram.fromFirestore(doc)).toList();

          return ListView.builder(
            padding: EdgeInsets.symmetric(
              vertical: kSpacing,
              horizontal: ResponsiveBuilder.isDesktop(context) ? desktopContentPadding : kSpacing,
            ),
            itemCount: studyPrograms.length,
            itemBuilder: (context, index) {
              final program = studyPrograms[index];
              return Card(
                margin: const EdgeInsets.symmetric(vertical: kSpacing / 2),
                child: ListTile(
                  title: Text(
                    program.name,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    '${AppHelper.translate('academic_year').toSentenceCase()}: ${program.academicYear}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit),
                        onPressed: () => AppRoutes.pushGlobalScreen(child: StudyProgramFormScreen(studyProgramId: program.id)),
                        tooltip: AppHelper.translate('edit').toTitleCase(),
                      ),
                      IconButton(
                        icon: const Icon(Icons.book),
                        onPressed: () => AppRoutes.pushGlobalScreen(child: StudyProgramCurriculumScreen(studyProgramId: program.id)),
                        tooltip: AppHelper.translate('manage_curriculum').toTitleCase(),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
