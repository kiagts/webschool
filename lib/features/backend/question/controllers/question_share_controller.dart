import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/question/question_share_session_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class QuestionShareSenderController extends GetxController with WidgetsBindingObserver {
  static const Duration sessionTtl = Duration(minutes: 5);

  final String senderId;
  final String senderName;
  final String shareType;
  final String? sourceFolderId;
  final String? sourceFolderTitle;
  final List<String> questionIds;
  final String? samplePreview;

  QuestionShareSenderController({
    required this.senderId,
    required this.senderName,
    required this.shareType,
    this.sourceFolderId,
    this.sourceFolderTitle,
    required this.questionIds,
    this.samplePreview,
  });

  final FirestoreReferences _dbRefs = Get.find<FirestoreReferences>();

  final RxnString activeCode = RxnString();
  final Rxn<QuestionShareSessionModel> session = Rxn<QuestionShareSessionModel>();
  final RxBool isCreating = true.obs;
  final RxnString errorText = RxnString();
  final RxInt secondsLeft = sessionTtl.inSeconds.obs;
  final RxBool isExpired = false.obs;
  final RxBool closedByBackground = false.obs;

  StreamSubscription<DocumentSnapshot>? _sessionSub;
  Timer? _countdownTimer;

  String get formattedTimer {
    final sec = secondsLeft.value;
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String get formattedSpacedCode {
    final code = activeCode.value ?? '------';
    if (code.length != 6) return code;
    return '${code.substring(0, 3)}  ${code.substring(3)}';
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    createSession();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Jika user menekan Home, pindah tab/app, atau menutup paksa aplikasi -> langsung hapus sesi di Firestore
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden || state == AppLifecycleState.detached) {
      final currentStatus = session.value?.status;
      if (activeCode.value != null && currentStatus != 'completed') {
        _stopTimersAndListeners();
        cleanupSessionDoc();
        closedByBackground.value = true;
        isExpired.value = true;
        secondsLeft.value = 0;
      }
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTimersAndListeners();
    cleanupSessionDoc();
    super.onClose();
  }

  void _stopTimersAndListeners() {
    _countdownTimer?.cancel();
    _countdownTimer = null;
    _sessionSub?.cancel();
    _sessionSub = null;
  }

  Future<void> cleanupSessionDoc() async {
    final code = activeCode.value;
    if (code == null || code.isEmpty) return;
    activeCode.value = null;
    try {
      await _dbRefs.questionShareSessionsRef.doc(code).delete();
    } catch (_) {}
  }

  static String _generateSixDigitCode() {
    final rng = Random.secure();
    return (100000 + rng.nextInt(900000)).toString();
  }

  Future<void> createSession() async {
    _stopTimersAndListeners();
    await cleanupSessionDoc();

    isCreating.value = true;
    errorText.value = null;
    session.value = null;
    closedByBackground.value = false;
    isExpired.value = false;

    try {
      String? chosenCode;
      for (int attempt = 0; attempt < 6; attempt++) {
        final candidate = _generateSixDigitCode();
        final existing = await _dbRefs.questionShareSessionsRef.doc(candidate).get();
        if (!existing.exists) {
          chosenCode = candidate;
          break;
        }
        final existingModel = QuestionShareSessionModel.fromFirestore(existing);
        if (existingModel.isExpired || existingModel.isTerminal) {
          chosenCode = candidate;
          break;
        }
      }

      if (chosenCode == null) {
        throw Exception('Gagal membuat kode unik, silakan coba lagi.');
      }

      final now = DateTime.now();
      final expires = now.add(sessionTtl);
      final newSession = QuestionShareSessionModel(
        code: chosenCode,
        senderId: senderId,
        senderName: senderName,
        shareType: shareType,
        sourceFolderId: sourceFolderId,
        sourceFolderTitle: sourceFolderTitle,
        questionIds: questionIds,
        questionCount: questionIds.length,
        samplePreview: samplePreview,
        status: 'waiting',
        createdAt: Timestamp.fromDate(now),
        expiresAt: Timestamp.fromDate(expires),
      );

      await _dbRefs.questionShareSessionsRef.doc(chosenCode).set(newSession.toFirestore());

      activeCode.value = chosenCode;
      session.value = newSession;
      secondsLeft.value = sessionTtl.inSeconds;
      isCreating.value = false;

      _sessionSub = _dbRefs.questionShareSessionsRef.doc(chosenCode).snapshots().listen((snap) {
        if (isClosed || !snap.exists) return;
        final updated = QuestionShareSessionModel.fromFirestore(snap);
        session.value = updated;
        if (updated.isTerminal) {
          _countdownTimer?.cancel();
          // Begitu selesai atau ditolak, hapus dokumen agar Firestore selalu bersih
          cleanupSessionDoc();
        }
      });

      _countdownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (isClosed) {
          timer.cancel();
          return;
        }
        final remaining = expires.difference(DateTime.now()).inSeconds;
        if (remaining <= 0) {
          timer.cancel();
          secondsLeft.value = 0;
          isExpired.value = true;
          if (session.value != null && !session.value!.isTerminal) {
            cleanupSessionDoc();
          }
        } else {
          secondsLeft.value = remaining;
        }
      });
    } catch (e) {
      isCreating.value = false;
      errorText.value = e.toString().replaceFirst('Exception: ', '');
    }
  }
}

