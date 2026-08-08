import 'dart:async';
import 'dart:ui';
import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:skulhub/models/polling/polling_model.dart';
import 'package:skulhub/models/polling/voting_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class PollingVoteController extends GetxController {
  final BuildContext context;
  final String pollingId;

  PollingVoteController({required this.context, required this.pollingId});

  final dbRefs = Get.find<FirestoreReferences>();
  final pollingData = Rxn<PollingModel>();
  final isLoading = true.obs;

  late MobileScannerController cameraController;
  final isProcessing = false.obs;
  final useFrontCamera = true.obs;

  final AudioPlayer _audioPlayer = AudioPlayer();
  final Map<String, Map<String, String>> userCache = {};

  String _lastScannedCode = '';
  DateTime? _lastScannedTime;

  @override
  void onInit() {
    super.onInit();
    _audioPlayer.setReleaseMode(ReleaseMode.stop);
    cameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: useFrontCamera.value ? CameraFacing.front : CameraFacing.back,
    );
    _initData();
  }

  @override
  void onClose() {
    cameraController.stop().whenComplete(() => cameraController.dispose());
    _audioPlayer.dispose();
    super.onClose();
  }

  Future<void> _initData() async {
    try {
      final doc = await dbRefs.pollingRef.doc(pollingId).get();
      if (doc.exists) pollingData.value = PollingModel.fromFirestore(doc);
      await _loadActiveUsersToCache();
    } catch (e) {
      debugPrint("Error init: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _loadActiveUsersToCache() async {
    try {
      QuerySnapshot userSnap = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('status', isEqualTo: 'active').get();
      for (var doc in userSnap.docs) {
        UserModel user = UserModel.fromFirestore(doc);
        if (user.id != null) {
          userCache[user.id!] = {'id': user.id!, 'name': user.name ?? 'Unknown User'};
        }
      }
    } catch (e) {
      debugPrint("Error cache: $e");
    }
  }

  void switchScannerCamera() {
    cameraController.switchCamera();
    useFrontCamera.value = !useFrontCamera.value;
  }

  Future<void> _playBeep({bool isSuccess = true}) async {
    try {
      await _audioPlayer.stop();
      final sourcePath = isSuccess ? 'audio/success_beep.mp3' : 'audio/error_beep.mp3';
      await _audioPlayer.play(AssetSource(sourcePath));
    } catch (_) {}
  }

  Future<void> processBarcode(String code) async {
    if (isProcessing.value || pollingData.value?.status != PollingStatus.active) return;

    final cleanedCode = code.trim();
    if (cleanedCode.isEmpty) return;

    final nowUtc = DateTime.now().toUtc();
    if (_lastScannedCode == cleanedCode && _lastScannedTime != null) {
      if (nowUtc.difference(_lastScannedTime!).inSeconds < 3) return;
    }
    _lastScannedCode = cleanedCode;
    _lastScannedTime = nowUtc;

    final userData = userCache[cleanedCode];
    if (userData == null) {
      _playBeep(isSuccess: false);
      if (context.mounted) AppSnackbar.error(context, "ID tidak dikenali atau tidak aktif.");
      return;
    }

    isProcessing.value = true;

    try {
      final voterDoc = await dbRefs.pollingVotersRef(pollingId: pollingId).doc(userData['id']).get();
      if (voterDoc.exists) {
        _playBeep(isSuccess: false);
        if (context.mounted) AppSnackbar.warning(context, "${userData['name']} sudah memilih.");
        isProcessing.value = false;
        return;
      }

      _playBeep(isSuccess: true);

      // Hentikan kamera sementara selama dialog terbuka agar tidak panas
      cameraController.stop();

      // Panggil Dialog Futuristik
      if (context.mounted) {
        _showFuturisticVoteDialog(userData);
      }
    } catch (e) {
      isProcessing.value = false;
    }
  }

  void _showFuturisticVoteDialog(Map<String, String> userData) {
    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.6),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, anim1, anim2) {
        return _FuturisticVotingDialog(
          userData: userData,
          options: pollingData.value?.options ?? [],
          onOptionSelected: (String selectedId) async {
            Navigator.pop(ctx);
            await _submitVoteTransaction(userData['id']!, selectedId);
          },
          onCancel: () {
            Navigator.pop(ctx);
            isProcessing.value = false;
            cameraController.start(); // Nyalakan kembali kamera
          },
        );
      },
      transitionBuilder: (ctx, anim1, anim2, child) {
        return BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 8 * anim1.value, sigmaY: 8 * anim1.value),
          child: Transform.scale(
            scale: Curves.easeOutBack.transform(anim1.value),
            child: Opacity(opacity: anim1.value, child: child),
          ),
        );
      },
    );
  }

  Future<void> _submitVoteTransaction(String userId, String selectedOptionId) async {
    final docRef = dbRefs.pollingRef.doc(pollingId);
    final voterRef = dbRefs.pollingVotersRef(pollingId: pollingId).doc(userId);

    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final pollingSnapshot = await transaction.get(docRef);
        final pData = PollingModel.fromFirestore(pollingSnapshot);

        List<Map<String, dynamic>> updatedOptions = [];
        for (var opt in (pData.options ?? [])) {
          var optMap = opt.toMap();
          if (opt.id == selectedOptionId) optMap['vote_count'] = opt.voteCount + 1;
          updatedOptions.add(optMap);
        }

        final voteRecord = VotingModel(
          id: userId,
          pollingId: pollingId,
          userId: userId,
          selectedOptionId: selectedOptionId,
          votedAt: Timestamp.now(),
        );

        transaction.set(voterRef, voteRecord.toFirestore());
        transaction.update(docRef, {'options': updatedOptions});
      });

      _playBeep(isSuccess: true);
      if (context.mounted) AppSnackbar.success(context, "Suara Anda berhasil masuk!");
    } catch (e) {
      _playBeep(isSuccess: false);
      if (context.mounted) AppSnackbar.error(context, "Gagal memproses suara.");
    } finally {
      isProcessing.value = false;
      cameraController.start(); // Nyalakan kamera kembali
    }
  }
}

