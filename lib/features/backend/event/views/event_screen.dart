// event_screen.dart
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/svg.dart';
import 'package:skulhub/constans/assets_path.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class EventScreen extends StatefulWidget {
  const EventScreen({super.key});

  @override
  State<EventScreen> createState() => _EventScreenState();
}

class _EventScreenState extends State<EventScreen> {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: Colors.transparent, // Mengikuti background global dari wrapper utama
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // === HEADER (Title & Subtitle) ===
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppHelper.translate("events_label"),
                  style: TextStyle(
                    fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  AppHelper.translate("discover_public_events"),
                  style: TextStyle(fontSize: 13, color: Theme.of(context).disabledColor),
                ),
              ],
            ),
          ),

          // === CONTENT MAIN CARD CARD ===
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200, width: 1.5),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          height: ResponsiveBuilder.isDesktop(context) ? 220 : 160,
                          child: SvgPicture.asset(ImageVectorPath.happy2, fit: BoxFit.contain),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          AppHelper.translate('select_your_classroom').toSentenceCase(),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          AppHelper.translate('learning_your_academic_lesson').toSentenceCase(),
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context).disabledColor,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
