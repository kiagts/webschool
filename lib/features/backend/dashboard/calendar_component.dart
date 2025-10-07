import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/event/event_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';

class CalendarComponent extends StatefulWidget {
  const CalendarComponent({super.key});

  @override
  State<CalendarComponent> createState() => _CalendarComponentState();
}

class _CalendarComponentState extends State<CalendarComponent> {
  final dbRefs = Get.find<FirestoreReferences>();
  MeetingDataSource? _dataSource;

  @override
  void initState() {
    super.initState();
    _fetchEventsFromFirestore();
  }

  /// Fetch events from Firestore
  Future<void> _fetchEventsFromFirestore() async {
    dbRefs.eventRef.snapshots().listen((snapshot) {
      List<Meeting> meetings = snapshot.docs.map((doc) {
        EventModel data = EventModel.fromFirestore(doc);
        return Meeting(
          data.title ?? '',
          (data.startAt as Timestamp).toDate(),
          (data.endAt as Timestamp).toDate(),
          (data.isHoliday ?? false) ? Colors.red : Theme.of(context).primaryColor, // Default Blue
          data.isAllDay ?? false,
        );
      }).toList();

      setState(() {
        _dataSource = MeetingDataSource(meetings);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: ResponsiveBuilder.isDesktop(context) ? 1.0 : 9 / 16,
      child: Scaffold(
        body: SfCalendar(
          backgroundColor: Theme.of(context).cardColor,
          view: CalendarView.month,
          initialSelectedDate: DateTime.now(), // Focus on today's date
          dataSource: _dataSource,
          headerStyle: CalendarHeaderStyle(
            backgroundColor: Theme.of(context).primaryColor,
            textStyle: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 13, color: Colors.white),
          ),

          allowViewNavigation: true,
          viewNavigationMode: ViewNavigationMode.snap,
          showNavigationArrow: true,
          showDatePickerButton: true,
          showTodayButton: true,
          firstDayOfWeek: 1,
          viewHeaderHeight: 40,
          cellBorderColor: Theme.of(context).colorScheme.onSurface.withOpacity(0.2),

          monthViewSettings: const MonthViewSettings(showAgenda: true, appointmentDisplayMode: MonthAppointmentDisplayMode.indicator, dayFormat: 'EEE'),
          headerHeight: 50,
        ),
      ),
    );
  }
}

class MeetingDataSource extends CalendarDataSource {
  MeetingDataSource(List<Meeting> source) {
    appointments = source;
  }

  @override
  DateTime getStartTime(int index) => appointments![index].from;

  @override
  DateTime getEndTime(int index) => appointments![index].to;

  @override
  String getSubject(int index) => appointments![index].eventName;

  @override
  Color getColor(int index) => appointments![index].background;

  @override
  bool isAllDay(int index) => appointments![index].isAllDay;
}

class Meeting {
  Meeting(this.eventName, this.from, this.to, this.background, this.isAllDay);

  String eventName;
  DateTime from;
  DateTime to;
  Color background;
  bool isAllDay;
}
