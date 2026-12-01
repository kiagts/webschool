import 'package:material_ui/material_ui.dart';

class ExplorePromoBannerModel {
  final String id;
  final String tag;
  final String title;
  final String description;
  final String cta;
  final String route;
  final Color bgStart;
  final Color bgEnd;
  final IconData icon;

  ExplorePromoBannerModel({
    required this.id,
    required this.tag,
    required this.title,
    required this.description,
    required this.cta,
    required this.route,
    required this.bgStart,
    required this.bgEnd,
    required this.icon,
  });
}
