// sidebar_header.dart
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class SidebarHeader extends StatelessWidget {
  final bool insideDrawer;

  const SidebarHeader({super.key, this.insideDrawer = false});

  @override
  Widget build(BuildContext context) {
    final institutionSettingController = Get.find<InstitutionSettingController>();
    final primaryColor = Theme.of(context).primaryColor;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Palet gradasi dari AppTheme (Biru ke Pink/Merah Soft)
    const Color gradStart = Color(0xFF6A82FB);
    const Color gradEnd = Color(0xFFFC5C7D);

    return Obx(() {
      final settings = institutionSettingController.schoolSetting.value;
      final semesterText = settings?.semester ?? '';
      final runningYear = settings?.runningYear ?? '2026-2027';
      final schoolName = settings?.name ?? 'Institution Name';

      // --- Logika Progress Bar Semester ---
      final String semLower = semesterText.toLowerCase();
      final bool isOdd = semLower.contains('odd') || semLower.contains('ganjil') || semLower == '1';
      final double progressValue = isOdd ? 0.3 : 0.8;
      final String displaySemester = AppHelper.translate(semesterText).toUpperCase();

      return Container(
        width: double.infinity,
        margin: const EdgeInsets.fromLTRB(14, 20, 14, 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          // Panel "Soft Kotak" bergaya Glassmorphism
          color: isDark ? Colors.white.withOpacity(0.03) : primaryColor.withOpacity(0.04),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark ? Colors.white.withOpacity(0.05) : primaryColor.withOpacity(0.1),
            width: 1, // Garis tepi sangat tipis dan elegan
          ),
          boxShadow: [
            BoxShadow(
              color: primaryColor.withOpacity(0.02),
              blurRadius: 10,
              spreadRadius: 2,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Nama Sekolah (Sangat clean, tanpa logo)
            Text(
              schoolName,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                height: 1.2,
                letterSpacing: 0.5,
                color: Theme.of(context).colorScheme.onSurface,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),

            // Indikator Academic Year & Status Aktif
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor.withOpacity(0.5),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: primaryColor.withOpacity(0.15)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(EvaIcons.calendarOutline, size: 12, color: primaryColor),
                  const SizedBox(width: 6),
                  Text(
                    "AY $runningYear",
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Titik hijau neon ala Sci-Fi
                  Container(
                    width: 4,
                    height: 4,
                    decoration: const BoxDecoration(color: Color(0xFF38ef7d), shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    "ACTIVE",
                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFF38ef7d), letterSpacing: 0.5),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 10),

            // --- FUTURISTIC SEMESTER PROGRESS INDICATOR ---
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "SEMESTER PROGRESS",
                  style: TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    color: Theme.of(context).disabledColor,
                  ),
                ),
                Text(
                  displaySemester.isEmpty ? "N/A" : displaySemester,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    color: isOdd ? gradStart : gradEnd,
                    letterSpacing: 1.0,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),

            // Linear Progress Bar (Tipis, Glow, dan Seamless)
            LayoutBuilder(
              builder: (context, constraints) {
                return Container(
                  height: 4, // Ketebalan bar dibuat tipis 4px
                  width: constraints.maxWidth,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white10 : Colors.black.withOpacity(0.05),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 1200),
                        curve: Curves.easeOutQuart,
                        width: constraints.maxWidth * progressValue,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [gradStart, gradEnd],
                            begin: Alignment.centerLeft,
                            end: Alignment.centerRight,
                          ),
                          borderRadius: BorderRadius.circular(4),
                          boxShadow: [
                            BoxShadow(
                              color: gradEnd.withOpacity(0.4), // Soft Glow merah/pink
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                      // Titik Glow putih menyala di ujung progress bar
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 1200),
                        curve: Curves.easeOutQuart,
                        left: (constraints.maxWidth * progressValue) - 4,
                        top: -2,
                        child: Container(
                          height: 8,
                          width: 8,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                            boxShadow: [BoxShadow(color: Colors.white, blurRadius: 4, spreadRadius: 1)],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      );
    });
  }
}
