import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class ProgressCardData {
  final int totalUndone;
  final int totalTaskInProress;

  const ProgressCardData({required this.totalUndone, required this.totalTaskInProress});
}

class ProgressCard extends StatelessWidget {
  const ProgressCard({required this.data, required this.onPressedCheck, super.key});

  final ProgressCardData data;
  final Function() onPressedCheck;

  @override
  Widget build(BuildContext context) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(kBorderRadius)),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(kBorderRadius),
            child: Align(
              alignment: Alignment.bottomRight,
              child: Transform.translate(
                offset: const Offset(10, 30),
                child: SizedBox(height: 200, width: 200, child: SvgPicture.asset(ImageVectorPath.happy2, fit: BoxFit.fitHeight)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: kSpacing, top: kSpacing),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("you_have_undone_tasks", args: [data.totalUndone.toString()]),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                Text(AppHelper.translate("tasks_are_in_progress", args: [data.totalTaskInProress.toString()]), style: TextStyle()),
                const SizedBox(height: kSpacing),
                ElevatedButton(
                  onPressed: onPressedCheck,
                  child: Text(AppHelper.translate("check_label")),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
