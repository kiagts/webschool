import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:audioplayers/audioplayers.dart'; // IMPORT AUDIOPLAYERS
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/polling/polling_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

enum VoteStatus { selecting, submitting, success }

class PollingVoteController extends GetxController {
  final BuildContext context;
  final String pollingId;
  PollingVoteController({required this.context, required this.pollingId});

  final dbRefs = Get.find<FirestoreReferences>();
  MobileScannerController cameraController = MobileScannerController(detectionSpeed: DetectionSpeed.normal, facing: CameraFacing.front);

  // Audio Player untuk Beep
  final AudioPlayer _audioPlayer = AudioPlayer();

  final pollingData = Rxn<PollingModel>();
  final isLoading = true.obs;
  final isProcessing = false.obs;

  final isCachingVoters = true.obs;
  final cachedVotersMap = <String, String>{}.obs;

  StreamSubscription? _pollingSubscription;

  String? currentStudentId;
  String? currentStudentName;

  final selectedOptionId = Rxn<String>();
  final voteStatus = VoteStatus.selecting.obs;

  @override
  void onInit() {
    super.onInit();
    _audioPlayer.setReleaseMode(ReleaseMode.stop); // Set Audio Player
    _initData();
    _cacheUsersData();
  }

  @override
  void onClose() {
    _pollingSubscription?.cancel();
    cameraController.dispose();
    _audioPlayer.dispose(); // Dispose Audio Player
    super.onClose();
  }

  // --- AUDIO BEEP LOGIC ---
  Future<void> _playBeep({bool isSuccess = true}) async {
    try {
      await _audioPlayer.stop();
      final sourcePath = isSuccess ? 'audio/success_beep.mp3' : 'audio/error_beep.mp3';
      await _audioPlayer.play(AssetSource(sourcePath));
    } catch (e) {
      debugPrint("Gagal memutar audio: $e");
    }
  }

  void _initData() {
    isLoading.value = true;
    _pollingSubscription = dbRefs.pollingRef.doc(pollingId).snapshots().listen((snapshot) {
      if (snapshot.exists) {
        pollingData.value = PollingModel.fromFirestore(snapshot);
      }
      isLoading.value = false;
    });
  }

  Future<void> _cacheUsersData() async {
    isCachingVoters.value = true;
    try {
      final querySnapshot = await FirebaseFirestore.instance.collection('users').where('schoolId', isEqualTo: dbRefs.schoolId.value).where('status', isEqualTo: 'active').get();

      for (var doc in querySnapshot.docs) {
        final data = doc.data();
        cachedVotersMap[doc.id] = data['name'] ?? 'Siswa (Tanpa Nama)';
      }
      debugPrint("Berhasil cache ${cachedVotersMap.length} pemilih aktif.");
    } catch (e) {
      debugPrint("Error caching users: $e");
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_load_voter_data"));
    } finally {
      isCachingVoters.value = false;
    }
  }

  void switchScannerCamera() {
    cameraController.switchCamera();
  }

  void processBarcode(String scannedId) async {
    if (isProcessing.value || isCachingVoters.value) return;

    isProcessing.value = true;
    cameraController.stop();

    try {
      if (!cachedVotersMap.containsKey(scannedId)) {
        _playBeep(isSuccess: false); // Error Beep
        AppSnackbar.error(context, "ID tidak ditemukan atau status siswa tidak aktif.");
        _resumeScanner();
        return;
      }

      final docRef = dbRefs.pollingRef.doc(pollingId).collection('voters').doc(scannedId);
      final docSnapshot = await docRef.get();

      if (docSnapshot.exists) {
        _playBeep(isSuccess: false); // Error Beep
        AppSnackbar.warning(context, "Siswa ini sudah pernah memberikan suara!");
        _resumeScanner();
      } else {
        _playBeep(isSuccess: true); // Success Beep
        currentStudentName = cachedVotersMap[scannedId];
        currentStudentId = scannedId;
        _showVoteDialog();
      }
    } catch (e) {
      debugPrint("Error validating voter: $e");
      _playBeep(isSuccess: false); // Error Beep
      AppSnackbar.error(context, AppHelper.translate("failed_to_verify_id"));
      _resumeScanner();
    }
  }

