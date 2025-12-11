import 'package:flutter/material.dart';
import 'package:syncfusion_flutter_gauges/gauges.dart';
import 'package:skulhub/constans/app_constants.dart';

class SfRadialGaugeChart extends StatelessWidget {
  final String title;
  final double value; // typically a percentage 0-100
  final Color primaryColor;

  const SfRadialGaugeChart({
    super.key,
    required this.title,
    required this.value,
    required this.primaryColor,
  });

  Color _getGradeColor(double grade) {
    if (grade >= 90) return Colors.green.shade700;
    if (grade >= 80) return Colors.lightGreen.shade700;
    if (grade >= 70) return Colors.orange.shade700;
    return Colors.red.shade700;
  }

  @override
  Widget build(BuildContext context) {
    final needleColor = _getGradeColor(value);

    return Container(
      padding: EdgeInsets.all(kSpacing),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(kBorderRadius),
        border: Border.all(color: Theme.of(context).colorScheme.onSurface.withOpacity(0.05)),
      ),
      child: Column(
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          Expanded(
            child: SfRadialGauge(
              axes: <RadialAxis>[
                RadialAxis(
                  minimum: 0,
                  maximum: 100,
                  ranges: <GaugeRange>[
                    GaugeRange(
                      startValue: 0,
                      endValue: 70,
                      color: Colors.red.shade300,
                      startWidth: 10,
                      endWidth: 10,
                    ),
                    GaugeRange(
                      startValue: 70,
                      endValue: 80,
                      color: Colors.orange.shade300,
                      startWidth: 10,
                      endWidth: 10,
                    ),
                    GaugeRange(
                      startValue: 80,
                      endValue: 100,
                      color: Colors.green.shade300,
                      startWidth: 10,
                      endWidth: 10,
                    ),
                  ],
                  pointers: <GaugePointer>[
                    NeedlePointer(
                      value: value.clamp(0.0, 100.0),
                      enableAnimation: true,
                      needleColor: needleColor,
                      tailStyle: TailStyle(color: needleColor, width: 3),
                      knobStyle: KnobStyle(knobRadius: 0.07, color: needleColor, borderColor: needleColor.withOpacity(0.5), borderWidth: 0.03),
                    ),
                  ],
                  annotations: <GaugeAnnotation>[
                    GaugeAnnotation(
                      widget: Text(
                        '${value.toStringAsFixed(1)}%',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: needleColor,
                        ),
                      ),
                      angle: 90,
                      positionFactor: 0.5,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
