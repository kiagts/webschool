import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import '../controllers/room_lobby_controller.dart';

class RoomLobbyBottomSheet extends StatefulWidget {
  final String competitionId;
  final String stageId;
  final String participantId;

  const RoomLobbyBottomSheet({
    super.key,
    required this.competitionId,
    required this.stageId,
    required this.participantId,
  });

  @override
  State<RoomLobbyBottomSheet> createState() => _RoomLobbyBottomSheetState();
}

class _RoomLobbyBottomSheetState extends State<RoomLobbyBottomSheet> {
  late final RoomLobbyController controller;
  late final String controllerTag;

  @override
  void initState() {
    super.initState();
    controllerTag = 'room_${widget.stageId}_${widget.participantId}';

    controller = Get.put(
      RoomLobbyController(
        competitionId: widget.competitionId,
        stageId: widget.stageId,
        participantId: widget.participantId,
      ),
      tag: controllerTag,
    );
  }

  @override
  void dispose() {
    Get.delete<RoomLobbyController>(tag: controllerTag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = const Color(0xFFE56A63); // Soft Red untuk Arena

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
                child: Icon(Remix.sword_line, color: primaryColor, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                'ARENA DEPLOYMENT',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: isDark ? Colors.white : Colors.black87),
              ),
            ],
          ),
          const SizedBox(height: 24),

          Text(
            'JOIN EXISTING ARENA',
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
                  onPressed: controller.isLoading.value ? null : () => controller.joinRoom(context),
                  child: controller.isLoading.value ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('JOIN', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
                ),
              ),
            ],
          ),

          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Divider(height: 1),
          ),

          Text(
            'CREATE NEW ARENA',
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
              label: const Text('GENERATE ARENA CODE', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12)),
              onPressed: () => controller.createRoom(context),
            ),
          ),
        ],
      ),
    );
  }
}
