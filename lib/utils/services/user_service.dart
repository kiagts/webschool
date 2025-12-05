import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/teracher/teaching_assignment_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

class UserService {
  static final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  /// Fetch a single user by ID using FirebaseService
  static Future<UserModel?> getUserById(String id) async {
    return FirebaseService.getItemById<UserModel>(
      collectionRef: dbRefs.userRef,
      id: id,
      fromFirestore: UserModel.fromFirestore,
    );
  }

  static Future<UserModel?> getUserByEmail(String email) async {
    try {
      final querySnapshot = await dbRefs.userRef.where('email', isEqualTo: email).limit(1).get();
      if (querySnapshot.docs.isEmpty) {
        return null;
      }
      return UserModel.fromFirestore(querySnapshot.docs.first);
    } catch (e) {
      debugPrint('Error fetching user by email: $e');
      return null;
    }
  }

  /// Fetch multiple users by list of IDs using FirebaseService
  static Future<List<UserModel>> getUserByListId(List listId) async {
    return FirebaseService.getItemsByListId<UserModel>(
      collectionRef: dbRefs.userRef,
      listIds: listId,
      fromFirestore: UserModel.fromFirestore,
    );
  }

  /// Fetch users by role type
  static Future<List<UserModel>> getUserByType(String type) async {
    QuerySnapshot snapshot = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: type).get();
    List<UserModel> users = snapshot.docs.map((doc) {
      return UserModel.fromFirestore(doc);
    }).toList();
    return users;
  }

  /// Fetch students by class ID
  static Future<List<UserModel>> getStudentByClass(String classId) async {
    InstitutionSettingController setting = Get.find();
    List<UserModel> userList = [];

    Query query = dbRefs.studentAdmissionRef;
    query = query.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
    if (classId != '') query = query.where('classroom_id', isEqualTo: classId);
    QuerySnapshot querySnapshot = await query.get();

    List studentListId = [];

    var futureLoop = querySnapshot.docs.map((document) async {
      StudentAdmissionModel data = StudentAdmissionModel.fromFirestore(document);

      if (!studentListId.contains(data.userId)) {
        studentListId.add(data.userId);
      }
      await Future.delayed(const Duration(microseconds: 1));
    }).toList();
    await Future.wait(futureLoop);

    userList = await getUserByListId(studentListId); // Use the updated method

    return userList;
  }

  /// Fetch students by class ID
  static Future<List<UserModel>> getTeacherByClass(String classId) async {
    InstitutionSettingController setting = Get.find();
    List<UserModel> userList = [];

    Query query = dbRefs.teachingAssignmentRef;
    query = query.where('running_year', isEqualTo: setting.schoolSetting.value?.runningYear ?? fiEqualSafety);
    query = query.where('classroom_id', isEqualTo: classId);
    QuerySnapshot querySnapshot = await query.get();

    List teacherListId = [];

    var futureLoop = querySnapshot.docs.map((document) async {
      TeachingAssignmentModel data = TeachingAssignmentModel.fromFirestore(document);

      if (!teacherListId.contains(data.teacherId)) {
        teacherListId.add(data.teacherId);
      }
      await Future.delayed(const Duration(microseconds: 1));
    }).toList();
    await Future.wait(futureLoop);

    userList = await getUserByListId(teacherListId); // Use the updated method

    return userList;
  }
}
