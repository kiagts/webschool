import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/event/event_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart'; // Dibutuhkan untuk AppHelper.translate

class EventDetailScreen extends StatefulWidget {
  final EventModel event;

  const EventDetailScreen({super.key, required this.event});

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  // Futuristic Soft Palette (Sama persis dengan Study Program Detail)[cite: 13]
  final Color _primarySoft = const Color(0xFF5B8DEF);
  final Color _emeraldSoft = const Color(0xFF10B981);
  final Color _roseSoft = const Color(0xFFFB7185);

  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

  String _formatDate(Timestamp? timestamp) {
    if (timestamp == null) return 'N/A';
    return DateFormat('dd MMM yyyy').format(timestamp.toDate());
  }

  String _formatTime(Timestamp? timestamp) {
    if (timestamp == null) return '';
    return DateFormat('hh:mm a').format(timestamp.toDate());
  }

  @override
  Widget build(BuildContext context) {
    bool isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 16.0;
    final event = widget.event;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      // 1. APP BAR SEPERTI STUDY PROGRAM (Tidak terpotong Card Wrapper)[cite: 13]
      appBar: _buildCompactAppBar(),

      // 2. BODY DENGAN CARD WRAPPER[cite: 13]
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
              boxShadow: [
                if (isDesktop && !_isDark) BoxShadow(color: _primarySoft.withOpacity(0.1), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 1. Header (Badges & Title)
                          _buildHeaderSection(context, event),
                          const SizedBox(height: 24),

                          // 2. Image
                          if (event.image != null && event.image!.isNotEmpty) ...[
                            _buildImageSection(context, event.image!),
                            const SizedBox(height: 24),
                          ],

                          // 3. Timeline
                          _buildTimelineSection(context, event),
                          const SizedBox(height: 16),

                          // 4. Location
                          if (event.hasGeo) ...[
                            _buildLocationCard(context, event),
                            const SizedBox(height: 24),
                          ],

                          // 5. About
                          if (event.body.isNotEmpty) _buildAboutSection(context, event),

                          const SizedBox(height: 24),

                          // 6. Check-in Status
                          if (event.isCheckInAllowed) _buildAttendanceStatus(context),

                          const SizedBox(height: 40),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- APP BAR COMPACT ---
  PreferredSizeWidget _buildCompactAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: _textMain),
      leading: IconButton(
        onPressed: () => context.pop(),
        icon: const Icon(Remix.arrow_left_s_line, size: 22),
      ),
      title: Text(
        (widget.event.title ?? AppHelper.translate('event')).toUpperCase(),
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2), // Tipografi seragam
      ),
    );
  }

  // --- WIDGET BUILDERS ---

  Widget _buildSoftCard({
    required Widget child,
    EdgeInsetsGeometry? padding,
    VoidCallback? onTap,
  }) {
    final cardDecoration = BoxDecoration(
      color: _scaffoldBg.withOpacity(0.5),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _borderColor, width: 1.0),
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            padding: padding ?? const EdgeInsets.all(20),
            decoration: cardDecoration,
            child: child,
          ),
        ),
      );
    }

    return Container(
      padding: padding ?? const EdgeInsets.all(20),
      decoration: cardDecoration,
      child: child,
    );
  }

  Widget _buildHeaderSection(BuildContext context, EventModel event) {
    final isHoliday = event.isHoliday ?? false;
    final mainColor = isHoliday ? _roseSoft : _primarySoft;

    return Column(
      children: [
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: mainColor.withOpacity(_isDark ? 0.15 : 0.08),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: mainColor.withOpacity(0.2)),
              ),
              child: Text(
                isHoliday ? "HOLIDAY" : (event.status?.toUpperCase() ?? "EVENT"),
                style: TextStyle(color: mainColor, fontSize: 10, fontWeight: FontWeight.w600, letterSpacing: 0.5),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          event.title ?? "Untitled Event",
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600, // Tidak terlalu tebal (berubah dari w700/w800 ke w600)
            color: _textMain,
            height: 1.3,
            letterSpacing: -0.2,
          ),
        ),
      ],
    );
  }

  Widget _buildImageSection(BuildContext context, String imageUrl) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: AspectRatio(
          aspectRatio: 21 / 9,
          child: PhotoViewerImage(
            imageUrl: imageUrl,
            borderRadius: 16,
          ),
        ),
      ),
    );
  }

  Widget _buildTimelineSection(BuildContext context, EventModel event) {
    return _buildSoftCard(
      child: Row(
        children: [
          Expanded(
            child: _buildDateItem(
              context,
              "STARTS",
              event.startAt,
              Remix.calendar_event_line,
              _primarySoft,
            ),
          ),
          Container(
            height: 40,
            width: 1,
            color: _borderColor,
            margin: const EdgeInsets.symmetric(horizontal: 16),
          ),
          Expanded(
            child: _buildDateItem(
              context,
              "ENDS",
              event.endAt,
              Remix.flag_line,
              _roseSoft,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateItem(BuildContext context, String label, Timestamp? timestamp, IconData icon, Color color) {
    final dateStr = _formatDate(timestamp);
    final timeStr = _formatTime(timestamp);

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withOpacity(_isDark ? 0.15 : 0.08),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: color, size: 16),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(color: _textSub, fontWeight: FontWeight.w600, letterSpacing: 0.5, fontSize: 10),
              ),
              const SizedBox(height: 4),
              Text(
                dateStr,
                style: TextStyle(color: _textMain, fontWeight: FontWeight.w500, fontSize: 12), // Font w500 agar lebih tipis
              ),
              if (timeStr.isNotEmpty)
                Text(
                  timeStr,
                  style: TextStyle(color: _textSub, fontSize: 11, fontWeight: FontWeight.w400),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLocationCard(BuildContext context, EventModel event) {
    return _buildSoftCard(
      onTap: () {
        // Handle map open logic
      },
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: _emeraldSoft.withOpacity(_isDark ? 0.15 : 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Remix.map_pin_line, color: _emeraldSoft, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("location_label"),
                  style: TextStyle(color: _textSub, fontWeight: FontWeight.w600, letterSpacing: 0.5, fontSize: 10),
                ),
                const SizedBox(height: 4),
                Text(
                  event.isPolygon ? "Designated Area" : "Radius Location",
                  style: TextStyle(color: _textMain, fontWeight: FontWeight.w500, fontSize: 12), // Font w500 agar lebih tipis
                ),
                Text(
                  AppHelper.translate("tap_to_view_on_map"),
                  style: TextStyle(color: _emeraldSoft, fontWeight: FontWeight.w400, fontSize: 11),
                ),
              ],
            ),
          ),
          Icon(Remix.arrow_right_s_line, size: 16, color: _textSub),
        ],
      ),
    );
  }

  Widget _buildAboutSection(BuildContext context, EventModel event) {
    return _buildSoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.file_text_line, size: 16, color: _textMain),
              const SizedBox(width: 8),
              Text(
                AppHelper.translate("about_event"),
                style: TextStyle(color: _textMain, fontWeight: FontWeight.w500, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...event.body.map((content) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: CustomContentWidget(data: content),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildAttendanceStatus(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: _emeraldSoft.withOpacity(_isDark ? 0.1 : 0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _emeraldSoft.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: _isDark ? _cardBg : Colors.white,
              shape: BoxShape.circle,
            ),
            child: Icon(Remix.checkbox_circle_line, color: _emeraldSoft, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("attendance_label"),
                  style: TextStyle(color: _emeraldSoft.withOpacity(0.8), fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 0.5),
                ),
                const SizedBox(height: 2),
                Text(
                  AppHelper.translate("check_in_is_enabled"),
                  style: TextStyle(color: _emeraldSoft, fontWeight: FontWeight.w500, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
