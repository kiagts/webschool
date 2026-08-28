import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

import '../views/barcode_attendance_screen.dart';
import '../views/dynamic_qr_attendance_screen.dart';

class ScannerLauncher {
  /// Panggil fungsi ini dari tombol di Dashboard
  static void showOptions(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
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

      // 1. Cek Special Case
      final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).limit(1).get();

      if (specialSnap.docs.isNotEmpty) {
        todaySpecialCase = AttendanceSpecialCaseModel.fromFirestore(specialSnap.docs.first);
      }

      // 2. Cek Event
      final eventSnap = await dbRefs.customAttendancesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).get();

      todayEvents = eventSnap.docs.map((doc) => CustomAttendanceSessionModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint("Error fetching today's schedule: $e");
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _launchScanner({String? eventId, String? eventTitle}) {
    Navigator.pop(context);
    AppRoutes.pushGlobalScreen(
      child: BarcodeAttendanceScreen(eventId: eventId, eventTitle: eventTitle),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            // --- DRAG HANDLE (Modern Minimalist Pill) ---
            Center(
              child: Container(
                width: 48,
                height: 5,
                margin: const EdgeInsets.only(bottom: 24),
                decoration: BoxDecoration(
                  color: Theme.of(context).dividerColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Mengubah judul agar lebih global mencakup metode & sesi
                      Text(
                        AppHelper.translate("student_attendance_options"),
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -0.5),
                      ),
                      const SizedBox(height: 4),
                      // Mengubah sub-judul agar lebih relevan dengan isi menu
                      Text(
                        AppHelper.translate("choose_scan_method_or_schedule"),
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor.withOpacity(0.08),
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(EvaIcons.close),
                    iconSize: 20,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                    onPressed: () => Navigator.pop(context),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 28),

            if (isLoading)
              const Padding(
                padding: EdgeInsets.all(40.0),
                child: Center(child: LoadingAnimationWidget()),
              )
            else ...[
              // --- 1. METODE ABSENSI: KIOSK (Paling Atas) ---
              _buildOptionItem(
                icon: EvaIcons.monitorOutline,
                color: Colors.teal,
                title: AppHelper.translate("qr_code_kiosk"),
                subtitle: AppHelper.translate("open_fullscreen_scan"),
                onTap: () {
                  Navigator.pop(context);
                  AppRoutes.pushGlobalScreen(
                    child: const DynamicQrAttendanceScreen(),
                  );
                },
              ),

              const SizedBox(height: 8), // Whitespace pemisah antar-kategori metode & sesi
              // --- 2. JADWAL ABSENSI: HARIAN ---
              _buildDailyOption(),

              // --- 3. JADWAL ABSENSI: EVENT (Jika Ada) ---
              if (todayEvents.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  AppHelper.translate("todays_event"),
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                  ),
                ),
                const SizedBox(height: 16),
                ...todayEvents.map((event) => _buildEventOption(event)),
              ],
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildDailyOption() {
    bool isHoliday = todaySpecialCase?.isHoliday == true && todaySpecialCase?.allowDailyAttendance == false;
    String holidayNote = todaySpecialCase?.title ?? AppHelper.translate("national_holiday");

    return _buildOptionItem(
      icon: EvaIcons.calendarOutline,
      color: Theme.of(context).primaryColor,
      title: AppHelper.translate("routine_daily_attendance"),
      subtitle: AppHelper.translate("scan_student_card_for_in_out"),
      isDisabled: isHoliday,
      disabledNote: "${AppHelper.translate("closed_label")}: $holidayNote",
      onTap: isHoliday ? null : () => _launchScanner(),
    );
  }

  Widget _buildEventOption(CustomAttendanceSessionModel event) {
    return _buildOptionItem(
      icon: EvaIcons.starOutline,
      color: Colors.blue,
      title: event.title,
      subtitle: "${AppHelper.translate("time_label")}: ${event.startTime} - ${event.endTime}",
      isDisabled: event.isClosed,
      disabledNote: AppHelper.translate("session_closed_note"),
      onTap: event.isClosed ? null : () => _launchScanner(eventId: event.id, eventTitle: event.title),
    );
  }

  // === REUSABLE COMPONENT BUILDER (SOFT MINIMALIST) ===
  Widget _buildOptionItem({
    required IconData icon,
    required Color color,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
    bool isDisabled = false,
    String? disabledNote,
  }) {
    final effectiveColor = isDisabled ? Theme.of(context).disabledColor : color;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: effectiveColor.withOpacity(0.06),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: effectiveColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, size: 24, color: effectiveColor),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                          color: isDisabled ? effectiveColor : Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      if (isDisabled && disabledNote != null)
                        Text(
                          disabledNote,
                          style: const TextStyle(
                            fontSize: 11,
                            color: Colors.redAccent,
                            fontWeight: FontWeight.w500,
                          ),
                        )
                      else
                        Text(
                          subtitle,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.3,
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                    ],
                  ),
                ),
                if (!isDisabled) ...[
                  const SizedBox(width: 12),
                  Icon(EvaIcons.arrowIosForwardOutline, size: 20, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.3)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
