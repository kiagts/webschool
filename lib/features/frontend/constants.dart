import 'package:material_ui/material_ui.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

const kPrimaryColor = Color(0XFF063c6b);
const kSecondaryColor = Colors.orange;
const kTextColor = Color(0XFF282828);
const textColor = Color(0XFF282828);
double maxContentSize = 1300;

List<MenuUrlModel> menuUrl(String activeUrl) => [
  MenuUrlModel(title: AppHelper.translate('home').toTitleCase(), url: AppUrl.home, isActive: activeUrl == AppUrl.home),
  // MenuUrlModel(title: AppHelper.translate'pricing'), url: Url.pricing, isActive: activeUrl == Url.pricing),
  MenuUrlModel(title: AppHelper.translate('feature').toTitleCase(), url: AppUrl.feature, isActive: activeUrl == AppUrl.feature),
  MenuUrlModel(title: AppHelper.translate('about').toTitleCase(), url: AppUrl.about, isActive: activeUrl == AppUrl.about),
  // MenuUrlModel(title: AppHelper.translate'faqs'), url: Url.faq, isActive: activeUrl == Url.faq),
  MenuUrlModel(title: AppHelper.translate('contact').toTitleCase(), url: AppUrl.contact, isActive: activeUrl == AppUrl.contact),
];

class MenuUrlModel {
  final String title;
  final String? url;
  final bool isActive;
  final List<MenuUrlModel> subMenu;

  MenuUrlModel({
    required this.title,
    required this.url,
    required this.isActive,
    this.subMenu = const [],
  });
}
