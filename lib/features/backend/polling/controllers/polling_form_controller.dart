import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/models/polling/polling_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/app_service.dart';
import 'package:uuid/uuid.dart';

class CandidateInputData {
  String id;
  TextEditingController nameCtrl = TextEditingController();
  TextEditingController descCtrl = TextEditingController();
  Rx<String> imageUrl = ''.obs;
  Rxn<XFile> imageFile = Rxn<XFile>();
  int voteCount = 0;

  CandidateInputData({required this.id});
}

class PollingFormController extends GetxController {
  final PollingModel? pollingData;
  PollingFormController({this.pollingData});

  final dbRefs = Get.find<FirestoreReferences>();
  GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();

  TextEditingController titleController = TextEditingController();
  TextEditingController descriptionController = TextEditingController();
  TextEditingController tokenController = TextEditingController();

  final bannerImageUrl = ''.obs;
  final bannerImageFile = Rxn<XFile>();

  final startDate = Rxn<Timestamp>();
  final endDate = Rxn<Timestamp>();
  final countedAt = Rxn<Timestamp>();
  final status = Rx<PollingStatus>(PollingStatus.draft);

  final candidates = <CandidateInputData>[].obs;

  final firstLoading = RxBool(true);
  final isLoading = RxBool(false);
  final Uuid uuid = const Uuid();

  @override
  void onInit() {
    super.onInit();
    initData();
  }

  void initData() {
    if (pollingData != null) {
      titleController.text = pollingData!.title ?? '';
      descriptionController.text = pollingData!.description ?? '';
      tokenController.text = pollingData!.token ?? '';
      bannerImageUrl.value = pollingData!.bannerImage ?? '';
      startDate.value = pollingData!.startDate;
      endDate.value = pollingData!.endDate;
      countedAt.value = pollingData!.countedAt;
      status.value = pollingData!.status ?? PollingStatus.draft;

      if (pollingData!.options != null) {
        for (var opt in pollingData!.options!) {
          var cand = CandidateInputData(id: opt.id);
          cand.nameCtrl.text = opt.name;
          cand.descCtrl.text = opt.description ?? '';
          cand.imageUrl.value = opt.image ?? '';
          cand.voteCount = opt.voteCount;
          candidates.add(cand);
        }
      }
    } else {
      generateToken();
      addCandidate();
      addCandidate();
    }
    firstLoading.value = false;
  }

  void generateToken() {
    tokenController.text = AppHelper.generateRandomUppercaseString(6);
  }

  void addCandidate() {
    candidates.add(CandidateInputData(id: uuid.v4()));
  }

  void removeCandidate(int index, BuildContext context) {
    if (candidates.length > 2) {
      candidates.removeAt(index);
    } else {
      AppSnackbar.warning(context, 'Minimal 2 opsi/kandidat diperlukan.');
    }
  }

  Future<void> save({required BuildContext context}) async {
    if (isLoading.value) return;
    if (!formKey.currentState!.validate()) {
      AppSnackbar.error(context, 'Harap isi semua field yang wajib.');
      return;
    }

    bool hasEmptyCandidate = candidates.any((c) => c.nameCtrl.text.trim().isEmpty);
    if (hasEmptyCandidate) {
      AppSnackbar.error(context, 'Nama kandidat tidak boleh kosong.');
      return;
    }

    isLoading.value = true;
    DocumentReference ref = dbRefs.pollingRef.doc(pollingData?.id);

    try {
      String finalBannerUrl = bannerImageUrl.value;
      if (bannerImageFile.value != null) {
        String fileName = 'banner_${uuid.v4()}';
        String uploadPath = '${dbRefs.schoolId}/polling/${ref.id}/$fileName.jpg';
        TaskSnapshot? uploadTask = await StorageService.uploadFile(file: bannerImageFile.value!, path: uploadPath, contentType: 'image/jpeg');
        if (uploadTask != null) {
          finalBannerUrl = await uploadTask.ref.getDownloadURL();
        }
      }

      List<PollingOption> finalOptions = [];
      for (var cand in candidates) {
        String finalImageUrl = cand.imageUrl.value;
        if (cand.imageFile.value != null) {
          String fileName = uuid.v4();
          String uploadPath = '${dbRefs.schoolId}/polling/${ref.id}/$fileName.jpg';
          TaskSnapshot? uploadTask = await StorageService.uploadFile(file: cand.imageFile.value!, path: uploadPath, contentType: 'image/jpeg');
          if (uploadTask != null) {
            finalImageUrl = await uploadTask.ref.getDownloadURL();
          }
        }

        finalOptions.add(
          PollingOption(
            id: cand.id,
            name: cand.nameCtrl.text.trim(),
            description: cand.descCtrl.text.trim(),
            image: finalImageUrl.isNotEmpty ? finalImageUrl : null,
            voteCount: cand.voteCount,
          ),
        );
      }

      // --- LOGIKA RESET COUNTED AT ---
      Timestamp? finalCountedAt = countedAt.value;

      // Jika statusnya bukan Completed, kita paksa countedAt menjadi null
      if (status.value != PollingStatus.completed) {
        finalCountedAt = null;
      } else {
        // Jika Completed dan belum disetel, setel ke waktu internet sekarang
        if (finalCountedAt == null) {
          DateTime? netTime = await AppService.getInternetTime();
          finalCountedAt = Timestamp.fromDate(netTime ?? DateTime.now());
        }
      }

      PollingModel dataToSave = PollingModel(
        id: ref.id,
        title: titleController.text.trim(),
        description: descriptionController.text.trim(),
        bannerImage: finalBannerUrl.isNotEmpty ? finalBannerUrl : null,
        token: tokenController.text.trim(),
        startDate: startDate.value,
        endDate: endDate.value,
        status: status.value,
        countedAt: finalCountedAt,
        options: finalOptions,
        createdAt: pollingData == null ? Timestamp.now() : pollingData!.createdAt,
        createdBy: pollingData?.createdBy,
      );

      if (pollingData == null) {
        await ref.set(dataToSave.toFirestore());
        if (context.mounted) {
          AppSnackbar.success(context, 'Polling berhasil dibuat.');
          Navigator.pop(context, true);
        }
      } else {
        // Menimpa nilai termasuk yang null agar countedAt terhapus sempurna dari db
        await ref.set(dataToSave.toFirestore(), SetOptions(merge: false));
        if (context.mounted) {
          AppSnackbar.success(context, 'Polling berhasil diperbarui.');
          Navigator.pop(context, true);
        }
      }
    } catch (e) {
      debugPrint('Error saving polling: $e');
      if (context.mounted) AppSnackbar.error(context, 'Gagal menyimpan polling.');
    } finally {
      isLoading.value = false;
    }
  }
}
