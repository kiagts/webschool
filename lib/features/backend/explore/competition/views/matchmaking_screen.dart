import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

// 🔹 Sesuaikan path controller di bawah ini jika diperlukan:
import '../controllers/matchmaking_controller.dart';

class MatchmakingScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;
  final String participantId;

  const MatchmakingScreen({
    super.key,
    required this.competitionId,
    required this.stageId,
    required this.participantId,
  });

  @override
  State<MatchmakingScreen> createState() => _MatchmakingScreenState();
}

class _MatchmakingScreenState extends State<MatchmakingScreen> {
  late final MatchmakingController controller;
  late final String controllerTag;

  @override
  void initState() {
    super.initState();

    // 🔹 1. Buat tag unik berdasarkan stage dan participant untuk isolasi memori
    controllerTag = 'match_${widget.stageId}_${widget.participantId}';

    // 🔹 2. Inisialisasi controller menggunakan tag
    controller = Get.put(
      MatchmakingController(
        competitionId: widget.competitionId,
        stageId: widget.stageId,
        participantId: widget.participantId,
      ),
      tag: controllerTag,
    );

    // 🔹 3. Listener yang memantau room. Jika status playing, pindah halaman
    ever(controller.currentRoom, (StageRoomModel? room) {
      if (room?.status == RoomStatus.playing) {
        if (mounted) {
          // Ganti rute sesuai konfigurasi GoRouter Anda
          context.pushReplacement('/competition-player/${widget.competitionId}/${widget.stageId}');
        }
      }
    });
  }

  @override
  void dispose() {
    // 🔹 4. Hancurkan controller secara spesifik saat layar ditutup/di-abort
    Get.delete<MatchmakingController>(tag: controllerTag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = const Color(0xFF6A82FB);

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF1A1C28) : const Color(0xFFF4F7FC),
      body: Center(
        child: Obx(() {
          final room = controller.currentRoom.value;

          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 🔹 Indikator Status (Loading / Error)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: primaryColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: controller.isError.value ? const Icon(Remix.error_warning_line, color: Color(0xFFE56A63), size: 48) : const LoadingAnimationWidget(),
              ),
              const SizedBox(height: 32),

              // 🔹 Judul
              Text(
                AppHelper.translate("live_matchmaking"),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87, letterSpacing: 1.5),
              ),
              const SizedBox(height: 12),

              // 🔹 Teks Pesan Status dari Controller
              Text(
                controller.matchmakingStatus.value,
                style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor),
                textAlign: TextAlign.center,
              ),

              // 🔹 Informasi Kapasitas Arena (Muncul jika terhubung ke room)
              if (room != null && !controller.isError.value) ...[
                const SizedBox(height: 48),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF262837) : Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: primaryColor.withOpacity(0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Remix.user_3_line, color: primaryColor, size: 18),
                      const SizedBox(width: 8),
                      Text(
                        '${(room.participants ?? []).length} / ${room.roomCapacity ?? 0}',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: primaryColor),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        AppHelper.translate("operatives_caps"),
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor),
                      ),
                    ],
                  ),
                ),
              ],

              // 🔹 Tombol Abort (Hanya muncul jika terjadi Error)
              // Jika Anda ingin tombol ini selalu muncul selama loading, hapus kondisi 'if' ini.
              if (controller.isError.value) ...[
                const SizedBox(height: 32),
                TextButton.icon(
                  onPressed: () => context.pop(), // Menggunakan GoRouter Pop untuk kembali ke Stage Detail
                  icon: const Icon(Remix.arrow_left_line, size: 16),
                  label: Text(AppHelper.translate("abort_mission"), style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                  style: TextButton.styleFrom(foregroundColor: const Color(0xFFE56A63)),
                ),
              ],
            ],
          );
        }),
      ),
    );
  }
}