// --- WIDGET DIALOG FUTURISTIK (MODERN GLOW) ---

class _FuturisticVotingDialog extends StatelessWidget {
  final Map<String, String> userData;
  final List<PollingOption> options;
  final Function(String) onOptionSelected;
  final VoidCallback onCancel;

  const _FuturisticVotingDialog({required this.userData, required this.options, required this.onOptionSelected, required this.onCancel});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: 600,
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.85),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.3), width: 1.5),
            boxShadow: [BoxShadow(color: Theme.of(context).primaryColor.withOpacity(0.15), blurRadius: 40, spreadRadius: 10)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(color: Theme.of(context).primaryColor.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.fingerprint, color: Theme.of(context).primaryColor, size: 20),
                    const SizedBox(width: 8),
                    Text(
                      "VERIFIED: ${userData['name']}",
                      style: TextStyle(color: Theme.of(context).primaryColor, fontWeight: FontWeight.bold, fontSize: 12, letterSpacing: 1.0),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const Text("Pilih Kandidat Anda", style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, letterSpacing: 1.0)),
              const SizedBox(height: 32),

              Wrap(
                spacing: 16,
                runSpacing: 16,
                alignment: WrapAlignment.center,
                children: options.map((opt) => _buildFuturisticCandidateCard(context, opt)).toList(),
              ),

              const SizedBox(height: 32),
              TextButton(
                onPressed: onCancel,
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12)),
                child: const Text(
                  "BATALKAN",
                  style: TextStyle(color: Colors.redAccent, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFuturisticCandidateCard(BuildContext context, PollingOption opt) {
    return GestureDetector(
      onTap: () => onOptionSelected(opt.id),
      child: Container(
        width: 140,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor.withOpacity(0.6),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.2)),
        ),
        child: Column(
          children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Theme.of(context).primaryColor.withOpacity(0.5), width: 2),
                image: opt.image != null ? DecorationImage(image: NetworkImage(opt.image!), fit: BoxFit.cover) : null,
              ),
              child: opt.image == null ? Icon(Icons.person, color: Theme.of(context).primaryColor) : null,
            ),
            const SizedBox(height: 12),
            Text(
              opt.name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
