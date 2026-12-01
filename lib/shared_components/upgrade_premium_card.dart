import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class UpgradePremiumCard extends StatelessWidget {
  const UpgradePremiumCard({required this.onPressed, this.backgroundColor, super.key});

  final Color? backgroundColor;
  final Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      borderRadius: BorderRadius.circular(kBorderRadius),
      color: backgroundColor ?? Theme.of(context).cardColor,
      child: InkWell(
        borderRadius: BorderRadius.circular(kBorderRadius),
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minWidth: 150, maxWidth: 250, minHeight: 150, maxHeight: 250),
          padding: const EdgeInsets.all(10),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 80),
                child: SvgPicture.asset(ImageVectorPath.happy, fit: BoxFit.contain),
              ),
              const Padding(padding: EdgeInsets.all(10), child: _Info()),
            ],
          ),
        ),
      ),
    );
  }
}

class _Info extends StatelessWidget {
  const _Info();

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [_title(), const SizedBox(height: 2), _subtitle(), const SizedBox(height: 10), _price()]);
  }

  Widget _title() {
    return Text(AppHelper.translate("upgrade_your_account"));
  }

  Widget _subtitle() {
    return Text(AppHelper.translate("in_order_to_get_full_access"), style: Theme.of(AppRoutes.rootNavigatorKey.currentContext!).textTheme.bodySmall);
  }

  Widget _price() {
    return Container(
      decoration: BoxDecoration(color: Colors.white.withOpacity(.1), borderRadius: BorderRadius.circular(5)),
      padding: const EdgeInsets.all(10),
      child: RichText(
        text: TextSpan(
          style: TextStyle(fontSize: 10, color: kFontColorPallets[0], fontWeight: FontWeight.w200),
          children: [
            const TextSpan(text: "10\$ "),
            TextSpan(
              text: "per month",
              style: TextStyle(color: kFontColorPallets[1]),
            ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }
}
