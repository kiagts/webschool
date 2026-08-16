import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import '../controllers/competition_room_management_controller.dart';

class CompetitionRoomManagementScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;

  const CompetitionRoomManagementScreen({
    super.key,
    required this.competitionId,
    required this.stageId,
  });

  @override
  State<CompetitionRoomManagementScreen> createState() => _CompetitionRoomManagementScreenState();
}

class _CompetitionRoomManagementScreenState extends State<CompetitionRoomManagementScreen> {
  late final CompetitionRoomManagementController controller;

  final Color _primaryColor = const Color(0xFF6A82FB);
  final Color _accentColor = const Color(0xFFE56A63);

  @override
  void initState() {
    super.initState();
    controller = Get.put(
      CompetitionRoomManagementController(competitionId: widget.competitionId, stageId: widget.stageId),
      tag: 'room_mgmt_${widget.stageId}',
    );
  }

  @override
  void dispose() {
    Get.delete<CompetitionRoomManagementController>(tag: 'room_mgmt_${widget.stageId}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF18181B) : const Color(0xFFF9FAFB);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: isDark ? Colors.white : Colors.black87),
        title: Text(
          'ARENA MANAGEMENT',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, letterSpacing: 1.5, color: isDark ? Colors.white : Colors.black87),
        ),
      ),
      body: StreamBuilder<List<StageRoomModel>>(
        stream: controller.getRoomsStream(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: LoadingAnimationWidget());
          }

          if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          }

          final rooms = snapshot.data ?? [];

          if (rooms.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Remix.radar_line, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                  const SizedBox(height: 16),
                  Text('Tidak ada aktivitas di Arena.', style: TextStyle(color: Theme.of(context).disabledColor)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: rooms.length,
            itemBuilder: (context, index) {
              final room = rooms[index];
              return _buildRoomCard(room, isDark);
            },
          );
        },
      ),
    );
  }

  Widget _buildRoomCard(StageRoomModel room, bool isDark) {
    final participantCount = room.participants?.length ?? 0;
    final capacity = room.roomCapacity ?? 2;

    final regStatus = room.registrationStatus ?? RoomRegistrationStatus.open;
    final gameStatus = room.status ?? RoomStatus.waiting;

    Color regColor;
    switch (regStatus) {
      case RoomRegistrationStatus.open:
        regColor = const Color(0xFF10B981);
        break;
      case RoomRegistrationStatus.locked:
        regColor = const Color(0xFFF59E0B);
        break;
      case RoomRegistrationStatus.approved:
        regColor = _primaryColor;
        break;
    }

    Color gameColor;
    switch (gameStatus) {
      case RoomStatus.waiting:
        gameColor = Colors.grey;
        break;
      case RoomStatus.playing:
        gameColor = _accentColor;
        break;
      case RoomStatus.finished:
        gameColor = const Color(0xFF10B981);
        break;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF27272A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: isDark ? Colors.white12 : Colors.black12),
        boxShadow: [
          if (!isDark) BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 10, offset: const Offset(0, 4)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: _accentColor.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(Remix.sword_line, color: _accentColor, size: 20),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        room.roomName ?? 'Unknown Arena',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'ID: ${room.id}',
                        style: TextStyle(fontSize: 10, fontFamily: 'monospace', color: Theme.of(context).disabledColor),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(Remix.user_location_fill, size: 14, color: Theme.of(context).disabledColor),
                          const SizedBox(width: 6),
                          Text(
                            '$participantCount / $capacity Entities',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _buildBadge(regStatus.name.toUpperCase(), regColor, isOutlined: true),
                    const SizedBox(height: 6),
                    _buildBadge(gameStatus.name.toUpperCase(), gameColor),
                  ],
                ),
              ],
            ),
          ),

          if (room.participants != null && room.participants!.isNotEmpty) ...[
            Divider(height: 1, color: isDark ? Colors.white12 : Colors.black12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: isDark ? Colors.black12 : const Color(0xFFF9FAFB),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: room.participants!
                    .map(
                      (p) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Container(
                              width: 6,
                              height: 6,
                              decoration: BoxDecoration(shape: BoxShape.circle, color: p.status == RoomParticipantStatus.ready ? _primaryColor : _accentColor),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                p.name ?? 'Unknown',
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: isDark ? Colors.white70 : Colors.black87),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              '${p.score ?? 0} PTS',
                              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Theme.of(context).disabledColor),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],

          Divider(height: 1, color: isDark ? Colors.white12 : Colors.black12),

          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    _buildRegActionBtn('OPEN', RoomRegistrationStatus.open, regStatus, room.id!),
                    const SizedBox(width: 6),
                    _buildRegActionBtn('LOCK', RoomRegistrationStatus.locked, regStatus, room.id!),
                    const SizedBox(width: 6),
                    _buildRegActionBtn('APPROVE', RoomRegistrationStatus.approved, regStatus, room.id!, isPrimary: true),
                  ],
                ),
                if (gameStatus == RoomStatus.waiting)
                  IconButton(
                    tooltip: 'Force Start Match',
                    icon: Icon(Remix.play_fill, color: _accentColor),
                    onPressed: () => _confirmForceStart(room.id!),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBadge(String label, Color color, {bool isOutlined = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: isOutlined ? Colors.transparent : color.withOpacity(0.15),
        border: Border.all(color: isOutlined ? color : Colors.transparent),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 9, fontWeight: FontWeight.w900, color: color),
      ),
    );
  }

  Widget _buildRegActionBtn(String label, RoomRegistrationStatus targetStatus, RoomRegistrationStatus currentStatus, String roomId, {bool isPrimary = false}) {
    final isActive = currentStatus == targetStatus;

    return Obx(() {
      final isProcessing = controller.isLoading.value;
      return InkWell(
        onTap: (isActive || isProcessing) ? null : () => _confirmRegUpdate(roomId, targetStatus),
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isActive ? (isPrimary ? _primaryColor : Colors.grey.shade400) : Colors.transparent,
            border: Border.all(color: isActive ? Colors.transparent : (isPrimary ? _primaryColor : Theme.of(context).dividerColor)),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w800,
              color: isActive ? Colors.white : (isPrimary ? _primaryColor : Theme.of(context).colorScheme.onSurface),
            ),
          ),
        ),
      );
    });
  }

  void _confirmRegUpdate(String roomId, RoomRegistrationStatus newStatus) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Update Gate Access', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        content: Text('Ubah akses masuk arena ini menjadi ${newStatus.name.toUpperCase()}?', style: const TextStyle(fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _primaryColor, elevation: 0),
            onPressed: () {
              Navigator.pop(ctx);
              // 🔹 Memanggil dengan "context" layar murni
              controller.updateRoomRegistrationStatus(context, roomId, newStatus);
            },
            child: const Text('Konfirmasi', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _confirmForceStart(String roomId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Remix.alert_fill, color: _accentColor),
            const SizedBox(width: 8),
            const Text('FORCE START', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
          ],
        ),
        content: const Text('Apakah Anda yakin ingin memulai pertandingan secara paksa? Semua peserta di dalam akan langsung diterjunkan.', style: TextStyle(fontSize: 13)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: _accentColor, elevation: 0),
            onPressed: () {
              Navigator.pop(ctx);
              // 🔹 Memanggil dengan "context" layar murni
              controller.forceStartRoom(context, roomId);
            },
            child: const Text('Mulai Sekarang', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
