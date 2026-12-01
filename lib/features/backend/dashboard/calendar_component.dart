import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/models/event/event_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:table_calendar/table_calendar.dart';

// 🔹 IMPORT APP ROUTES & EVENT DETAIL SCREEN (Sesuaikan dengan path project Anda)
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/event/views/event_detail_screen.dart';

class CalendarComponent extends StatefulWidget {
  const CalendarComponent({super.key});

  @override
  State<CalendarComponent> createState() => _CalendarComponentState();
}

class _CalendarComponentState extends State<CalendarComponent> {
  final dbRefs = Get.find<FirestoreReferences>();

  // Calendar State
  CalendarFormat _calendarFormat = CalendarFormat.month;
  DateTime _focusedDay = DateTime.now();
  DateTime? _selectedDay;

  // Data State
  Map<DateTime, List<EventModel>> _events = {};
  List<EventModel> _selectedEvents = [];
  EventModel? _nextUpcomingEvent;

  // Soft Colors
  final Color softBlue = const Color(0xFF6C91F2);
  final Color softRed = const Color(0xFFFF7E84);

  @override
  void initState() {
    super.initState();
    _selectedDay = _focusedDay;
    _fetchEventsFromFirestore();
  }

  Future<void> _fetchEventsFromFirestore() async {
    dbRefs.eventRef.snapshots().listen((snapshot) {
      final Map<DateTime, List<EventModel>> newEvents = {};

      for (var doc in snapshot.docs) {
        EventModel data = EventModel.fromFirestore(doc);
        if (data.startAt == null) continue;

        DateTime date = (data.startAt as Timestamp).toDate();
        DateTime dayKey = DateTime(date.year, date.month, date.day);

        if (newEvents[dayKey] == null) {
          newEvents[dayKey] = [];
        }
        newEvents[dayKey]!.add(data);
      }

      if (mounted) {
        setState(() {
          _events = newEvents;
          _selectedEvents = _getEventsForDay(_selectedDay!);
          _calculateNextUpcomingEvent();
        });
      }
    });
  }

  void _calculateNextUpcomingEvent() {
    final now = DateTime.now();
    List<EventModel> futureEvents = [];

    for (var eventList in _events.values) {
      futureEvents.addAll(
        eventList.where((e) {
          if (e.startAt == null) return false;
          return (e.startAt as Timestamp).toDate().isAfter(now);
        }),
      );
    }

    if (futureEvents.isEmpty) {
      _nextUpcomingEvent = null;
      return;
    }

    futureEvents.sort((a, b) => (a.startAt as Timestamp).compareTo(b.startAt as Timestamp));
    _nextUpcomingEvent = futureEvents.first;
  }

  List<EventModel> _getEventsForDay(DateTime day) {
    return _events[DateTime(day.year, day.month, day.day)] ?? [];
  }

  void _onDaySelected(DateTime selectedDay, DateTime focusedDay) {
    if (!isSameDay(_selectedDay, selectedDay)) {
      setState(() {
        _selectedDay = selectedDay;
        _focusedDay = focusedDay;
        _selectedEvents = _getEventsForDay(selectedDay);
      });
    }
  }

