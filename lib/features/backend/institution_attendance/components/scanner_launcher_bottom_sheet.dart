import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../views/attendance_records_screen.dart';
import '../views/barcode_attendance_screen.dart';
import '../views/dynamic_qr_attendance_screen.dart';

class ScannerLauncher {
  /// Panggil fungsi ini dari tombol di Dashboard atau Kartu Overview Absensi
  static void showOptions(
    BuildContext context, {
    CustomAttendanceSessionModel? initialEvent,
  }) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => _ScannerLauncherWidget(
        initialEvent: initialEvent,
      ),
    );
  }
}

class _ScannerLauncherWidget extends StatefulWidget {
  final CustomAttendanceSessionModel? initialEvent;

  const _ScannerLauncherWidget({this.initialEvent});

  @override
  State<_ScannerLauncherWidget> createState() => _ScannerLauncherWidgetState();
}

class _ScannerLauncherWidgetState extends State<_ScannerLauncherWidget> {
  final dbRefs = Get.find<FirestoreReferences>();

  bool isLoading = true;
  AttendanceSpecialCaseModel? todaySpecialCase;
  List<CustomAttendanceSessionModel> todayEvents = [];

  String? get _currentUserId => Get.isRegistered<UserController>() ? Get.find<UserController>().userData.value?.id : null;

  String? get _currentUserRole => Get.isRegistered<UserController>() ? Get.find<UserController>().userData.value?.role : null;

  /// Hanya bernilai true apabila user adalah Petugas Absensi Harian Sekolah (`isAttendanceOfficer`)
  /// atau Admin / Kepala Sekolah (`isAdminOrPrincipalRole`).
  /// Jika user hanya ditugaskan pada Custom Attendance tertentu, opsi Daily Attendance disembunyikan.
  bool get _canAccessDailyAttendance {
    if (CustomAttendanceSessionModel.isAdminOrPrincipalRole(_currentUserRole)) {
      return true;
    }
    if (!Get.isRegistered<UserController>()) return false;
    return Get.find<UserController>().isAttendanceOfficer;
  }

  @override
  void initState() {
    super.initState();
    _fetchTodaySchedule();
  }

