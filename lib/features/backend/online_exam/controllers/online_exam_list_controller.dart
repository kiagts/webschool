import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/online_exam/online_exam_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class OnlineExamListController extends GetxController {
  final BuildContext context;
  final String eventId;

  OnlineExamListController({required this.context, required this.eventId});

  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  // State
  final isLoading = RxBool(false);
  final allExams = RxList<OnlineExamModel>([]); // Original list
  final displayExams = RxList<OnlineExamModel>([]); // Filtered list
  final searchQuery = RxString('');

  @override
  void onInit() {
    super.onInit();
    fetchExams();
  }

  Future<void> fetchExams() async {
    isLoading.value = true;
    try {
      // Query exams specifically for this Event ID
      final snapshot = await dbRefs.onlineExamRef.where('examEventId', isEqualTo: eventId).get();

      final exams = snapshot.docs.map((doc) {
        return OnlineExamModel.fromFirestore(doc);
      }).toList();

      // Sort by creation or title (optional)
      exams.sort((a, b) => a.title.compareTo(b.title));

      allExams.assignAll(exams);
      updateDisplayItems();
    } catch (e) {
      debugPrint('Error fetching exams: $e');
      AppSnackbar.error(context, AppHelper.translate("failed_load_exams"));
    } finally {
      isLoading.value = false;
    }
  }

  void updateDisplayItems() {
    if (searchQuery.value.isEmpty) {
      displayExams.assignAll(allExams);
    } else {
      final query = searchQuery.value.toLowerCase();
      displayExams.assignAll(
        allExams.where((exam) {
          return exam.title.toLowerCase().contains(query) || (exam.code?.toLowerCase().contains(query) ?? false) || exam.category.toLowerCase().contains(query);
        }).toList(),
      );
    }
  }

  Future<void> deleteExam(String examId) async {
    // Confirm Dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppHelper.translate("delete_exam")),
        content: Text(AppHelper.translate("delete_exam_confirm")),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(AppHelper.translate("cancel"))),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: Text(AppHelper.translate("delete_label")),
          ),
        ],
      ),
    );

    if (confirm == true) {
      isLoading.value = true; // Start loading to block UI during large deletions
      try {
        final firestore = FirebaseFirestore.instance;

        // 1. Fetch all related exam results
        // Note: Replace `examResultRef` with your actual reference name in dbRefs if it differs
        final resultsSnapshot = await dbRefs.examResultsRef.where('examId', isEqualTo: examId).get();

        final resultDocs = resultsSnapshot.docs;

        // 2. Chunk and batch delete the exam results
        // We use 490 to stay safely under the 500 Firestore batch limit
        const int chunkSize = 490;

        for (int i = 0; i < resultDocs.length; i += chunkSize) {
          final batch = firestore.batch();

          int end = (i + chunkSize < resultDocs.length) ? i + chunkSize : resultDocs.length;
          List<DocumentSnapshot> chunk = resultDocs.sublist(i, end);

          for (var doc in chunk) {
            batch.delete(doc.reference);
          }

          await batch.commit();
        }

        // 3. Delete the main exam document
        await dbRefs.onlineExamRef.doc(examId).delete();

        // 4. Update UI State
        allExams.removeWhere((e) => e.id == examId);
        updateDisplayItems();

        AppSnackbar.success(context, 'Exam and ${resultDocs.length} results deleted successfully');
      } catch (e) {
        debugPrint('Error deleting exam and results: $e');
        AppSnackbar.error(context, AppHelper.translate("failed_delete_exam_results"));
      } finally {
        isLoading.value = false; // Stop loading
      }
    }
  }
}
