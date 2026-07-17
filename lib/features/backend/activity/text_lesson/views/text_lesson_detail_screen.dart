import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class TextLessonDetailScreen extends StatefulWidget {
  final Activity activity;
  const TextLessonDetailScreen({super.key, required this.activity});

  @override
  State<TextLessonDetailScreen> createState() => _TextLessonDetailScreenState();
}

class _TextLessonDetailScreenState extends State<TextLessonDetailScreen> with WidgetsBindingObserver {
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _showTitleInAppBar = ValueNotifier<bool>(false);
  final ValueNotifier<double> _readingProgress = ValueNotifier<double>(0.0);

  // --- Reading Logic State ---
  double _fontSize = 12;
  Timer? _timer;
  int _secondsElapsed = 0;
  int _requiredSeconds = 10; // Default minimum
  bool _isThresholdMet = false;
  int _totalWordCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this); // Monitor app lifecycle
    _scrollController.addListener(_onScroll);
    _calculateReadingRequirements();
    _startTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _stopTimer();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _showTitleInAppBar.dispose();
    _readingProgress.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Pause timer if user leaves the app to prevent cheating/backgrounding
    if (state == AppLifecycleState.paused) {
      _stopTimer();
    } else if (state == AppLifecycleState.resumed && !_isThresholdMet) {
      _startTimer();
    }
  }

  // --- Logic Helpers ---

  void _calculateReadingRequirements() {
    // 1. Estimate Word Count
    int words = 0;
    if (widget.activity.lessonTextContent != null) {
      for (var content in widget.activity.lessonTextContent!) {
        // FIX: Handle Map/Dynamic content safely
        String textToProcess = '';

        if (content is Map) {
          // If it's a Map, try to grab common keys, otherwise convert whole object to string
          textToProcess = content['content']?.toString() ?? content['text']?.toString() ?? content['datas']?.toString() ?? content.toString();
        } else {
          textToProcess = content.toString();
        }

        // Regex to strip HTML tags and count words
        String cleanText = textToProcess.replaceAll(RegExp(r'<[^>]*>'), '');
        words += cleanText.split(RegExp(r'\s+')).length;
      }
    }
    _totalWordCount = words;

    // 2. Calculate Estimate (Avg reading speed: 200 wpm)
    // Formula: Words / 200 * 60 seconds
    double estimatedTotalSeconds = (words / 200) * 60;

    // 3. Set Threshold: User must read for at least 50% of estimated time
    // But cap it between 10 seconds (min) and 120 seconds (max) for UX
    _requiredSeconds = (estimatedTotalSeconds * 0.5).round().clamp(10, 120);

    // Safety check for very short content
    if (words < 50) _requiredSeconds = 5;
  }

  void _startTimer() {
    if (_isThresholdMet) return;
    _stopTimer();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        _secondsElapsed++;
        if (_secondsElapsed >= _requiredSeconds) {
          _isThresholdMet = true;
          _stopTimer();
          // Optional: You could trigger a haptic feedback here
        }
      });
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    _showTitleInAppBar.value = _scrollController.offset > 50;

    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.offset;
    if (maxScroll > 0) {
      _readingProgress.value = (currentScroll / maxScroll).clamp(0.0, 1.0);
    }
  }

  void _handleCompletion() {
    if (!_isThresholdMet) {
      int remaining = _requiredSeconds - _secondsElapsed;
      AppSnackbar.info(context, "Please read for $remaining more seconds.");
      return;
    }
    // Logic to mark activity as done goes here
    AppRoutes.goBack(context: context);
  }

  // --- UI Builders ---

  void _showTextSettings() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Text Size", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                      IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(EvaIcons.close)),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      const Icon(EvaIcons.textOutline, size: 16),
                      Expanded(
                        child: Slider(
                          value: _fontSize,
                          min: 12.0,
                          max: 22.0,
                          divisions: 10,
                          activeColor: Theme.of(context).primaryColor,
                          label: _fontSize.round().toString(),
                          onChanged: (val) {
                            setModalState(() => _fontSize = val); // Update modal UI
                            setState(() => _fontSize = val); // Update screen UI
                          },
                        ),
                      ),
                      const Icon(EvaIcons.textOutline, size: 28),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    // Background Color Logic
    final backgroundColor = isDesktop ? (isDarkMode ? theme.canvasColor : Colors.grey.shade100) : theme.cardColor;

    return Scaffold(
      backgroundColor: backgroundColor,
      // --- INTERACTIVE FAB ---
      floatingActionButton: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: _isThresholdMet ? 140 : 160,
        child: FloatingActionButton.extended(
          onPressed: _isThresholdMet ? _handleCompletion : null, // Disabled until timer done
          backgroundColor: _isThresholdMet ? theme.primaryColor : theme.disabledColor.withOpacity(0.5),
          elevation: _isThresholdMet ? 4 : 0,
          label: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (!_isThresholdMet) ...[
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    value: _secondsElapsed / _requiredSeconds,
                    color: Colors.white,
                    backgroundColor: Colors.white.withOpacity(0.3),
                  ),
                ),
                const SizedBox(width: 8),
                Text("Wait ${_requiredSeconds - _secondsElapsed}s", style: const TextStyle(color: Colors.white)),
              ] else ...[
                const Icon(EvaIcons.checkmarkCircle2, color: Colors.white),
                const SizedBox(width: 8),
                const Text(
                  "Done",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                ),
              ],
            ],
          ),
        ),
      ),
      body: SafeArea(
        child: CustomScrollView(
          controller: _scrollController,
          slivers: [
            // 1. App Bar
            SliverAppBar(
              floating: true,
              pinned: true,
              elevation: 0,
              backgroundColor: theme.cardColor,
              leading: IconButton(
                onPressed: () => AppRoutes.goBack(context: context),
                icon: Icon(EvaIcons.arrowBack, color: theme.iconTheme.color),
              ),
              title: ValueListenableBuilder<bool>(
                valueListenable: _showTitleInAppBar,
                builder: (context, show, child) => AnimatedOpacity(
                  opacity: show ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Text(widget.activity.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
              actions: [
                IconButton(
                  onPressed: _showTextSettings,
                  icon: Icon(EvaIcons.textOutline, color: theme.iconTheme.color),
                  tooltip: "Text Settings",
                ),
                const SizedBox(width: 8),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(4),
                child: ValueListenableBuilder<double>(
                  valueListenable: _readingProgress,
                  builder: (context, progress, _) => LinearProgressIndicator(
                    value: progress,
                    backgroundColor: theme.dividerColor.withOpacity(0.1),
                    valueColor: AlwaysStoppedAnimation<Color>(theme.primaryColor),
                    minHeight: 4,
                  ),
                ),
              ),
            ),

            // 2. Content Body
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: isDesktop ? 0 : kSpacing, vertical: kSpacing),
              sliver: SliverToBoxAdapter(
                child: Center(
                  child: Container(
                    constraints: BoxConstraints(maxWidth: isDesktop ? 800 : double.infinity),
                    margin: isDesktop ? const EdgeInsets.all(24) : EdgeInsets.zero,
                    padding: isDesktop ? const EdgeInsets.all(40) : EdgeInsets.zero,
                    decoration: isDesktop
                        ? BoxDecoration(
                            color: theme.cardColor,
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 4))],
                          )
                        : null,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Metadata Header
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: theme.primaryColor.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                "TEXT LESSON",
                                style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: theme.primaryColor, letterSpacing: 1.2),
                              ),
                            ),
                            const Spacer(),
                            Icon(EvaIcons.clockOutline, size: 14, color: Colors.grey.shade500),
                            const SizedBox(width: 4),
                            // Show total estimate based on calculation
                            Text(
                              "${(_totalWordCount / 200).ceil()} min read",
                              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),

                        // Title
                        Text(
                          widget.activity.title,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                            height: 1.3,
                            color: theme.colorScheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 24),
                        Divider(height: 1, color: theme.dividerColor),
                        const SizedBox(height: 24),

                        // Content List
                        if (widget.activity.lessonTextContent != null)
                          ListView.separated(
                            physics: const NeverScrollableScrollPhysics(),
                            shrinkWrap: true,
                            padding: EdgeInsets.zero,
                            itemCount: widget.activity.lessonTextContent!.length,
                            separatorBuilder: (context, index) => const SizedBox(height: 24),
                            itemBuilder: (context, index) {
                              return CustomContentWidget(
                                data: widget.activity.lessonTextContent![index],
                                fontSize: _fontSize, // Pass dynamic font size
                                isTranslatable: widget.activity.isTranslatable ?? false,
                                sourceLang: widget.activity.sourceLang ?? 'en',
                                targetLang: widget.activity.targetLang ?? 'id',
                              );
                            },
                          ),

                        // Padding to prevent FAB from overlapping content
                        const SizedBox(height: 120),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
