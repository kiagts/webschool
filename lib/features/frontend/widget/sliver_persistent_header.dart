import 'package:material_ui/material_ui.dart';

class SliverPersistentHeaderWidget extends StatelessWidget {
  final double minHeight;
  final double maxHeight;
  final Widget child;

  const SliverPersistentHeaderWidget({
    super.key,
    this.minHeight = 60,
    this.maxHeight = 100,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return SliverPersistentHeader(
      pinned: true, // Stays fixed at the top
      floating: false,
      delegate: CustomHeaderDelegate(minHeight: minHeight, maxHeight: maxHeight, child: child),
    );
  }
}

// Custom Delegate for SliverPersistentHeader
class CustomHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double minHeight;
  final double maxHeight;
  final Widget child;

  CustomHeaderDelegate({
    required this.minHeight,
    required this.maxHeight,
    required this.child,
  });

  @override
  double get minExtent => minHeight;

  @override
  double get maxExtent => maxHeight;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return SizedBox.expand(child: child);
  }

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) {
    return true;
  }
}
