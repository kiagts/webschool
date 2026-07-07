import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class MonitorStatsBoard extends StatelessWidget {
  final String activeFilter;
  final int total, submitted, working, pending, issues;
  final Function(String) onFilterChanged;

  const MonitorStatsBoard({super.key, required this.activeFilter, required this.total, required this.submitted, required this.working, required this.pending, required this.issues, required this.onFilterChanged});

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBuilder.isMobile(context);
    final cards = [
      _buildStatCard(context, AppHelper.translate('total'), total, EvaIcons.peopleOutline, Theme.of(context).primaryColor),
      _buildStatCard(context, AppHelper.translate('working'), working, EvaIcons.edit2Outline, const Color(0xFF3B82F6)),
      _buildStatCard(context, AppHelper.translate('submitted'), submitted, EvaIcons.checkmarkCircle2Outline, const Color(0xFF10B981)),
      _buildStatCard(context, AppHelper.translate('pending'), pending, EvaIcons.clockOutline, Colors.grey.shade500),
      _buildStatCard(context, AppHelper.translate('issues'), issues, EvaIcons.alertTriangleOutline, issues > 0 ? const Color(0xFFF59E0B) : Colors.grey.shade400),
    ];

    if (isMobile) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        child: Row(
          children: cards
              .map(
                (c) => Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: SizedBox(width: 130, child: c),
                ),
              )
              .toList(),
        ),
      );
    } else {
      return GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 5,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.6,
        children: cards,
      );
    }
  }

  Widget _buildStatCard(BuildContext context, String label, int count, IconData icon, Color color) {
    bool isSelected = activeFilter == label;
    return GestureDetector(
      onTap: () => onFilterChanged(label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? color.withOpacity(0.5) : Theme.of(context).dividerColor.withOpacity(0.04), width: isSelected ? 1.5 : 1),
          boxShadow: isSelected ? [] : [BoxShadow(color: Colors.black.withOpacity(0.015), blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: color),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(fontSize: 12, color: color.withOpacity(0.8), fontWeight: FontWeight.w600),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              count.toString(),
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color),
            ),
          ],
        ),
      ),
    );
  }
}