  // 🔹 MENGGUNAKAN PUSH GLOBAL KE SCREEN DETAIL
  void _showEventDetailModal(BuildContext context, EventModel event) {
    AppRoutes.pushGlobalScreen(
      child: EventDetailScreen(event: event),
      type: TransitionType.slideFromRight, // Slide transition yang smooth
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth > 800;

        if (isDesktop) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: _buildCalendarBox(context)),
              Container(width: 1, color: Theme.of(context).dividerColor.withOpacity(0.04), margin: const EdgeInsets.symmetric(horizontal: 20)),
              Expanded(flex: 3, child: _buildInfoPanel(context)),
            ],
          );
        } else {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildCalendarBox(context),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Divider(color: Theme.of(context).dividerColor.withOpacity(0.04), height: 1),
              ),
              _buildInfoPanel(context),
            ],
          );
        }
      },
    );
  }

  Widget _buildCalendarBox(BuildContext context) {
    return TableCalendar<EventModel>(
      firstDay: DateTime.utc(DateTime.now().year - 2, 1, 1),
      lastDay: DateTime.utc(DateTime.now().year + 2, 12, 31),
      focusedDay: _focusedDay,
      selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
      calendarFormat: _calendarFormat,
      eventLoader: _getEventsForDay,
      startingDayOfWeek: StartingDayOfWeek.monday,
      rowHeight: 42,

      headerStyle: HeaderStyle(
        titleCentered: true,
        formatButtonVisible: true,
        formatButtonDecoration: BoxDecoration(
          color: softBlue.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        formatButtonPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        leftChevronMargin: EdgeInsets.zero,
        rightChevronMargin: EdgeInsets.zero,
        formatButtonTextStyle: TextStyle(color: softBlue, fontWeight: FontWeight.w500, fontSize: 11),
        titleTextStyle: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Theme.of(context).colorScheme.onSurface),
        leftChevronIcon: Icon(Remix.arrow_left_s_line, color: softBlue, size: 18),
        rightChevronIcon: Icon(Remix.arrow_right_s_line, color: softBlue, size: 18),
      ),

      daysOfWeekStyle: DaysOfWeekStyle(
        weekdayStyle: TextStyle(color: Theme.of(context).disabledColor, fontWeight: FontWeight.w500, fontSize: 11),
        weekendStyle: TextStyle(color: softRed.withOpacity(0.8), fontWeight: FontWeight.w500, fontSize: 11),
      ),

      calendarStyle: CalendarStyle(
        outsideDaysVisible: false,
        defaultTextStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: Theme.of(context).colorScheme.onSurface),
        weekendTextStyle: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: softRed),
        todayDecoration: BoxDecoration(
          color: softBlue.withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        todayTextStyle: TextStyle(color: softBlue, fontWeight: FontWeight.w600, fontSize: 12),
        selectedDecoration: BoxDecoration(
          color: softBlue,
          shape: BoxShape.circle,
        ),
        selectedTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12),
      ),

      calendarBuilders: CalendarBuilders(
        markerBuilder: (context, date, events) {
          if (events.isEmpty) return null;
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: events.take(3).map((event) {
              bool isHoliday = event.isHoliday ?? false;
              final markerColor = isHoliday ? softRed : softBlue;
              return Container(
                margin: const EdgeInsets.only(top: 6, left: 1.5, right: 1.5),
                width: 4,
                height: 4,
                decoration: BoxDecoration(shape: BoxShape.circle, color: markerColor.withOpacity(0.8)),
              );
            }).toList(),
          );
        },
      ),

      onDaySelected: _onDaySelected,
      onFormatChanged: (format) {
        if (_calendarFormat != format) setState(() => _calendarFormat = format);
      },
      onPageChanged: (focusedDay) {
        _focusedDay = focusedDay;
      },
    );
  }

  Widget _buildInfoPanel(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          AppHelper.translate("up_next"),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
        ),
        const SizedBox(height: 12),
        if (_nextUpcomingEvent != null)
          _buildNextEventCard(context, _nextUpcomingEvent!)
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04), width: 1),
            ),
            child: Center(
              child: Column(
                children: [
                  Icon(Remix.cup_line, size: 20, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                  const SizedBox(height: 8),
                  Text(
                    AppHelper.translate("no_upcoming_events"),
                    style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 11, fontWeight: FontWeight.w400),
                  ),
                ],
              ),
            ),
          ),

        const SizedBox(height: 24),

        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              AppHelper.translate("schedule_label"),
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Theme.of(context).disabledColor, letterSpacing: 0.5),
            ),
            if (_selectedDay != null)
              Text(
                DateFormat('MMM dd, yyyy').format(_selectedDay!),
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontWeight: FontWeight.w500, fontSize: 11),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (_selectedEvents.isNotEmpty)
          ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _selectedEvents.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              return _buildEventCard(context, _selectedEvents[index]);
            },
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 24),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04), width: 1),
            ),
            child: Column(
              children: [
                Icon(Remix.calendar_2_line, size: 24, color: Theme.of(context).disabledColor.withOpacity(0.5)),
                const SizedBox(height: 8),
                Text(
                  AppHelper.translate("no_events_for_date"),
                  style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 11, fontWeight: FontWeight.w400),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildNextEventCard(BuildContext context, EventModel event) {
    final bool isHoliday = event.isHoliday ?? false;
    final Color mainColor = isHoliday ? softRed : softBlue;

    String timeText = "";
    if (event.startAt != null) {
      final date = (event.startAt as Timestamp).toDate();
      timeText = DateFormat('EEEE, MMM dd • hh:mm a').format(date);
    }

    return GestureDetector(
      onTap: () => _showEventDetailModal(context, event),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: mainColor.withOpacity(0.05),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: mainColor.withOpacity(0.15), width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(color: mainColor.withOpacity(0.1), borderRadius: BorderRadius.circular(6)),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(isHoliday ? Remix.ri_calendar_schedule_fill : Remix.time_fill, color: mainColor, size: 10),
                      const SizedBox(width: 4),
                      Text(
                        isHoliday ? "UPCOMING HOLIDAY" : "NEXT EVENT",
                        style: TextStyle(color: mainColor, fontSize: 9, fontWeight: FontWeight.w600, letterSpacing: 0.5),
                      ),
                    ],
                  ),
                ),
                Icon(isHoliday ? Remix.landscape_line : Remix.calendar_event_line, color: mainColor.withOpacity(0.5), size: 16),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              event.title ?? "Untitled",
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: 13, fontWeight: FontWeight.w600, height: 1.3),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(Remix.ri_calendar_schedule_line, color: Theme.of(context).disabledColor, size: 12),
                const SizedBox(width: 6),
                Text(
                  timeText,
                  style: TextStyle(color: Theme.of(context).disabledColor, fontSize: 10, fontWeight: FontWeight.w400),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEventCard(BuildContext context, EventModel event) {
    final bool isHoliday = event.isHoliday ?? false;
    final Color mainColor = isHoliday ? softRed : softBlue;

    String timeRange = "";
    if (event.startAt != null && event.endAt != null) {
      timeRange = "${DateFormat.Hm().format((event.startAt as Timestamp).toDate())} - ${DateFormat.Hm().format((event.endAt as Timestamp).toDate())}";
    } else if (event.startAt != null) {
      timeRange = DateFormat.Hm().format((event.startAt as Timestamp).toDate());
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _showEventDetailModal(context, event),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor.withOpacity(0.5),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Theme.of(context).dividerColor.withOpacity(0.04), width: 1),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: mainColor.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                child: Icon(isHoliday ? Remix.magic_line : Remix.pushpin_line, color: mainColor, size: 14),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title ?? "Untitled Event",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w500, fontSize: 11, color: Theme.of(context).colorScheme.onSurface),
                    ),
                    if (timeRange.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(Remix.time_line, size: 10, color: Theme.of(context).disabledColor),
                          const SizedBox(width: 4),
                          Text(
                            timeRange,
                            style: TextStyle(fontSize: 9, color: Theme.of(context).disabledColor, fontWeight: FontWeight.w400),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
