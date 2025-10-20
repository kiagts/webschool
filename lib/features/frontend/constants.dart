import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/config/routes/app_url.dart';

const kPrimaryColor = Color(0XFF063c6b);
const kSecondaryColor = Colors.orange;
const kTextColor = Color(0XFF282828);
const textColor = Color(0XFF282828);
double maxContentSize = 1300;

List<MenuUrlModel> menuUrl(String activeUrl) => [
  MenuUrlModel(title: tr('home'), url: AppUrl.home, isActive: activeUrl == AppUrl.home),
  // MenuUrlModel(title: tr('pricing'), url: Url.pricing, isActive: activeUrl == Url.pricing),
  MenuUrlModel(title: tr('feature'), url: AppUrl.feature, isActive: activeUrl == AppUrl.feature),
  MenuUrlModel(title: tr('about'), url: AppUrl.about, isActive: activeUrl == AppUrl.about),
  // MenuUrlModel(title: tr('faqs'), url: Url.faq, isActive: activeUrl == Url.faq),
  MenuUrlModel(title: tr('contact'), url: AppUrl.contact, isActive: activeUrl == AppUrl.contact),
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
