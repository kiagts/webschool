import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class MonitorStatsBoard extends StatelessWidget {
  final String activeFilter;
  final int total, submitted, working, pending, issues;
  final Function(String) onFilterChanged;

  const MonitorStatsBoard({
    super.key,
    required this.activeFilter,
    required this.total,
    required this.submitted,
    required this.working,
    required this.pending,
    required this.issues,
    required this.onFilterChanged,
  });

  bool _isFilterMatch(String filterKey, String label) {
    final normActive = activeFilter.trim().toLowerCase();
    return normActive == filterKey.toLowerCase() || normActive == label.trim().toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = ResponsiveBuilder.isMobile(context);
    final primaryColor = const Color(0xFF6366F1);

    final cards = [
      _buildStatCard(
        context,
        filterKey: 'total',
        label: AppHelper.translate('total'),
        count: total,
        totalStudents: total,
        icon: EvaIcons.peopleOutline,
        color: primaryColor,
        showShareBar: false,
      ),
      _buildStatCard(
        context,
        filterKey: 'working',
        label: AppHelper.translate('working'),
        count: working,
        totalStudents: total,
        icon: EvaIcons.edit2Outline,
        color: const Color(0xFF3B82F6),
        showShareBar: true,
      ),
      _buildStatCard(
        context,
        filterKey: 'submitted',
        label: AppHelper.translate('submitted'),
        count: submitted,
        totalStudents: total,
        icon: EvaIcons.checkmarkCircle2Outline,
        color: const Color(0xFF10B981),
        showShareBar: true,
      ),
      _buildStatCard(
        context,
        filterKey: 'pending',
        label: AppHelper.translate('pending'),
        count: pending,
        totalStudents: total,
        icon: EvaIcons.clockOutline,
        color: const Color(0xFF64748B),
        showShareBar: true,
      ),
      _buildStatCard(
        context,
        filterKey: 'issues',
        label: AppHelper.translate('issues'),
        count: issues,
        totalStudents: total,
        icon: EvaIcons.alertTriangleOutline,
        color: issues > 0 ? const Color(0xFFEF4444) : const Color(0xFF94A3B8),
        showShareBar: true,
      ),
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
                  child: SizedBox(width: 142, child: c),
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
        childAspectRatio: 1.55,
        children: cards,
      );
    }
  }

  Widget _buildStatCard(
    BuildContext context, {
    required String filterKey,
    required String label,
    required int count,
    required int totalStudents,
    required IconData icon,
    required Color color,
    required bool showShareBar,
  }) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isSelected = _isFilterMatch(filterKey, label);
    final double ratio = totalStudents > 0 ? (count / totalStudents).clamp(0.0, 1.0) : 0.0;
    final int pct = (ratio * 100).round();

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => onFilterChanged(filterKey),
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: isSelected ? color.withOpacity(isDark ? 0.18 : 0.09) : (isDark ? const Color(0xFF1E293B) : Colors.white),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? color.withOpacity(0.65) : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
              width: isSelected ? 1.5 : 1.0,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: color.withOpacity(isDark ? 0.15 : 0.12),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : [
                    if (!isDark)
                      BoxShadow(
                        color: Colors.black.withOpacity(0.02),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                  ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 14, color: color),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white70 : const Color(0xFF475569),
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    count.toString(),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  if (showShareBar)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.10),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$pct%',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: color,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              // Progress share bar menggunakan LayoutBuilder agar akurat 100% sesuai lebar kartu
              LayoutBuilder(
                builder: (context, constraints) {
                  final double fillWidth = showShareBar ? (constraints.maxWidth * ratio).clamp(0.0, constraints.maxWidth) : constraints.maxWidth;
                  return Container(
                    height: 3.5,
                    width: constraints.maxWidth,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withOpacity(0.06) : color.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    alignment: Alignment.centerLeft,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 350),
                      curve: Curves.easeOutCubic,
                      height: 3.5,
                      width: fillWidth,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
