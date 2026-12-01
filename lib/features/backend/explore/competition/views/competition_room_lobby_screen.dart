import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../controllers/competition_room_lobby_controller.dart';

class CompetitionRoomLobbyScreen extends StatefulWidget {
  final String competitionId;
  final String stageId;
  final String participantId;

  const CompetitionRoomLobbyScreen({
    super.key,
    required this.competitionId,
    required this.stageId,
    required this.participantId,
  });

  @override
  State<CompetitionRoomLobbyScreen> createState() => _CompetitionRoomLobbyScreenState();
}

class _CompetitionRoomLobbyScreenState extends State<CompetitionRoomLobbyScreen> {
  late final CompetitionRoomLobbyController controller;
  late final String controllerTag;

  final Color _accentColor = const Color(0xFFE56A63);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => _isDark ? const Color(0xFF262837) : Colors.white;
  Color get _scaffoldBg => _isDark ? const Color(0xFF1A1C28) : const Color(0xFFF4F7FC);
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface; // 🔹 PERBAIKAN: _textMain ditambahkan

  @override
  void initState() {
    super.initState();
    controllerTag = 'room_lobby_${widget.stageId}_${widget.participantId}';
    controller = Get.put(
      CompetitionRoomLobbyController(
        competitionId: widget.competitionId,
        stageId: widget.stageId,
        participantId: widget.participantId,
      ),
      tag: controllerTag,
    );
  }

  @override
  void dispose() {
    Get.delete<CompetitionRoomLobbyController>(tag: controllerTag);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = ResponsiveBuilder.isDesktop(context);

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        iconTheme: IconThemeData(color: _isDark ? Colors.white : Colors.black87),
        leading: IconButton(
          icon: const Icon(Remix.arrow_left_s_line, size: 22),
          onPressed: () => context.pop(),
        ),
        title: Text(
          AppHelper.translate("arena_deployment"),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, letterSpacing: 1.5, color: _isDark ? Colors.white : Colors.black87),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [if (isDesktop && !_isDark) BoxShadow(color: _accentColor.withOpacity(0.05), blurRadius: 30, offset: const Offset(0, 10))],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 32),
                    _buildJoinCodeSection(),
                    const SizedBox(height: 32),
                    Text(
                      AppHelper.translate("available_arenas"),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor, letterSpacing: 1.0),
                    ),
                    const SizedBox(height: 12),
                    _buildArenaListSection(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _accentColor.withOpacity(0.1),
            border: Border.all(color: _accentColor.withOpacity(0.2), width: 1.5),
            boxShadow: [BoxShadow(color: _accentColor.withOpacity(0.15), blurRadius: 20, spreadRadius: 2)],
          ),
          child: Icon(Remix.radar_line, color: _accentColor.withOpacity(0.8), size: 28),
        ),
        const SizedBox(height: 16),
        Text(
          AppHelper.translate("arena_selection"),
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, letterSpacing: -0.3),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Pilih Arena yang tersedia di bawah ini, atau masukkan 6-Digit Kode Arena secara manual untuk bergabung ke dalam pertempuran.',
          style: TextStyle(fontSize: 12, color: Theme.of(context).disabledColor, height: 1.5),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildJoinCodeSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF9FAFB),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            AppHelper.translate("join_via_code"),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              color: _accentColor,
              letterSpacing: 1.0,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller.joinCodeController,
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 6,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16, letterSpacing: 2.0),
                  decoration: InputDecoration(
                    counterText: "",
                    hintText: "XXXXXX",
                    hintStyle: TextStyle(fontSize: 14, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500, letterSpacing: 1.0),
                    filled: true,
                    fillColor: _cardBg,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: _borderColor),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: _borderColor),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: _accentColor.withOpacity(0.5)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Obx(
                () => ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _accentColor,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: controller.isLoading.value ? null : () => controller.joinRoom(context),
                  child: controller.isLoading.value ? LoadingAnimationWidget() : const Icon(Remix.arrow_right_line, size: 20),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildArenaListSection() {
    return StreamBuilder<List<StageRoomModel>>(
      stream: controller.getAvailableRoomsStream(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Padding(padding: EdgeInsets.all(24.0), child: LoadingAnimationWidget()),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(AppHelper.translate("failed_load_arena_list"), style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 12)),
          );
        }

        final rooms = snapshot.data ?? [];

        if (rooms.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
            decoration: BoxDecoration(
              color: _isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF9FAFB),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _borderColor), // 🔹 PERBAIKAN: Menghapus style BorderStyle.dash
            ),
            child: Column(
              children: [
                Icon(Remix.radar_line, size: 48, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                const SizedBox(height: 16),
                Text(
                  AppHelper.translate("no_open_arenas"),
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
                ),
                const SizedBox(height: 8),
                Text(
                  AppHelper.translate("wait_admin_generate_arena"),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, height: 1.5),
                ),
              ],
            ),
          );
        }

        return ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: rooms.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final room = rooms[index];
            final capacity = room.roomCapacity ?? 2;
            final currentCount = room.participants?.length ?? 0;
            final isFull = currentCount >= capacity;

            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _borderColor),
                boxShadow: [if (!_isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _accentColor.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Remix.sword_fill, color: _accentColor, size: 20),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          room.roomName ?? 'Arena ${room.id}',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _textMain),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Remix.group_line, size: 12, color: Theme.of(context).disabledColor),
                            const SizedBox(width: 4),
                            Text(
                              '$currentCount / $capacity Entities',
                              style: TextStyle(fontSize: 11, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Obx(
                    () => ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isFull ? Theme.of(context).disabledColor.withOpacity(0.2) : _accentColor,
                        foregroundColor: isFull ? Theme.of(context).disabledColor : Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 0),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: (isFull || controller.isLoading.value) ? null : () => controller.joinRoom(context, targetRoomId: room.id),
                      child: Text(isFull ? 'FULL' : 'JOIN', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
