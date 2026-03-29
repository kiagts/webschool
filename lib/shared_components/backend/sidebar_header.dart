import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class SidebarHeader extends StatelessWidget {
  const SidebarHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final institutionSettingController = Get.find<InstitutionSettingController>();

    return Obx(() {
      final settings = institutionSettingController.schoolSetting.value;
      final semesterText = settings?.semester ?? '';
      final runningYear = settings?.runningYear ?? '';
      final schoolName = settings?.name ?? 'Institution Name';
      final logoUrl = settings?.logo ?? '';

      return Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Left: Logo (Progress Indicator Removed)
            ImageWidget(
              imageUrl: logoUrl,
              height: 52,
              width: 52,
              borderRadius: 52,
            ),
            const SizedBox(width: 14),

            // Right: Text Data
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _TitleText(schoolName),
                  const SizedBox(height: 6),

                  // Badges Row (Compact & Modern)
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (runningYear.isNotEmpty)
                        _ModernBadge(
                          text: runningYear,
                          icon: Icons.calendar_today_rounded,
                          color: kNotifColor,
                        ),
                      if (semesterText.isNotEmpty)
                        _ModernBadge(
                          text: AppHelper.translate(semesterText),
                          icon: Icons.school_rounded,
                          color: Theme.of(context).primaryColor,
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    });
  }
}

/* -----------------------------> COMPONENTS <------------------------------ */

class _TitleText extends StatelessWidget {
  const _TitleText(this.data);

  final String data;

  @override
  Widget build(BuildContext context) {
    return Text(
      data.capitalize ?? data,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.3,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _ModernBadge extends StatelessWidget {
  const _ModernBadge({
    required this.text,
    required this.icon,
    required this.color,
  });

  final String text;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final backgroundColor = color.withOpacity(0.12);

    return Container(
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 10, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
