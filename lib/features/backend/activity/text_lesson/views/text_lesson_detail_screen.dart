import 'dart:async';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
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

  // --- Design Variables (Senada dengan StudyProgram) ---
  bool get _isDark => Theme.of(context).brightness == Brightness.dark;
  Color get _cardBg => Theme.of(context).cardColor;
  Color get _scaffoldBg => Theme.of(context).scaffoldBackgroundColor;
  Color get _borderColor => _isDark ? Colors.white.withOpacity(0.05) : Theme.of(context).dividerColor.withOpacity(0.08);
  Color get _textMain => Theme.of(context).colorScheme.onSurface;
  Color get _textSub => Theme.of(context).colorScheme.onSurface.withOpacity(0.5);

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
    if (state == AppLifecycleState.paused) {
      _stopTimer();
    } else if (state == AppLifecycleState.resumed && !_isThresholdMet) {
      _startTimer();
    }
  }

  // --- Logic Helpers ---
  void _calculateReadingRequirements() {
    int words = 0;
    if (widget.activity.lessonTextContent != null) {
      for (var content in widget.activity.lessonTextContent!) {
        String textToProcess = '';
        if (content is Map) {
          textToProcess = content['content']?.toString() ?? content['text']?.toString() ?? content['datas']?.toString() ?? content.toString();
        } else {
          textToProcess = content.toString();
        }
        String cleanText = textToProcess.replaceAll(RegExp(r'<[^>]*>'), '');
        words += cleanText.split(RegExp(r'\s+')).length;
      }
    }
    _totalWordCount = words;
    double estimatedTotalSeconds = (words / 200) * 60;
    _requiredSeconds = (estimatedTotalSeconds * 0.5).round().clamp(10, 120);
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
    AppRoutes.goBack(context: context);
  }

  // --- UI Builders ---
  void _showTextSettings() {
    showModalBottomSheet(
      context: context,
      backgroundColor: _scaffoldBg,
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
                      Text(
                        "Text Size",
                        style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16, color: _textMain),
                      ),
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
                            setModalState(() => _fontSize = val);
                            setState(() => _fontSize = val);
                          },
                        ),
                      ),
                      const Icon(EvaIcons.textOutline, size: 24),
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

  PreferredSizeWidget _buildCompactAppBar() {
    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      iconTheme: IconThemeData(color: _textMain),
      leading: IconButton(
        onPressed: () => AppRoutes.goBack(context: context),
        icon: const Icon(EvaIcons.arrowBack, size: 22),
      ),
      title: ValueListenableBuilder<bool>(
        valueListenable: _showTitleInAppBar,
        builder: (context, show, child) => AnimatedOpacity(
          opacity: show ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 200),
          child: Text(
            widget.activity.title.toUpperCase(),
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _textSub, letterSpacing: 1.2),
          ),
        ),
      ),
      actions: [
        IconButton(
          onPressed: _showTextSettings,
          icon: const Icon(EvaIcons.textOutline, size: 22),
          tooltip: "Text Settings",
        ),
        const SizedBox(width: 8),
      ],
      // Bottom property dihapus agar tidak ada "potongan" yang merusak desain
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveBuilder.isDesktop(context);
    final double hPadding = isDesktop ? 32.0 : 16.0;

    return Scaffold(
      backgroundColor: _scaffoldBg,
      appBar: _buildCompactAppBar(),
      floatingActionButton: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        width: _isThresholdMet ? 130 : 150,
        child: FloatingActionButton.extended(
          onPressed: _isThresholdMet ? _handleCompletion : null,
          backgroundColor: _isThresholdMet ? theme.primaryColor : theme.disabledColor.withOpacity(0.5),
          elevation: _isThresholdMet ? 2 : 0,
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
                Text(
                  "Wait ${_requiredSeconds - _secondsElapsed}s",
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ] else ...[
                const Icon(EvaIcons.checkmarkCircle2, color: Colors.white, size: 18),
                const SizedBox(width: 6),
                const Text(
                  "Done",
                  style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ],
            ],
          ),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: Container(
            height: double.infinity,
            margin: EdgeInsets.symmetric(horizontal: isDesktop ? 24 : 0),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              boxShadow: [
                if (isDesktop && !_isDark) BoxShadow(color: theme.primaryColor.withOpacity(0.08), blurRadius: 40, spreadRadius: -5, offset: const Offset(0, 10)),
              ],
              border: Border.all(color: _borderColor, width: 1),
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              child: Stack(
                children: [
                  CustomScrollView(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: hPadding, vertical: 24),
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
                                      border: Border.all(color: theme.primaryColor.withOpacity(0.2)),
                                    ),
                                    child: Text(
                                      "TEXT LESSON",
                                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: theme.primaryColor, letterSpacing: 1.2),
                                    ),
                                  ),
                                  const Spacer(),
                                  Icon(EvaIcons.clockOutline, size: 14, color: _textSub),
                                  const SizedBox(width: 4),
                                  Text(
                                    "${(_totalWordCount / 200).ceil()} min read",
                                    style: TextStyle(fontSize: 11, color: _textSub, fontWeight: FontWeight.w600),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Title
                              Text(
                                widget.activity.title,
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 18,
                                  height: 1.3,
                                  color: _textMain,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 20),
                              Divider(height: 1, color: _borderColor),
                              const SizedBox(height: 20),

                              // Content List
                              if (widget.activity.lessonTextContent != null)
                                ListView.separated(
                                  physics: const NeverScrollableScrollPhysics(),
                                  shrinkWrap: true,
                                  padding: EdgeInsets.zero,
                                  itemCount: widget.activity.lessonTextContent!.length,
                                  separatorBuilder: (context, index) => const SizedBox(height: 20),
                                  itemBuilder: (context, index) {
                                    return CustomContentWidget(
                                      data: widget.activity.lessonTextContent![index],
                                      fontSize: _fontSize,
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
                    ],
                  ),

                  // NEW DESIGN: Sleek Progress Bar Integrated into the Card's Top Edge
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: ValueListenableBuilder<double>(
                      valueListenable: _readingProgress,
                      builder: (context, progress, _) {
                        return AnimatedOpacity(
                          // Sembunyikan ketika progress 0 agar tidak ada titik/garis sisa
                          opacity: progress > 0.0 ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 200),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 4,
                            // Dibuat transparent agar menyatu mulus sebagai border terisi
                            backgroundColor: Colors.transparent,
                            valueColor: AlwaysStoppedAnimation<Color>(theme.primaryColor),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