class QuestionShareReceiverController extends GetxController with WidgetsBindingObserver {
  final QuestionGroupModel? currentActiveGroup;
  final Future<void> Function() onReceivedSuccess;

  QuestionShareReceiverController({
    required this.currentActiveGroup,
    required this.onReceivedSuccess,
  });

  final FirestoreReferences _dbRefs = Get.find<FirestoreReferences>();
  final TextEditingController codeCtrl = TextEditingController();

  final RxBool isChecking = false.obs;
  final RxBool isAccepting = false.obs;
  final RxBool createNewFolderFromSender = true.obs;
  final RxnString errorText = RxnString();
  final Rxn<QuestionShareSessionModel> connectedSession = Rxn<QuestionShareSessionModel>();

  StreamSubscription<DocumentSnapshot>? _sessionSub;

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Jika penerima keluar aplikasi saat masih preview (belum menerima), lepaskan klaim sesi
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden || state == AppLifecycleState.detached) {
      releaseIfPreviewing();
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _sessionSub?.cancel();
    releaseIfPreviewing();
    codeCtrl.dispose();
    super.onClose();
  }

  Future<void> releaseIfPreviewing() async {
    final current = connectedSession.value;
    final user = Get.find<UserController>().userData.value;
    if (current == null || user == null) return;
    if (current.status == 'previewing' && current.receiverId == user.id) {
      try {
        await _dbRefs.questionShareSessionsRef.doc(current.code).update({
          'status': 'waiting',
          'receiver_id': FieldValue.delete(),
          'receiver_name': FieldValue.delete(),
        });
      } catch (_) {}
    }
  }

  Future<void> connectWithCode() async {
    final code = codeCtrl.text.trim();
    if (code.length != 6) {
      errorText.value = 'Masukkan 6 digit kode sesi.';
      return;
    }

    final user = Get.find<UserController>().userData.value;
    if (user == null || user.id!.isEmpty) {
      errorText.value = 'Sesi pengguna tidak ditemukan.';
      return;
    }

    isChecking.value = true;
    errorText.value = null;

    try {
      final docRef = _dbRefs.questionShareSessionsRef.doc(code);

      final claimedSession = await FirebaseFirestore.instance.runTransaction<QuestionShareSessionModel>((tx) async {
        final snap = await tx.get(docRef);
        if (!snap.exists) {
          throw Exception('Kode tidak ditemukan. Pastikan kode 6 digit benar.');
        }

        final s = QuestionShareSessionModel.fromFirestore(snap);
        if (s.senderId == user.id) {
          throw Exception('Anda tidak dapat menerima soal dari kode Anda sendiri.');
        }
        if (s.isExpired || s.status == 'expired') {
          throw Exception('Kode ini sudah kedaluwarsa.');
        }
        if (s.status != 'waiting') {
          throw Exception('Kode sudah digunakan, dibatalkan, atau sedang dipakai penerima lain.');
        }

        tx.update(docRef, {
          'status': 'previewing',
          'receiver_id': user.id,
          'receiver_name': user.name ?? 'Guru',
        });

        return QuestionShareSessionModel(
          code: s.code,
          senderId: s.senderId,
          senderName: s.senderName,
          receiverId: user.id,
          receiverName: user.name ?? 'Guru',
          shareType: s.shareType,
          sourceFolderId: s.sourceFolderId,
          sourceFolderTitle: s.sourceFolderTitle,
          questionIds: s.questionIds,
          questionCount: s.questionCount,
          samplePreview: s.samplePreview,
          status: 'previewing',
          createdAt: s.createdAt,
          expiresAt: s.expiresAt,
        );
      });

      _sessionSub?.cancel();
      _sessionSub = docRef.snapshots().listen((snap) {
        if (isClosed) return;
        if (!snap.exists) {
          final current = connectedSession.value;
          if (current != null && current.status != 'completed' && !isAccepting.value) {
            connectedSession.value = QuestionShareSessionModel(
              code: current.code,
              senderId: current.senderId,
              senderName: current.senderName,
              receiverId: current.receiverId,
              receiverName: current.receiverName,
              shareType: current.shareType,
              sourceFolderId: current.sourceFolderId,
              sourceFolderTitle: current.sourceFolderTitle,
              questionIds: current.questionIds,
              questionCount: current.questionCount,
              samplePreview: current.samplePreview,
              status: 'cancelled',
              createdAt: current.createdAt,
              expiresAt: current.expiresAt,
            );
            errorText.value = 'Sesi dibatalkan atau sudah ditutup oleh pengirim.';
          }
          return;
        }
        final updated = QuestionShareSessionModel.fromFirestore(snap);
        connectedSession.value = updated;
        if (updated.status == 'cancelled') {
          errorText.value = 'Sesi dibatalkan oleh pengirim.';
        } else if (updated.status == 'expired' || updated.isExpired) {
          errorText.value = 'Waktu sesi habis.';
        }
      });

      connectedSession.value = claimedSession;
      createNewFolderFromSender.value = claimedSession.shareType == 'folder';
      isChecking.value = false;
    } catch (e) {
      isChecking.value = false;
      errorText.value = e.toString().replaceFirst('Exception: ', '');
    }
  }

  Future<void> rejectSession(BuildContext context) async {
    final current = connectedSession.value;
    if (current != null && current.status == 'previewing') {
      try {
        await _dbRefs.questionShareSessionsRef.doc(current.code).update({'status': 'rejected'});
      } catch (_) {}
      connectedSession.value = null;
    }
    if (context.mounted) Navigator.pop(context);
  }

  Future<void> acceptAndCopyQuestions(BuildContext context) async {
    final current = connectedSession.value;
    final user = Get.find<UserController>().userData.value;
    if (current == null || user == null || isAccepting.value) return;

    isAccepting.value = true;
    errorText.value = null;

    try {
      final sessionRef = _dbRefs.questionShareSessionsRef.doc(current.code);

      // 1. Kunci sesi secara atomik menjadi 'accepted' (anti double-click / duplikat)
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(sessionRef);
        if (!snap.exists) throw Exception('Sesi sudah ditutup oleh pengirim.');
        final latest = QuestionShareSessionModel.fromFirestore(snap);
        if (latest.isExpired || latest.status == 'expired') {
          throw Exception('Kode sesi sudah kedaluwarsa.');
        }
        if (latest.status == 'cancelled') {
          throw Exception('Sesi dibatalkan oleh pengirim.');
        }
        if (latest.status != 'previewing' || latest.receiverId != user.id) {
          throw Exception('Sesi sudah tidak valid.');
        }
        tx.update(sessionRef, {'status': 'accepted'});
      });

      // 2. Buat folder baru milik penerima (jika opsi aktif saat menerima folder)
      String? targetGroupId = currentActiveGroup?.id;
      if (current.shareType == 'folder' && createNewFolderFromSender.value) {
        final newGroupRef = _dbRefs.questionGroupRef.doc();
        final newGroup = QuestionGroupModel(
          id: newGroupRef.id,
          parentId: currentActiveGroup?.id,
          authorId: user.id,
          authorName: user.name,
          authorisedUsers: [user.id],
          title: current.sourceFolderTitle ?? 'Folder Diterima',
          createdAt: Timestamp.now(),
        );
        await newGroupRef.set(newGroup.toFirestore());
        targetGroupId = newGroup.id;
      }

      // 3. Ambil seluruh soal sumber dalam batch 30 (batas Firestore whereIn)
      final List<QuestionModel> sourceQuestions = [];
      const int whereInLimit = 30;
      for (int i = 0; i < current.questionIds.length; i += whereInLimit) {
        final end = (i + whereInLimit < current.questionIds.length) ? i + whereInLimit : current.questionIds.length;
        final chunkIds = current.questionIds.sublist(i, end);
        final snap = await _dbRefs.questionRef.where(FieldPath.documentId, whereIn: chunkIds).get();
        sourceQuestions.addAll(snap.docs.map((d) => QuestionModel.fromFirestore(d)));
      }

      // 4. Salin sebagai dokumen baru independen milik penerima (chunk 400 per Firestore batch)
      const int batchLimit = 400;
      for (int i = 0; i < sourceQuestions.length; i += batchLimit) {
        final end = (i + batchLimit < sourceQuestions.length) ? i + batchLimit : sourceQuestions.length;
        final chunk = sourceQuestions.sublist(i, end);
        final batch = FirebaseFirestore.instance.batch();
        for (final src in chunk) {
          final newRef = _dbRefs.questionRef.doc();
          final copied = src.copyWith(
            id: newRef.id,
            authorId: user.id,
            authorisedUsers: [user.id],
            groupId: targetGroupId,
            createdAt: Timestamp.now(),
          );
          final map = copied.toFirestore();
          map['group_id'] = targetGroupId;
          batch.set(newRef, map);
        }
        await batch.commit();
      }

      // 5. Tandai sesi selesai (pengirim langsung menerima status hijau & otomatis menghapus dokumen sesi)
      await sessionRef.update({'status': 'completed'});
      connectedSession.value = null;

      await onReceivedSuccess();
      if (context.mounted) {
        Navigator.pop(context);
        AppSnackbar.success(
          context,
          'Berhasil menerima ${sourceQuestions.length} soal dari ${current.senderName}.',
        );
      }
    } catch (e) {
      isAccepting.value = false;
      errorText.value = e.toString().replaceFirst('Exception: ', '');
    }
  }
}