  Future<void> _fetchTodaySchedule() async {
    try {
      final today = DateTime.now();
      final startOfDay = Timestamp.fromDate(
        DateTime(today.year, today.month, today.day),
      );
      final endOfDay = Timestamp.fromDate(
        DateTime(today.year, today.month, today.day, 23, 59, 59),
      );

      // 1. Cek Special Case (Hanya diperlukan jika user berhak mengakses Daily Attendance)
      if (_canAccessDailyAttendance) {
        final specialSnap = await dbRefs.attendanceSpecialCasesRef.where('date', isGreaterThanOrEqualTo: startOfDay).where('date', isLessThanOrEqualTo: endOfDay).limit(1).get();

        if (specialSnap.docs.isNotEmpty) {
          todaySpecialCase = AttendanceSpecialCaseModel.fromFirestore(
            specialSnap.docs.first,
          );
        }
      }

      // 2. Cek Custom Attendance yang aktif hari ini & sesuai penugasan petugas (`canUserActAsOfficer`)
      final eventSnap = await dbRefs.customAttendancesRef.where('is_closed', isEqualTo: false).get();

      final activeList = <CustomAttendanceSessionModel>[];
      for (final doc in eventSnap.docs) {
        final ev = CustomAttendanceSessionModel.fromFirestore(doc);
        if (ev.isActiveOnDate(today) && ev.canUserActAsOfficer(_currentUserId, _currentUserRole)) {
          activeList.add(ev);
        }
      }

      // Jika terdapat initialEvent yang dikirim dari tab aktif, urutkan agar tampil paling atas
      if (widget.initialEvent != null) {
        activeList.sort((a, b) {
          if (a.id == widget.initialEvent!.id) return -1;
          if (b.id == widget.initialEvent!.id) return 1;
          return a.startTime.compareTo(b.startTime);
        });
      } else {
        activeList.sort((a, b) => a.startTime.compareTo(b.startTime));
      }

      todayEvents = activeList;
    } catch (e) {
      debugPrint("Error fetching today's schedule: $e");
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  bool _verifyEventPermission(CustomAttendanceSessionModel? event) {
    if (event == null) {
      if (!_canAccessDailyAttendance) {
        AppSnackbar.error(
          context,
          AppHelper.translate('not_authorized_officer_scan_event'),
        );
        return false;
      }
      return true;
    }
    if (!event.canUserActAsOfficer(_currentUserId, _currentUserRole)) {
      AppSnackbar.error(
        context,
        AppHelper.translate('not_authorized_officer_scan_event'),
      );
      return false;
    }
    return true;
  }

  void _launchScanner({
    CustomAttendanceSessionModel? event,
    String? eventId,
    String? eventTitle,
  }) {
    if (!_verifyEventPermission(event)) return;
    if (event != null && !event.allowsTeacherScan) return;
    Navigator.pop(context);
    AppRoutes.pushGlobalScreen(
      child: BarcodeAttendanceScreen(
        eventId: event?.id ?? eventId,
        eventTitle: event?.title ?? eventTitle,
      ),
    );
  }

  void _launchDynamicQr({
    CustomAttendanceSessionModel? event,
    String? eventId,
    String? eventTitle,
  }) {
    if (!_verifyEventPermission(event)) return;
    if (event != null && !event.allowsStudentScan) return;
    Navigator.pop(context);
    AppRoutes.pushGlobalScreen(
      child: DynamicQrAttendanceScreen(
        eventId: event?.id ?? eventId,
        eventTitle: event?.title ?? eventTitle,
      ),
    );
  }

  void _launchEventRecords(CustomAttendanceSessionModel event) {
    Navigator.pop(context);
    AppRoutes.pushGlobalScreen(
      child: AttendanceRecordsScreen(
        isEventMode: true,
        initialSession: event,
        initialSessionId: event.id,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool canDaily = _canAccessDailyAttendance;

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
                      Text(
                        AppHelper.translate("student_attendance_options"),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AppHelper.translate("choose_scan_method_or_schedule"),
                        style: TextStyle(
                          fontSize: 11,
                          color: Theme.of(
                            context,
                          ).colorScheme.onSurface.withOpacity(0.5),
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
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withOpacity(0.7),
                    onPressed: () => Navigator.pop(context),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            if (isLoading)
              const Padding(
                padding: EdgeInsets.all(40.0),
                child: Center(child: LoadingAnimationWidget()),
              )
            else ...[
              // --- 1 & 2. METODE & JADWAL ABSENSI HARIAN (HANYA JIKA PETUGAS ABSENSI HARIAN / ADMIN) ---
              if (canDaily) ...[
                _buildOptionItem(
                  icon: EvaIcons.monitorOutline,
                  color: Colors.teal,
                  title: AppHelper.translate("qr_code_kiosk"),
                  subtitle: AppHelper.translate("open_fullscreen_scan"),
                  onTap: () => _launchDynamicQr(),
                ),
                const SizedBox(height: 6),
                _buildDailyOption(),
              ],

              // --- 3. JADWAL ABSENSI: EVENT & KEGIATAN HARI INI ---
              if (todayEvents.isNotEmpty) ...[
                if (canDaily) const SizedBox(height: 20),
                Text(
                  AppHelper.translate("todays_event"),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withOpacity(0.8),
                  ),
                ),
                const SizedBox(height: 12),
                ...todayEvents.map((event) => _buildEventOption(event)),
              ] else if (!canDaily) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Remix.calendar_todo_line,
                          size: 32,
                          color: Theme.of(context).disabledColor.withOpacity(0.4),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          AppHelper.translate("no_attendance_schedule"),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).disabledColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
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
    Color color = Colors.blue;
    IconData icon = EvaIcons.starOutline;
    if (event.category == 'prayer') {
      color = const Color(0xFF10B981);
      icon = Remix.sparkling_line;
    } else if (event.category == 'routine') {
      color = const Color(0xFF3B82F6);
      icon = Remix.sun_line;
    } else if (event.category == 'extracurricular') {
      color = const Color(0xFF8B5CF6);
      icon = Remix.medal_line;
    }

    final bool hasOfficerAccess = event.canUserActAsOfficer(
      _currentUserId,
      _currentUserRole,
    );
    final bool canTeacherScan = !event.isClosed && hasOfficerAccess && event.allowsTeacherScan;
    final bool canStudentScan = !event.isClosed && hasOfficerAccess && event.allowsStudentScan;
    final bool isSelectedInitial = widget.initialEvent?.id == event.id;

    final String officerNamesText = event.assignedOfficerNames.isNotEmpty ? event.assignedOfficerNames.join(', ') : '${event.assignedOfficerIds.length} ${AppHelper.translate("officer")}';

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: color.withOpacity(isSelectedInitial ? 0.10 : 0.06),
          borderRadius: BorderRadius.circular(18),
          border: isSelectedInitial ? Border.all(color: color.withOpacity(0.35), width: 1.2) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: canTeacherScan
                  ? () => _launchScanner(
                      event: event,
                      eventId: event.id,
                      eventTitle: event.title,
                    )
                  : (canStudentScan
                        ? () => _launchDynamicQr(
                            event: event,
                            eventId: event.id,
                            eventTitle: event.title,
                          )
                        : null),
              borderRadius: BorderRadius.circular(14),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(icon, size: 22, color: color),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                event.title,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: -0.3,
                                  color: Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2.5,
                              ),
                              decoration: BoxDecoration(
                                color: color.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                event.scheduleTypeBadgeLabel,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                  color: color,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          "${AppHelper.translate("time_label")}: ${event.startTime} - ${event.endTime} • ${event.formattedScheduleLabel}",
                          style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withOpacity(0.55),
                          ),
                        ),
                        if (event.assignedOfficerIds.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            "${AppHelper.translate("officer")}: $officerNamesText",
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w500,
                              color: color.withOpacity(0.85),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildMiniActionBtn(
                    icon: Remix.bar_chart_box_line,
                    label: AppHelper.translate("records_label"),
                    color: const Color(0xFF0EA5E9),
                    onTap: () => _launchEventRecords(event),
                  ),
                ),
                if (canTeacherScan) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildMiniActionBtn(
                      icon: Remix.qr_scan_2_line,
                      label: AppHelper.translate("teacher_scans_student_btn"),
                      color: color,
                      onTap: () => _launchScanner(
                        event: event,
                        eventId: event.id,
                        eventTitle: event.title,
                      ),
                    ),
                  ),
                ],
                if (canStudentScan) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildMiniActionBtn(
                      icon: Remix.qr_code_line,
                      label: AppHelper.translate("show_qr_for_student_btn"),
                      color: Colors.teal,
                      onTap: () => _launchDynamicQr(
                        event: event,
                        eventId: event.id,
                        eventTitle: event.title,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniActionBtn({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Theme.of(context).cardColor,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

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
      padding: const EdgeInsets.only(bottom: 14),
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
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurface.withOpacity(0.5),
                          ),
                        ),
                    ],
                  ),
                ),
                if (!isDisabled) ...[
                  const SizedBox(width: 12),
                  Icon(
                    EvaIcons.arrowIosForwardOutline,
                    size: 20,
                    color: Theme.of(
                      context,
                    ).colorScheme.onSurface.withOpacity(0.3),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
