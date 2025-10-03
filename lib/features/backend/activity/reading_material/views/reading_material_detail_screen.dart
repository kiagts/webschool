import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_fullscreen/flutter_fullscreen.dart';
import 'package:get/get.dart';
import 'package:pdfrx/pdfrx.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/constans/app_constants.dart';
import 'package:skulhub/models/activity/activity.dart';
import 'package:skulhub/shared_components/backend/widget/custom_content_widget.dart';
import 'package:skulhub/shared_components/responsive_builder.dart';

class ReadingMaterialDetailScreen extends StatefulWidget {
  final Activity activity;
  const ReadingMaterialDetailScreen({super.key, required this.activity});

  @override
  State<ReadingMaterialDetailScreen> createState() => _ReadingMaterialDetailScreenState();
}

class _ReadingMaterialDetailScreenState extends State<ReadingMaterialDetailScreen> with FullScreenListener {
  final isFullscreen = RxBool(false);

  @override
  void initState() {
    super.initState();
    FullScreen.addListener(this);
  }

  @override
  void dispose() {
    FullScreen.removeListener(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.manual, overlays: SystemUiOverlay.values);
    super.dispose();
  }

  @override
  void onFullScreenChanged(bool enabled, SystemUiMode? systemUiMode) {
    isFullscreen.value = enabled;
  }

  void _toggleFullscreen() {
    isFullscreen.value = !isFullscreen.value;
    FullScreen.setFullScreen(isFullscreen.value);
  }

  @override
  Widget build(BuildContext context) {
    return ResponsiveBuilder(
      mobileBuilder: (context, constraints) => mobileBuilder(context),
      desktopBuilder: (context, constraints) => desktopBuilder(context),
    );
  }

  Widget mobileBuilder(BuildContext context) => Obx(
    () => Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: !isFullscreen.value ? AppBar() : null,
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              alignment: Alignment.bottomRight,
              children: [
                AspectRatio(
                  aspectRatio: isFullscreen.value ? MediaQuery.of(context).size.width / MediaQuery.of(context).size.height : 1 / 1,
                  child: PdfViewer.uri(
                    Uri.parse(widget.activity.lessonDocumentUrl ?? ''),
                    params: PdfViewerParams(
                      enableTextSelection: true,
                      backgroundColor: Theme.of(context).canvasColor,
                      pageDropShadow: BoxShadow(color: Colors.transparent),
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(isFullscreen.value ? Remix.ri_collapse_diagonal_line : Remix.ri_expand_diagonal_line, size: 20),
                  onPressed: _toggleFullscreen,
                ),
              ],
            ),
            if (!isFullscreen.value) ...[
              Divider(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
              ),
              Padding(
                padding: EdgeInsets.all(kSpacing),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: kSpacing,
                  children: [
                    Text(
                      widget.activity.title,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      widget.activity.lessonNote ?? '',
                      textAlign: TextAlign.justify,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );

  Widget desktopBuilder(BuildContext context) => Obx(
    () => Scaffold(
      backgroundColor: Theme.of(context).cardColor,
      appBar: !isFullscreen.value ? AppBar() : null,
      body: Padding(
        padding: isFullscreen.value
            ? EdgeInsets.zero
            : EdgeInsets.symmetric(
                vertical: kSpacing,
                horizontal: kSpacing * 2,
              ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 5,
              child: Stack(
                alignment: Alignment.bottomRight,
                children: [
                  PdfViewer.uri(
                    Uri.parse(widget.activity.lessonDocumentUrl ?? ''),
                    params: PdfViewerParams(
                      enableTextSelection: true,
                      backgroundColor: Theme.of(context).canvasColor,
                      pageDropShadow: BoxShadow(color: Colors.transparent),
                    ),
                  ),
                  IconButton(
                    icon: Icon(isFullscreen.value ? Remix.ri_collapse_diagonal_line : Remix.ri_expand_diagonal_line, size: 20),
                    onPressed: _toggleFullscreen,
                  ),
                ],
              ),
            ),
            if (!isFullscreen.value) ...[
              SizedBox(width: 30),
              Expanded(
                flex: 2,
                child: SingleChildScrollView(
                  padding: EdgeInsets.zero,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: kSpacing * 2,
                    children: [
                      Text(
                        widget.activity.title,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: ResponsiveBuilder.isDesktop(context) ? 20 : 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        widget.activity.lessonNote ?? '',
                        textAlign: TextAlign.justify,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: ResponsiveBuilder.isDesktop(context) ? 14 : 13,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
