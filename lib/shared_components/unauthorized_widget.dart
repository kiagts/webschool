import 'package:material_ui/material_ui.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class UnauthorizedWidget extends StatelessWidget {
  const UnauthorizedWidget({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        spacing: 4,
        children: [
          Image.asset('assets/images/raster/unauthorized.png', height: 220),
          Text(AppHelper.translate('unauthorized_access'), textAlign: TextAlign.center),
        ],
      ),
    );
  }
}
