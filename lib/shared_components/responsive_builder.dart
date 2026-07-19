import 'package:flutter/material.dart';

class ResponsiveBuilder extends StatelessWidget {
  const ResponsiveBuilder({
    required this.mobileBuilder,
    this.tabletBuilder,
    required this.desktopBuilder,
    super.key,
  });

  final Widget Function(
    BuildContext context,
    BoxConstraints constraints,
  )
  mobileBuilder;

  final Widget Function(
    BuildContext context,
    BoxConstraints constraints,
  )?
  tabletBuilder;

  final Widget Function(
    BuildContext context,
    BoxConstraints constraints,
  )
  desktopBuilder;

  static bool isMobile(BuildContext context) => MediaQuery.of(context).size.width < 650;

  static bool isTablet(BuildContext context) => MediaQuery.of(context).size.width < 1250 && MediaQuery.of(context).size.width >= 650;

  static bool isDesktop(BuildContext context) => MediaQuery.of(context).size.width >= 1250 || MediaQuery.of(context).orientation == Orientation.landscape;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (MediaQuery.of(context).size.width >= 1250) {
          return desktopBuilder(context, constraints);
        } else if (MediaQuery.of(context).size.width >= 650) {
          return tabletBuilder != null ? tabletBuilder!(context, constraints) : mobileBuilder(context, constraints);
        } else {
          return mobileBuilder(context, constraints);
        }
      },
    );
  }
}
