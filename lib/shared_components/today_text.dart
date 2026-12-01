import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class TodayText extends StatelessWidget {
  const TodayText({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 200),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(AppHelper.translate("today_label"), style: Theme.of(context).textTheme.bodySmall),
          Text(DateFormat.yMMMEd().format(DateTime.now())),
        ],
      ),
    );
  }
}
