import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart'; // Kept Remix as per original
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/event/event_model.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/photo_viewer.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

class EventDetailScreen extends StatefulWidget {
  final EventModel event;

  const EventDetailScreen({super.key, required this.event});

  @override
  State<EventDetailScreen> createState() => _EventDetailScreenState();
}

class _EventDetailScreenState extends State<EventDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showTitleInAppBar = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    // Show title if scrolled past 50 pixels
    _showTitleInAppBar.value = _scrollController.offset > 50;
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _showTitleInAppBar.dispose();
    super.dispose();
  }

  // --- Helpers ---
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
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final backgroundColor = theme.scaffoldBackgroundColor;
    final event = widget.event;

    return Scaffold(
      backgroundColor: backgroundColor,
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          // --- App Bar ---
          SliverAppBar(
            pinned: true,
            centerTitle: true,
            elevation: 0,
            backgroundColor: backgroundColor,
            surfaceTintColor: Colors.transparent,
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: CircleAvatar(
                backgroundColor: theme.cardColor,
                child: BackButton(color: theme.colorScheme.onSurface),
              ),
            ),
            title: ValueListenableBuilder<bool>(
              valueListenable: _showTitleInAppBar,
              builder: (context, showTitle, _) {
                return AnimatedOpacity(
                  opacity: showTitle ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Text(
                    event.title ?? "Event Details",
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                );
              },
            ),
          ),

          // --- Body ---
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: isDesktop ? desktopContentPadding : kSpacing,
                vertical: kSpacing,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. Header (Badges & Title)
                  _buildHeaderSection(context, event),
                  const SizedBox(height: 24),

                  // 2. Image (If exists)
                  if (event.image != null && event.image!.isNotEmpty) ...[
                    _buildImageSection(context, event.image!),
                    const SizedBox(height: 24),
                  ],

                  // 3. Timeline (Start/End)
                  _buildTimelineSection(context, event),
                  const SizedBox(height: 16),

                  // 4. Location (If exists)
                  if (event.hasGeo) ...[
                    _buildLocationCard(context, event),
                    const SizedBox(height: 24),
                  ],

                  // 5. About Section (Content)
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
    );
  }

  // --- WIDGET BUILDERS ---

  Widget _buildSoftCard({
    required BuildContext context,
    required Widget child,
    EdgeInsetsGeometry? padding,
    Color? color,
    VoidCallback? onTap,
  }) {
    final cardDecoration = BoxDecoration(
      color: color ?? Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(24),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.03),
          blurRadius: 20,
          offset: const Offset(0, 10),
          spreadRadius: 0,
        ),
      ],
    );

    if (onTap != null) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Ink(
            padding: padding ?? const EdgeInsets.all(24),
            decoration: cardDecoration,
            child: child,
          ),
        ),
      );
    }

    return Container(
      padding: padding ?? const EdgeInsets.all(24),
      decoration: cardDecoration,
      child: child,
    );
  }

  Widget _buildHeaderSection(BuildContext context, EventModel event) {
    final primaryColor = Theme.of(context).primaryColor;
    final isHoliday = event.isHoliday ?? false;

    return Column(
      children: [
        // Badges Row
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: [
            if (isHoliday)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFC5C7D).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: const Color(0xFFFC5C7D).withOpacity(0.5)),
                ),
                child: const Text(
                  "HOLIDAY",
                  style: TextStyle(
                    color: Color(0xFFFC5C7D),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(30),
              ),
              child: Text(
                event.status?.toUpperCase() ?? "EVENT",
                style: TextStyle(
                  color: primaryColor,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          event.title ?? "Untitled Event",
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.onSurface,
            letterSpacing: -0.5,
            height: 1.2,
          ),
        ),
      ],
    );
  }

  Widget _buildImageSection(BuildContext context, String imageUrl) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: AspectRatio(
          aspectRatio: 6 / 3,
          child: PhotoViewerImage(
            imageUrl: imageUrl,
            borderRadius: 24,
          ),
        ),
      ),
    );
  }

  Widget _buildTimelineSection(BuildContext context, EventModel event) {
    return _buildSoftCard(
      context: context,
      child: Row(
        children: [
          Expanded(
            child: _buildDateItem(
              context,
              "STARTS",
              event.startAt,
              Remix.calendar_event_line,
              const Color(0xFF6A82FB),
            ),
          ),
          Container(
            height: 40,
            width: 1,
            color: Theme.of(context).dividerColor,
            margin: const EdgeInsets.symmetric(horizontal: 16),
          ),
          Expanded(
            child: _buildDateItem(
              context,
              "ENDS",
              event.endAt,
              Remix.flag_line,
              const Color(0xFFFC5C7D),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDateItem(
    BuildContext context,
    String label,
    Timestamp? timestamp,
    IconData icon,
    Color color,
  ) {
    final dateStr = _formatDate(timestamp);
    final timeStr = _formatTime(timestamp);

    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: color.withOpacity(0.08),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  fontSize: 10,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                dateStr,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
              if (timeStr.isNotEmpty)
                Text(
                  timeStr,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                    fontSize: 12,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLocationCard(BuildContext context, EventModel event) {
    return _buildSoftCard(
      context: context,
      // Optional: Add onTap logic here to open maps if needed
      onTap: () {
        // Handle map open logic
      },
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF11998e).withOpacity(0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(Remix.map_pin_line, color: Color(0xFF11998e), size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "LOCATION",
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  event.isPolygon ? "Designated Area" : "Radius Location",
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                Text(
                  "Tap to view on map",
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Colors.blue,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.arrow_forward_ios_rounded, size: 16, color: Theme.of(context).dividerColor),
        ],
      ),
    );
  }

  Widget _buildAboutSection(BuildContext context, EventModel event) {
    return _buildSoftCard(
      context: context,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Remix.file_text_line, size: 22, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Text(
                "About Event",
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          // Parsing dynamic body content
          ...event.body.map((content) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: CustomContentWidget(data: content),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildAttendanceStatus(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF11998e).withOpacity(0.08),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFF11998e).withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
            ),
            child: const Icon(Remix.checkbox_circle_line, color: Color(0xFF11998e), size: 20),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "ATTENDANCE",
                  style: TextStyle(
                    color: const Color(0xFF11998e).withOpacity(0.8),
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  "Check-in is enabled",
                  style: TextStyle(
                    color: Color(0xFF11998e),
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
