import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

import '../views/barcode_attendance_screen.dart';

class ScannerLauncher {
  /// Panggil fungsi ini dari tombol di Dashboard
  static void showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => const _ScannerLauncherWidget(),
    );
  }
}

class _ScannerLauncherWidget extends StatefulWidget {
  const _ScannerLauncherWidget();

  @override
  State<_ScannerLauncherWidget> createState() => _ScannerLauncherWidgetState();
}

class _ScannerLauncherWidgetState extends State<_ScannerLauncherWidget> {
  final dbRefs = Get.find<FirestoreReferences>();

  bool isLoading = true;
  AttendanceSpecialCaseModel? todaySpecialCase;
  List<CustomAttendanceSessionModel> todayEvents = [];

  @override
  void initState() {
    super.initState();
    _fetchTodaySchedule();
  }

  Future<void> _fetchTodaySchedule() async {
    try {
      final today = DateTime.now();
      final startOfDay = Timestamp.fromDate(DateTime(today.year, today.month, today.day));
      final endOfDay = Timestamp.fromDate(DateTime(today.year, today.month, today.day, 23, 59, 59));

      // 1. Cek Special Case (Libur/Pengecualian) hari ini
      final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).limit(1).get();

      if (specialSnap.docs.isNotEmpty) {
        todaySpecialCase = AttendanceSpecialCaseModel.fromFirestore(specialSnap.docs.first);
      }

      // 2. Cek Event / Custom Attendance hari ini
      final eventSnap = await dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();

      todayEvents = eventSnap.docs.map((doc) => CustomAttendanceSessionModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint("Error fetching today's schedule: $e");
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _launchScanner({String? eventId, String? eventTitle}) {
    Navigator.pop(context); // Tutup Bottom Sheet
    AppRoutes.pushGlobalScreen(
      child: BarcodeAttendanceScreen(eventId: eventId, eventTitle: eventTitle),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("Pilih Sesi Absensi", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  SizedBox(height: 2),
                  Text("Jadwal apa yang ingin Anda pindai saat ini?", style: TextStyle(fontSize: 12, color: Colors.grey)),
                ],
              ),
              IconButton(icon: const Icon(EvaIcons.close), onPressed: () => Navigator.pop(context)),
            ],
          ),
          const SizedBox(height: 16),
          const Divider(),
          const SizedBox(height: 8),

          if (isLoading)
            const Padding(
              padding: EdgeInsets.all(32.0),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            // --- 1. OPSI ABSENSI HARIAN ---
            _buildDailyOption(),

            // --- 2. OPSI ABSENSI EVENT (Jika Ada) ---
            if (todayEvents.isNotEmpty) ...[
              const SizedBox(height: 24),
              const Text(
                "Acara / Event Hari Ini",
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.blue),
              ),
              const SizedBox(height: 12),
              ...todayEvents.map((event) => _buildEventOption(event)),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildDailyOption() {
    bool isHoliday = false;
    String holidayNote = "";

    // Cek apakah hari ini diliburkan secara global
    if (todaySpecialCase != null && todaySpecialCase!.isHoliday && !todaySpecialCase!.allowDailyAttendance) {
      isHoliday = true;
      holidayNote = todaySpecialCase!.title ?? "Hari Libur Nasional";
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: isHoliday ? null : () => _launchScanner(), // Buka Daily Scanner (eventId = null)
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isHoliday ? Theme.of(context).disabledColor.withOpacity(0.05) : Theme.of(context).primaryColor.withOpacity(0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: isHoliday ? Theme.of(context).dividerColor.withOpacity(0.1) : Theme.of(context).primaryColor.withOpacity(0.3)),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: isHoliday ? Theme.of(context).disabledColor.withOpacity(0.1) : Theme.of(context).primaryColor.withOpacity(0.1), shape: BoxShape.circle),
                child: Icon(EvaIcons.calendarOutline, size: 24, color: isHoliday ? Theme.of(context).disabledColor : Theme.of(context).primaryColor),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Absensi Harian Rutin",
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: isHoliday ? Theme.of(context).disabledColor : null),
                    ),
                    const SizedBox(height: 4),
                    if (isHoliday)
                      Text(
                        "Ditutup: $holidayNote",
                        style: const TextStyle(fontSize: 12, color: Colors.redAccent, fontWeight: FontWeight.w600),
                      )
                    else
                      Text("Pindai kartu siswa untuk absen masuk/pulang.", style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                  ],
                ),
              ),
              if (!isHoliday) Icon(EvaIcons.arrowIosForwardOutline, color: Theme.of(context).primaryColor),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEventOption(CustomAttendanceSessionModel event) {
    final isClosed = event.isClosed;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isClosed ? null : () => _launchScanner(eventId: event.id, eventTitle: event.title),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isClosed ? Theme.of(context).disabledColor.withOpacity(0.05) : Colors.blue.withOpacity(0.05),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: isClosed ? Theme.of(context).dividerColor.withOpacity(0.1) : Colors.blue.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: isClosed ? Theme.of(context).disabledColor.withOpacity(0.1) : Colors.blue.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(EvaIcons.starOutline, size: 24, color: isClosed ? Theme.of(context).disabledColor : Colors.blue),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: isClosed ? Theme.of(context).disabledColor : null),
                      ),
                      const SizedBox(height: 4),
                      if (isClosed)
                        const Text(
                          "Sesi telah ditutup",
                          style: TextStyle(fontSize: 12, color: Colors.redAccent, fontWeight: FontWeight.w600),
                        )
                      else
                        Text("Jam: ${event.startTime} - ${event.endTime}", style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5))),
                    ],
                  ),
                ),
                if (!isClosed) const Icon(EvaIcons.arrowIosForwardOutline, color: Colors.blue),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
