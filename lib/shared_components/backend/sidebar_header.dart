import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:get/get.dart';
import 'package:percent_indicator/percent_indicator.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/config/themes/app_theme.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/theme_controller.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';

class SidebarHeader extends StatelessWidget {
  const SidebarHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final institutionSettingController = Get.find<InstitutionSettingController>();

    return Obx(
      () => Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            child: _ProgressIndicator(
              percent: 0.8,
              center: ImageWidget(
                imageUrl: institutionSettingController.schoolSetting.value?.logo ?? '',
                height: 45,
                width: 45,
                borderRadius: 45,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _TitleText(institutionSettingController.schoolSetting.value?.name ?? ''),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const _SubtitleText("Running Year : "),
                    Container(
                      decoration: BoxDecoration(color: kNotifColor, borderRadius: BorderRadius.circular(10)),
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2.5),
                      child: Text(
                        institutionSettingController.schoolSetting.value?.runningYear ?? '',
                        style: const TextStyle(fontSize: 9, color: Colors.white),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/* -----------------------------> COMPONENTS <------------------------------ */
class _ProgressIndicator extends StatelessWidget {
  const _ProgressIndicator({required this.percent, required this.center});

  final double percent;
  final Widget center;

  @override
  Widget build(BuildContext context) {
    return Obx(
      () {
        final themeController = Get.find<ThemeController>();
        return CircularPercentIndicator(
          radius: 30,
          lineWidth: 3.0,
          percent: percent,
          center: center,
          circularStrokeCap: CircularStrokeCap.round,

          linearGradient: AppTheme.primaryGradient,

          backgroundColor: themeController.isDark.value ? Theme.of(context).canvasColor : Colors.grey.shade200,

          // progressColor: Theme.of(context).primaryColor,
        );
      },
    );
  }
}

class _TitleText extends StatelessWidget {
  const _TitleText(this.data);

  final String data;

  @override
  Widget build(BuildContext context) {
    return Text(
      data.capitalize!,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, letterSpacing: 0.8),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}

class _SubtitleText extends StatelessWidget {
  const _SubtitleText(this.data);

  final String data;
  @override
  Widget build(BuildContext context) {
    return Text(
      data,
      style: TextStyle(fontSize: 11, color: kFontColorPallets[2]),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }
}
