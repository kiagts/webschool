// import 'package:flutter/material.dart';
// import 'package:skulhub/config/themes/app_colors.dart';
// import 'package:syncfusion_flutter_charts/charts.dart';
// import 'package:skulhub/constans/app_constants.dart';
//
// import 'dashboard_model.dart';
//
// class SfColumnChart extends StatelessWidget {
//   final String title;
//   final List<ChartData> data;
//   final String xAxisTitle;
//   final String yAxisTitle;
//   final List<Color> palette;
//
//   const SfColumnChart({
//     super.key,
//     required this.title,
//     required this.data,
//     this.xAxisTitle = '',
//     this.yAxisTitle = '',
//     this.palette = const [AppColors.adminPrimary],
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
//       child: SfCartesianChart(
//         title: ChartTitle(text: title),
//         primaryXAxis: CategoryAxis(title: AxisTitle(text: xAxisTitle)),
//         primaryYAxis: NumericAxis(title: AxisTitle(text: yAxisTitle), minimum: 0),
//         series: <CartesianSeries>[
//           ColumnSeries<ChartData, String>(
//             dataSource: data,
//             xValueMapper: (ChartData sales, _) => sales.category,
//             yValueMapper: (ChartData sales, _) => sales.value,
//             // Use pointColorMapper to cycle colors
//             pointColorMapper: (ChartData sales, int index) => palette[index % palette.length],
//             dataLabelSettings: const DataLabelSettings(isVisible: true),
//             borderRadius: BorderRadius.circular(5),
//             enableTooltip: true,
//           ),
//         ],
//         palette: palette,
//       ),
//     );
//   }
// }
