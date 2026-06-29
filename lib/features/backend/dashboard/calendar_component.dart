import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/event/event_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:table_calendar/table_calendar.dart';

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

  // Identifies the exact next event from right now
  void _calculateNextUpcomingEvent() {
    final now = DateTime.now();
    List<EventModel> futureEvents = [];

    _events.values.forEach((eventList) {
      futureEvents.addAll(
        eventList.where((e) {
          if (e.startAt == null) return false;
          return (e.startAt as Timestamp).toDate().isAfter(now);
        }),
      );
    });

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

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool isDesktop = constraints.maxWidth > 800;

        if (isDesktop) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 3, child: _buildCalendarBox(context)),
              const SizedBox(width: 24),
              Expanded(flex: 1, child: _buildInfoPanel(context)),
            ],
          );
        } else {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildCalendarBox(context),
              const SizedBox(height: 24),
              _buildInfoPanel(context),
            ],
          );
        }
      },
    );
  }

  // --- 1. MODERN, SOFT CALENDAR BOX ---
  Widget _buildCalendarBox(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF1E1E2C) : Colors.white;
    final primaryColor = Theme.of(context).colorScheme.primary;

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(kBorderRadius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
        border: isDark ? Border.all(color: Colors.white10) : Border.all(color: Colors.grey.shade100),
      ),
      padding: EdgeInsets.all(ResponsiveBuilder.isDesktop(context) ? 16 : 10),
      child: TableCalendar<EventModel>(
        firstDay: DateTime.utc(DateTime.now().year - 2, 1, 1),
        lastDay: DateTime.utc(DateTime.now().year + 2, 12, 31),
        focusedDay: _focusedDay,
        selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
        calendarFormat: _calendarFormat,
        eventLoader: _getEventsForDay,
        startingDayOfWeek: StartingDayOfWeek.monday,

        // Soft Header Styling
        headerStyle: HeaderStyle(
          titleCentered: true,
          formatButtonVisible: true,
          formatButtonDecoration: BoxDecoration(
            color: primaryColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          leftChevronMargin: EdgeInsets.zero,
          rightChevronMargin: EdgeInsets.zero,
          formatButtonTextStyle: TextStyle(
            color: primaryColor,
            fontWeight: FontWeight.w700,
            fontSize: ResponsiveBuilder.isDesktop(context) ? 13 : 11,
          ),
          titleTextStyle: TextStyle(fontSize: ResponsiveBuilder.isDesktop(context) ? 15 : 13, fontWeight: FontWeight.w800),
          leftChevronIcon: Icon(Remix.arrow_left_s_line, color: primaryColor, size: 18),
          rightChevronIcon: Icon(Remix.arrow_right_s_line, color: primaryColor, size: 18),
        ),

        // Days Styling
        daysOfWeekStyle: DaysOfWeekStyle(
          weekdayStyle: TextStyle(color: Colors.grey.shade500, fontWeight: FontWeight.w600, fontSize: 13),
          weekendStyle: const TextStyle(color: Color(0xFFFF6B6B), fontWeight: FontWeight.w600, fontSize: 13),
        ),

        calendarStyle: CalendarStyle(
          outsideDaysVisible: false,
          todayDecoration: BoxDecoration(
            color: primaryColor.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          todayTextStyle: TextStyle(color: primaryColor, fontWeight: FontWeight.bold),
          selectedDecoration: BoxDecoration(
            color: primaryColor,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: primaryColor.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          selectedTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),

        // Beautiful Event Markers
        calendarBuilders: CalendarBuilders(
          markerBuilder: (context, date, events) {
            if (events.isEmpty) return null;
            return Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: events.take(3).map((event) {
                bool isHoliday = event.isHoliday ?? false;
                final markerColor = isHoliday ? const Color(0xFFFF6B6B) : const Color(0xFF4D96FF);
                return Container(
                  margin: const EdgeInsets.only(top: 8, left: 2, right: 2),
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: markerColor,
                  ),
                );
              }).toList(),
            );
          },
        ),

        onDaySelected: _onDaySelected,
        onFormatChanged: (format) {
          if (_calendarFormat != format) {
            setState(() => _calendarFormat = format);
          }
        },
        onPageChanged: (focusedDay) {
          _focusedDay = focusedDay;
        },
      ),
    );
  }

  // --- 2. SIDE/BOTTOM INFORMATION PANEL ---
  Widget _buildInfoPanel(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Up Next Section
        const Text(
          "Up Next",
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: -0.5),
        ),
        const SizedBox(height: 16),
        if (_nextUpcomingEvent != null)
          _buildNextEventCard(context, _nextUpcomingEvent!)
        else
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark ? Colors.white.withOpacity(0.02) : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.withOpacity(0.1), width: 1),
            ),
            child: Center(
              child: Column(
                children: [
                  Icon(Remix.cup_line, size: 32, color: Colors.grey.shade400),
                  const SizedBox(height: 12),
                  Text("No upcoming events scheduled.", style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
                ],
              ),
            ),
          ),

        const SizedBox(height: 32),

        // Selected Day Events Section
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              "Schedule",
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800, letterSpacing: -0.5),
            ),
            if (_selectedDay != null)
              Text(
                DateFormat('MMM dd, yyyy').format(_selectedDay!),
                style: TextStyle(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700, fontSize: 13),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (_selectedEvents.isNotEmpty)
          ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _selectedEvents.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              return _buildEventCard(context, _selectedEvents[index]);
            },
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 40),
            decoration: BoxDecoration(
              color: Theme.of(context).brightness == Brightness.dark ? Colors.white.withOpacity(0.02) : Colors.grey.shade50,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.withOpacity(0.1), width: 1),
            ),
            child: Column(
              children: [
                Icon(Remix.calendar_2_line, size: 36, color: Colors.grey.shade300),
                const SizedBox(height: 12),
                Text("No events for this date", style: TextStyle(color: Colors.grey.shade500, fontSize: 13)),
              ],
            ),
          ),
      ],
    );
  }

  // --- 3. DEDICATED "UP NEXT" CARD (SOFT COLOR & ICONS) ---
  Widget _buildNextEventCard(BuildContext context, EventModel event) {
    final bool isHoliday = event.isHoliday ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Define beautiful, subtle theme colors based on event type
    final Color mainColor = isHoliday ? const Color(0xFFFF6B6B) : const Color(0xFF4D96FF);

    // Soft backgrounds (adapts to light/dark mode)
    final Color bgColor = isHoliday ? (isDark ? const Color(0xFF3A2528) : const Color(0xFFFFF1F2)) : (isDark ? const Color(0xFF232A3B) : const Color(0xFFEEF5FF));

    final Color textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final Color subtitleColor = isDark ? Colors.white70 : const Color(0xFF64748B);

    String timeText = "";
    if (event.startAt != null) {
      final date = (event.startAt as Timestamp).toDate();
      timeText = DateFormat('EEEE, MMM dd • hh:mm a').format(date);
    }

    return GestureDetector(
      onTap: () {
        // NAVIGATE TO DETAIL
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: mainColor.withOpacity(isDark ? 0.2 : 0.1), width: 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Soft Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: mainColor.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isHoliday ? Remix.ri_calendar_schedule_fill : Remix.time_fill,
                        color: mainColor,
                        size: 14,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        isHoliday ? "UPCOMING HOLIDAY" : "NEXT EVENT",
                        style: TextStyle(
                          color: mainColor,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),

                // Beautiful right-side icon accent
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: mainColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isHoliday ? Remix.landscape_line : Remix.calendar_event_line,
                    color: mainColor,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              event.title ?? "Untitled",
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: textColor,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                height: 1.2,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(Remix.ri_calendar_schedule_line, color: subtitleColor, size: 16),
                const SizedBox(width: 8),
                Text(
                  timeText,
                  style: TextStyle(color: subtitleColor, fontSize: 13, fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // --- 4. STANDARD EVENT LIST CARD ---
  Widget _buildEventCard(BuildContext context, EventModel event) {
    final bool isHoliday = event.isHoliday ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final Color mainColor = isHoliday ? const Color(0xFFFF6B6B) : const Color(0xFF4D96FF);
    final Color bgColor = isDark ? const Color(0xFF262837) : Colors.white;
    final Color textColor = isDark ? Colors.white : const Color(0xFF1E293B);

    String timeRange = "";
    if (event.startAt != null && event.endAt != null) {
      timeRange = "${DateFormat.Hm().format((event.startAt as Timestamp).toDate())} - ${DateFormat.Hm().format((event.endAt as Timestamp).toDate())}";
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          // NAVIGATE TO DETAIL
        },
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200),
            boxShadow: [
              if (!isDark) BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
            ],
          ),
          child: Row(
            children: [
              // Beautiful Icon Container instead of a colored line
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: mainColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  isHoliday ? Remix.magic_line : Remix.pushpin_line,
                  color: mainColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title ?? "Untitled Event",
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (timeRange.isNotEmpty)
                      Row(
                        children: [
                          Icon(Remix.time_line, size: 14, color: Colors.grey.shade500),
                          const SizedBox(width: 4),
                          Text(
                            timeRange,
                            style: TextStyle(fontSize: 13, color: Colors.grey.shade500, fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              Icon(Remix.arrow_right_s_line, size: 20, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}
