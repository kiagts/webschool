// shared_components/backend/dashboard_chart_placeholder.dart
import 'package:flutter/material.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class DashboardChartPlaceholder extends StatelessWidget {
  final String title;
  final String chartType;
  final Widget? content;

  const DashboardChartPlaceholder({
    super.key,
    required this.title,
    required this.chartType,
    this.content,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(kSpacing),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(kBorderRadius),
        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title.toTitleCase(),
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          Divider(height: kSpacing * 2, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1)),
          Expanded(
            child: Center(
              // This is the placeholder area for the Syncfusion chart
              child:
                  content ??
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.insert_chart_outlined,
                        size: 40,
                        color: Theme.of(context).colorScheme.primary.withOpacity(0.5),
                      ),
                      SizedBox(height: kSpacing),
                      Text(
                        'Insert Syncfusion $chartType Chart here.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
