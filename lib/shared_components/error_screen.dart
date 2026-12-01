import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/shared_components/backend/widget/dynamic_button.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class ErrorScreen extends StatelessWidget {
  const ErrorScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Image(image: AssetImage('assets/images/raster/404.png'), width: 250),
            const SizedBox(height: 15),
            DynamicButton(
              onTap: () => context.go(AppUrl.dashboard),
              builder: (isHovered) => Text(AppHelper.translate('home').toTitleCase()),
              backgroundColor: Theme.of(context).colorScheme.primary,
              hoverColor: Theme.of(context).colorScheme.secondary,
            ),
          ],
        ),
      ),
    );
  }
}
