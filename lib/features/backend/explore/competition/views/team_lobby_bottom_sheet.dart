import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import '../controllers/team_lobby_controller.dart';

class TeamLobbyBottomSheet extends StatefulWidget {
  final String competitionId;
  final String participantId;

  const TeamLobbyBottomSheet({
    super.key,
    required this.competitionId,
    required this.participantId,
  });

  @override
  State<TeamLobbyBottomSheet> createState() => _TeamLobbyBottomSheetState();
}

class _TeamLobbyBottomSheetState extends State<TeamLobbyBottomSheet> {
  late final TeamLobbyController controller;
  late final String controllerTag;

  @override
  void initState() {
    super.initState();
    // Membuat tag unik berdasarkan ID
    controllerTag = 'team_${widget.competitionId}_${widget.participantId}';

    // Inisialisasi secara ketat di initState
    controller = Get.put(
      TeamLobbyController(
        competitionId: widget.competitionId,
        participantId: widget.participantId,
      ),
      tag: controllerTag,
    );
  }

  @override
  void dispose() {
    // Memaksa pembersihan memori saat BottomSheet ditarik turun/ditutup
    Get.delete<TeamLobbyController>(tag: controllerTag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = const Color(0xFF6A82FB);

    return Container(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        top: 24,
        left: 24,
        right: 24,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(Remix.team_line, color: primaryColor, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                'SQUAD DEPLOYMENT',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // --- JOIN SQUAD ---
          Text(
            'JOIN EXISTING SQUAD',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor, letterSpacing: 1.0),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller.joinCodeController,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 6,
                  decoration: InputDecoration(
                    counterText: "",
                    hintText: "Enter 6-Digit Code",
                    hintStyle: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor),
                    filled: true,
                    fillColor: isDark ? Colors.black.withOpacity(0.2) : Colors.grey.shade100,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Obx(
                () => ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: controller.isLoading.value ? null : () => controller.joinTeam(context),
                  child: controller.isLoading.value ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('JOIN', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                ),
              ),
            ],
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Divider(height: 1),
          ),

          // --- CREATE SQUAD ---
          Text(
            'CREATE NEW SQUAD',
            style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor, letterSpacing: 1.0),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: primaryColor,
                padding: const EdgeInsets.symmetric(vertical: 14),
                side: BorderSide(color: primaryColor.withOpacity(0.5)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Remix.add_circle_line, size: 18),
              label: const Text('GENERATE SQUAD CODE', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
              onPressed: () => controller.createTeam(context),
            ),
          ),
        ],
      ),
    );
  }
}