  void _resumeScanner() {
    currentStudentId = null;
    currentStudentName = null;
    selectedOptionId.value = null;
    voteStatus.value = VoteStatus.selecting;
    isProcessing.value = false;
    cameraController.start();
  }

  // --- FLAT & CLEAN VOTE DIALOG ---
  void _showVoteDialog() {
    final polling = pollingData.value;
    if (polling == null || polling.options == null || polling.options!.isEmpty) {
      AppSnackbar.error(context, "Opsi pemilihan belum tersedia.");
      _resumeScanner();
      return;
    }

    selectedOptionId.value = null;
    voteStatus.value = VoteStatus.selecting;

    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final Color primaryColor = const Color(0xFF2563EB);
    final Color successColor = const Color(0xFF10B981);
    final Color cardBg = Theme.of(context).cardColor;

    final Color textMain = isDark ? Colors.white : const Color(0xFF111827);
    final Color textSub = isDark ? Colors.white70 : const Color(0xFF6B7280);
    final Color borderColor = isDark ? const Color(0xFF374151) : const Color(0xFFE5E7EB);

    showGeneralDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withOpacity(0.4),
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, anim1, anim2) {
        return Scaffold(
          backgroundColor: Colors.transparent,
          body: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Container(
                    margin: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: cardBg,
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 40, spreadRadius: 5)],
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Obx(() {
                      return AnimatedSize(
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.easeInOutCubic,
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 300),
                          child: _buildDialogContent(ctx, polling.options!, primaryColor, successColor, cardBg, textMain, textSub, borderColor, isDark),
                        ),
                      );
                    }),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // --- ROUTER KONTEN DIALOG ---
  Widget _buildDialogContent(BuildContext dialogContext, List<PollingOption> options, Color primaryColor, Color successColor, Color cardBg, Color textMain, Color textSub, Color borderColor, bool isDark) {
    switch (voteStatus.value) {
      case VoteStatus.selecting:
        return _buildSelectingState(dialogContext, options, primaryColor, cardBg, textMain, textSub, borderColor, isDark);
      case VoteStatus.submitting:
        return _buildSubmittingState(primaryColor, textMain, textSub);
      case VoteStatus.success:
        return _buildSuccessState(successColor, textMain, textSub);
    }
  }

  // --- 1. STATE: SELECTING KANDIDAT ---
  Widget _buildSelectingState(BuildContext dialogContext, List<PollingOption> options, Color primaryColor, Color cardBg, Color textMain, Color textSub, Color borderColor, bool isDark) {
    return Column(
      key: const ValueKey('selecting'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Remix.shield_check_fill, color: primaryColor, size: 18),
                  const SizedBox(width: 8),
                  Text(
                    AppHelper.translate("identity_verified"),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: primaryColor, letterSpacing: 2.0),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                currentStudentName ?? "Pemilih",
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: textMain, letterSpacing: -0.5, height: 1.2),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 12),
              Text(
                AppHelper.translate("digital_ballot_touch_to_vote"),
                style: TextStyle(fontSize: 13, color: textSub),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),

        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(dialogContext).size.height * 0.5),
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              children: options.asMap().entries.map((entry) {
                int index = entry.key;
                PollingOption opt = entry.value;

                return Obx(() {
                  bool isSelected = selectedOptionId.value == opt.id;

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          selectedOptionId.value = opt.id;
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: isSelected ? primaryColor.withOpacity(0.05) : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isSelected ? primaryColor : borderColor,
                              width: isSelected ? 2.0 : 1.0,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 56,
                                height: 56,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(color: borderColor),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(11),
                                  child: ImageWidget(
                                    imageUrl: opt.image,
                                    width: 56,
                                    height: 56,
                                    bgColor: isDark ? Colors.white.withOpacity(0.05) : Colors.black.withOpacity(0.02),
                                    initialFontSize: 20,
                                    initial: AppHelper.getInitials(opt.name),
                                    borderRadius: 0,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 16),

                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      "PASLON 0${index + 1}",
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: textSub, letterSpacing: 1.0),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      opt.name,
                                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: textMain, letterSpacing: -0.3),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),

                              SizedBox(
                                width: 40,
                                height: 40,
                                child: Center(
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 200),
                                    transitionBuilder: (child, anim) => ScaleTransition(scale: anim, child: child),
                                    child: isSelected
                                        ? CustomPaint(
                                            key: const ValueKey(true),
                                            size: const Size(36, 36),
                                            painter: _CoblosNailPainter(primaryColor),
                                          )
                                        : Container(
                                            key: const ValueKey(false),
                                            width: 22,
                                            height: 22,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(color: borderColor, width: 2),
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                });
              }).toList(),
            ),
          ),
        ),

        Container(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Row(
            children: [
              Expanded(
                flex: 1,
                child: TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                    _resumeScanner();
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: Text(
                    AppHelper.translate("cancel_id"),
                    style: TextStyle(color: textSub, fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                flex: 2,
                child: Obx(() {
                  bool hasSelection = selectedOptionId.value != null;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    height: 54,
                    child: ElevatedButton(
                      onPressed: hasSelection ? () => _submitVote(dialogContext) : null,
                      style: ElevatedButton.styleFrom(
                        elevation: 0,
                        backgroundColor: primaryColor,
                        disabledBackgroundColor: primaryColor.withOpacity(0.1),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: Text(
                        hasSelection ? "OTORISASI PILIHAN" : "PILIH KANDIDAT",
                        style: TextStyle(color: hasSelection ? Colors.white : primaryColor.withOpacity(0.5), fontWeight: FontWeight.w800, fontSize: 12, letterSpacing: 1.0),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // --- 2. STATE: SUBMITTING ---
  Widget _buildSubmittingState(Color primaryColor, Color textMain, Color textSub) {
    return Container(
      key: const ValueKey('submitting'),
      padding: const EdgeInsets.all(48),
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LoadingAnimationWidget(),
          const SizedBox(height: 24),
          Text(
            AppHelper.translate("securing_vote"),
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: textMain),
          ),
          const SizedBox(height: 8),
          Text(
            AppHelper.translate("verifying_into_system"),
            style: TextStyle(fontSize: 12, color: textSub),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // --- 3. STATE: SUCCESS ---
  Widget _buildSuccessState(Color successColor, Color textMain, Color textSub) {
    return Container(
      key: const ValueKey('success'),
      padding: const EdgeInsets.all(48),
      width: double.infinity,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 600),
            curve: Curves.elasticOut,
            builder: (context, scale, child) {
              return Transform.scale(
                scale: scale,
                child: Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: successColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Remix.check_line, color: successColor, size: 64),
                ),
              );
            },
          ),
          const SizedBox(height: 32),
          Text(
            AppHelper.translate("valid_vote"),
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: successColor, letterSpacing: 2.0),
          ),
          const SizedBox(height: 12),
          Text(
            AppHelper.translate("thanks_for_participating_vote_counted"),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: textSub, height: 1.5),
          ),
        ],
      ),
    );
  }

  // --- SUBMIT VOTE TO FIREBASE (TRANSACTION) ---
  Future<void> _submitVote(BuildContext dialogContext) async {
    final sId = currentStudentId;
    final oId = selectedOptionId.value;

    if (sId == null || oId == null) {
      _playBeep(isSuccess: false); // Error Beep
      AppSnackbar.error(context, "Terjadi kesalahan. Data tidak lengkap.");
      Navigator.pop(dialogContext);
      _resumeScanner();
      return;
    }

    voteStatus.value = VoteStatus.submitting;

    try {
      final voterRef = dbRefs.pollingRef.doc(pollingId).collection('voters').doc(sId);
      final pollRef = dbRefs.pollingRef.doc(pollingId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final voterDoc = await transaction.get(voterRef);
        if (voterDoc.exists) {
          throw Exception("VOTER_EXISTS");
        }

        final pollDoc = await transaction.get(pollRef);
        if (!pollDoc.exists) {
          throw Exception("POLL_NOT_FOUND");
        }

        final pData = PollingModel.fromFirestore(pollDoc);
        final options = pData.options ?? [];

        int optIndex = options.indexWhere((o) => o.id == oId);
        if (optIndex == -1) throw Exception("OPTION_NOT_FOUND");

        final currentCount = options[optIndex].voteCount;
        options[optIndex] = PollingOption(
          id: options[optIndex].id,
          name: options[optIndex].name,
          description: options[optIndex].description,
          image: options[optIndex].image,
          voteCount: currentCount + 1,
        );

        final updatedData = pData.toFirestore();
        updatedData['options'] = options.map((e) => e.toMap()).toList();

        transaction.set(voterRef, {
          'votedAt': Timestamp.now(),
          'optionId': oId,
        });

        transaction.update(pollRef, updatedData);
      });

      if (context.mounted) {
        voteStatus.value = VoteStatus.success;

        Future.delayed(const Duration(milliseconds: 2500), () {
          if (context.mounted && Navigator.canPop(dialogContext)) {
            Navigator.pop(dialogContext);
          }
          _resumeScanner();
        });
      }
    } catch (e) {
      debugPrint("Error submit vote: $e");
      String msg = AppHelper.translate("failed_to_save_vote");
      if (e.toString().contains("VOTER_EXISTS")) msg = "Siswa ini sudah pernah memberikan suara!";

      _playBeep(isSuccess: false); // Error Beep
      AppSnackbar.error(context, msg);

      if (context.mounted && Navigator.canPop(dialogContext)) {
        Navigator.pop(dialogContext);
      }
      _resumeScanner();
    }
  }
}

// ============================================================================
// CUSTOM PAINTER: EFEK PAKU COBLOSAN KERTAS SUARA
// ============================================================================
class _CoblosNailPainter extends CustomPainter {
  final Color tintColor;
  _CoblosNailPainter(this.tintColor);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // 1. LUBANG KERTAS (Hitam / Gelap)
    final holePaint = Paint()
      ..color = const Color(0xFF1C1C1C)
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 5, holePaint);

    // 2. SOBEKAN KERTAS KECIL DI SEKITAR LUBANG
    final tearPaint = Paint()
      ..color = tintColor.withOpacity(0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    for (int i = 0; i < 5; i++) {
      double angle = (i * math.pi * 2) / 5;
      double dx = math.cos(angle);
      double dy = math.sin(angle);
      canvas.drawLine(
        center + Offset(dx * 4, dy * 4),
        center + Offset(dx * 9, dy * 9),
        tearPaint,
      );
    }

    // 3. BAYANGAN PAKU JATUH KE KERTAS
    final shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(center, center + const Offset(-6, 12), shadowPaint);

    // 4. BATANG PAKU
    final bodyPaint = Paint()
      ..color = const Color(0xFF94A3B8)
      ..style = PaintingStyle.fill;
    final Path bodyPath = Path();
    bodyPath.moveTo(center.dx - 1, center.dy + 1);
    bodyPath.lineTo(center.dx + 12, center.dy - 16);
    bodyPath.lineTo(center.dx + 6, center.dy - 20);
    bodyPath.close();
    canvas.drawPath(bodyPath, bodyPaint);

    // 5. KEPALA PAKU
    final headPaint = Paint()..color = const Color(0xFFCBD5E1);
    canvas.drawOval(
      Rect.fromCenter(center: center + const Offset(9, -18), width: 14, height: 6),
      headPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
