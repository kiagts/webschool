// import 'package:flutter/material.dart';
// import 'package:skulhub/config/themes/app_colors.dart';
// import 'package:syncfusion_flutter_charts/charts.dart';
// import 'package:skulhub/constans/app_constants.dart';
//
// import 'dashboard_model.dart';
// // Note: Removed the duplicate/incorrect 'import 'dashboard_model.dart';'
//
// class SfCircularChart extends StatelessWidget {
//   // 1. INPUT PARAMETERS for the custom widget
//   final String title;
//   final List<ChartData> data; // This holds the raw data (List<ChartData>)
//   final LegendPosition legendPosition;
//   final double innerRadius; // 0 for Pie, > 0 for Doughnut
//   final List<Color> palette;
//
//   const SfCircularChart({
//     super.key,
//     required this.title,
//     required this.data,
//     this.legendPosition = LegendPosition.right, // Using 'right' as default for better desktop layout
//     this.innerRadius = 60,
//     this.palette = AppColors.chartPalette,
//   });
//
//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding: EdgeInsets.all(kSpacing),
//       decoration: BoxDecoration(
//         color: Theme.of(context).cardColor,
//         borderRadius: BorderRadius.circular(kBorderRadius),
//         border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
//       ),
//       // 2. THIS CALLS THE SYNCFUSION WIDGET
//       // The issue was here: the parameters were mixed up.
//       child: SfCircularChart(
//         // Fix 1: Use ChartTitle widget for the title string
//         title: title,
//
//         data: [],
//         // Fix 3 (CRITICAL): Use 'series' parameter (not 'data') to pass the list of chart series.
//         // se: <CircularSeries>[
//         //   DoughnutSeries<ChartData, String>(
//         //     dataSource: data,
//         //     xValueMapper: (ChartData data, _) => data.category,
//         //     yValueMapper: (ChartData data, _) => data.value,
//         //     innerRadius: '$innerRadius%',
//         //     dataLabelSettings: const DataLabelSettings(
//         //       isVisible: true,
//         //       labelPosition: ChartDataLabelPosition.outside,
//         //       connectorLineSettings: ConnectorLineSettings(type: ConnectorType.curve),
//         //       textStyle: TextStyle(fontWeight: FontWeight.bold),
//         //     ),
//         //     enableTooltip: true,
//         //   ),
//         // ],
//         palette: palette,
//       ),
//     );
//   }
// }
