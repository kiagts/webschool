import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/models/event/event_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/features/backend/event/views/event_detail_screen.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';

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
        });
      }
    });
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
    return Column(
      children: [
        // --- CALENDAR WIDGET ---
        Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: const EdgeInsets.all(8),
          child: TableCalendar<EventModel>(
            firstDay: DateTime.utc(2020, 1, 1),
            lastDay: DateTime.utc(2030, 12, 31),
            focusedDay: _focusedDay,
            selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
            calendarFormat: _calendarFormat,
            eventLoader: _getEventsForDay,
            startingDayOfWeek: StartingDayOfWeek.monday,

            // --- STYLING ---
            headerStyle: HeaderStyle(
              titleCentered: true,
              formatButtonVisible: false,
              titleTextStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              leftChevronIcon: Icon(Icons.chevron_left, color: Theme.of(context).primaryColor),
              rightChevronIcon: Icon(Icons.chevron_right, color: Theme.of(context).primaryColor),
            ),
            calendarStyle: CalendarStyle(
              // Today
              todayDecoration: BoxDecoration(
                color: const Color(0xFF6A82FB).withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              todayTextStyle: const TextStyle(color: Color(0xFF6A82FB), fontWeight: FontWeight.bold),

              // Selected
              selectedDecoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF6A82FB), Color(0xFFFC5C7D)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
              ),
              selectedTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),

              // Markers (Dots)
              markerDecoration: const BoxDecoration(
                color: Color(0xFF11998e), // Default marker color
                shape: BoxShape.circle,
              ),
            ),

            // Custom Marker Builder for Gradient Dots
            calendarBuilders: CalendarBuilders(
              markerBuilder: (context, date, events) {
                if (events.isEmpty) return null;
                return Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: events.take(3).map((event) {
                    bool isHoliday = event.isHoliday ?? false;
                    return Container(
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isHoliday ? const Color(0xFFFC5C7D) : const Color(0xFF6A82FB),
                      ),
                    );
                  }).toList(),
                );
              },
            ),

            onDaySelected: _onDaySelected,
            onFormatChanged: (format) {
              if (_calendarFormat != format) {
                setState(() {
                  _calendarFormat = format;
                });
              }
            },
            onPageChanged: (focusedDay) {
              _focusedDay = focusedDay;
            },
          ),
        ),

        const SizedBox(height: 16),

        // --- EVENT LIST ---
        if (_selectedEvents.isNotEmpty) ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              "Events on ${DateFormat('MMM dd').format(_selectedDay!)}",
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
            ),
          ),
          const SizedBox(height: 10),
          ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _selectedEvents.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final event = _selectedEvents[index];
              return _buildEventCard(context, event);
            },
          ),
        ] else ...[
          // Empty State
          Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              children: [
                Icon(EvaIcons.calendarOutline, size: 30, color: Colors.grey.shade300),
                const SizedBox(height: 8),
                Text(
                  "No events",
                  style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // --- MODIFIED: Added Context and InkWell ---
  Widget _buildEventCard(BuildContext context, EventModel event) {
    final bool isHoliday = event.isHoliday ?? false;

    final Gradient bgGradient = isHoliday ? const LinearGradient(colors: [Color(0xFFFC5C7D), Color(0xFFFF9966)]) : const LinearGradient(colors: [Color(0xFF6A82FB), Color(0xFF0083B0)]);

    return Container(
      decoration: BoxDecoration(
        gradient: bgGradient.withOpacity(0.1) as LinearGradient,
        borderRadius: BorderRadius.circular(12),
        border: Border(
          left: BorderSide(
            color: isHoliday ? const Color(0xFFFC5C7D) : const Color(0xFF6A82FB),
            width: 4,
          ),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          // --- NAVIGATION LOGIC HERE ---
          onTap: () {
            AppRoutes.pushGlobalScreen(
              child: EventDetailScreen(event: event),
              type: TransitionType.slideFromRight,
            );
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4)],
                  ),
                  child: Icon(
                    isHoliday ? EvaIcons.star : EvaIcons.briefcaseOutline,
                    color: isHoliday ? const Color(0xFFFC5C7D) : const Color(0xFF6A82FB),
                    size: 16,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title ?? "Untitled Event",
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      if (event.startAt != null)
                        Text(
                          "${DateFormat.Hm().format((event.startAt as Timestamp).toDate())} - ${DateFormat.Hm().format((event.endAt as Timestamp).toDate())}",
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, size: 20, color: Colors.black.withOpacity(0.3)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Extension helper
extension GradientOpacity on Gradient {
  Gradient withOpacity(double opacity) {
    if (this is LinearGradient) {
      final lg = this as LinearGradient;
      return LinearGradient(
        colors: lg.colors.map((c) => c.withOpacity(opacity)).toList(),
        begin: lg.begin,
        end: lg.end,
        stops: lg.stops,
      );
    }
    return this;
  }
}
