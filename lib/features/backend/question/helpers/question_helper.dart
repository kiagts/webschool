import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/Get.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class QuestionHelper {
  static final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  static Future<List<QuestionGroupModel>> getQuestionGroupList(String authorId) async {
    QuerySnapshot snapshot = await dbRefs.questionGroupRef.where('author_id', isEqualTo: authorId).get();
    List<QuestionGroupModel> qGList = await Future.wait(
      snapshot.docs.map((doc) async {
        await Future.delayed(const Duration(microseconds: 1));
        return QuestionGroupModel.fromFirestore(doc);
      }),
    );

    return qGList;
  }
}
