import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../controllers/public_ebook_reader_controller.dart';
import 'custom_epub_parser.dart';

class CustomEpubViewerWidget extends StatefulWidget {
  final CustomEpubChapter chapter;
  final ReaderThemeMode themeMode;
  final VoidCallback onPageReady;

  const CustomEpubViewerWidget({
    super.key,
    required this.chapter,
    required this.themeMode,
    required this.onPageReady,
  });

  @override
  State<CustomEpubViewerWidget> createState() => _CustomEpubViewerWidgetState();
}

class _CustomEpubViewerWidgetState extends State<CustomEpubViewerWidget> {
  InAppWebViewController? _webViewController;

  @override
  void didUpdateWidget(covariant CustomEpubViewerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.chapter.href != widget.chapter.href || oldWidget.themeMode != widget.themeMode) {
      _loadCurrentChapter();
    }
  }

  void _loadCurrentChapter() {
    if (_webViewController == null) return;
    final finalHtml = _buildEnhancedHtml(widget.chapter.htmlContent, widget.themeMode);
    _webViewController!.loadData(
      data: finalHtml,
      mimeType: 'text/html',
      encoding: 'utf-8',
      baseUrl: WebUri('https://epub.local/OEBPS/'),
    );
  }

  /// Menyuntikkan CSS Responsif (bebas terpotong) + Polyfill TTS & Kanvas Interaktif
  String _buildEnhancedHtml(String rawHtml, ReaderThemeMode mode) {
    String bg = '#FAFBFD';
    String fg = '#1F2937';
    String link = '#2563EB';

    if (mode == ReaderThemeMode.sepia) {
      bg = '#FBF0D9';
      fg = '#382E25';
      link = '#B45309';
    } else if (mode == ReaderThemeMode.dark) {
      bg = '#141414';
      fg = '#E5E7EB';
      link = '#60A5FA';
    }

    final customOverrideCss =
        '''
      <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=2.0, user-scalable=yes">
      <style id="skulhub-custom-reader-style">
        html, body {
          margin: 0 !important;
          padding: 16px 20px 48px 20px !important;
          width: 100% !important;
          min-height: 100vh !important;
          height: auto !important;
          overflow-x: hidden !important;
          overflow-y: auto !important; /* KUNCI UTAMA: Bab panjang bisa di-scroll ke bawah tanpa terpotong! */
          box-sizing: border-box !important;
          background-color: $bg !important;
          color: $fg !important;
          font-size: clamp(16px, 2.2vw, 20px);
          line-height: 1.65;
          -webkit-overflow-scrolling: touch;
        }
        *, *::before, *::after {
          box-sizing: border-box !important;
          max-width: 100% !important;
        }
        img, svg, video, audio, iframe {
          max-width: 100% !important;
          height: auto !important;
          display: block;
          margin-left: auto;
          margin-right: auto;
        }
        canvas, .writing-canvas, .drawing-board {
          display: block !important;
          margin-left: auto !important;
          margin-right: auto !important;
          touch-action: none !important;
          max-width: 100% !important;
        }
        a, a:link, a:visited {
          color: $link !important;
        }
      </style>
    ''';

    final interactivePolyfillScript = '''
      <script id="skulhub-interactive-polyfill">
        (function() {
          // 1. Polyfill SpeechSynthesis (Untuk tombol Audio di Fun English Conversation)
          if (!window.speechSynthesis || typeof window.speechSynthesis.speak !== 'function') {
            window.SpeechSynthesisUtterance = function(text) {
              this.text = text || '';
              this.lang = 'en-US';
              this.rate = 0.88;
              this.pitch = 1;
            };
            var currentAudio = null;
            window.speechSynthesis = {
              speaking: false,
              paused: false,
              pending: false,
              speak: function(utterance) {
                var text = (typeof utterance === 'string') ? utterance : (utterance ? utterance.text : '');
                if (!text) return;
                try {
                  if (currentAudio) {
                    currentAudio.pause();
                    currentAudio.currentTime = 0;
                  }
                  var cleanText = text.replace(/\\[.*?\\]/g, '').trim();
                  var query = cleanText.length > 0 ? cleanText : text;
                  var ttsUrl = 'https://translate.google.com/translate_tts?ie=UTF-8&tl=en&client=tw-ob&q=' + encodeURIComponent(query);
                  currentAudio = new Audio(ttsUrl);
                  currentAudio.play().catch(function(e) {});
                } catch(e) {}
              },
              cancel: function() {
                if (currentAudio) {
                  currentAudio.pause();
                  currentAudio.currentTime = 0;
                }
              },
              pause: function() {},
              resume: function() {},
              getVoices: function() { return []; }
            };
          }

          // 2. Inisialisasi & Perbaikan Dimensi Canvas Menulis
          function setupInteractiveCanvases() {
            var canvases = document.querySelectorAll('canvas, .writing-canvas, .drawing-board');
            for (var i = 0; i < canvases.length; i++) {
              var c = canvases[i];
              c.style.touchAction = 'none';
              if (c.parentElement) {
                c.parentElement.style.textAlign = 'center';
              }
              var r = c.getBoundingClientRect();
              if (c.width <= 10 || c.height <= 10) {
                var w = r.width > 50 ? r.width : (parseInt(c.getAttribute('width')) || 490);
                var h = r.height > 50 ? r.height : (parseInt(c.getAttribute('height')) || 175);
                c.width = w;
                c.height = h;
                if (typeof window.drawRuling === 'function') {
                  window.drawRuling(w, h);
                }
              }
            }
          }

          document.addEventListener('DOMContentLoaded', setupInteractiveCanvases);
          window.addEventListener('load', setupInteractiveCanvases);
        })();
      </script>
    ''';

    // Sisipkan polyfill di <head> agar siap sebelum interactive.js milik EPUB berjalan
    if (rawHtml.contains('</head>')) {
      return rawHtml.replaceFirst(
        '</head>',
        '$customOverrideCss\n$interactivePolyfillScript\n</head>',
      );
    } else {
      return '$customOverrideCss\n$interactivePolyfillScript\n$rawHtml';
    }
  }

  @override
  Widget build(BuildContext context) {
    final initialHtml = _buildEnhancedHtml(widget.chapter.htmlContent, widget.themeMode);

    return InAppWebView(
      initialData: InAppWebViewInitialData(
        data: initialHtml,
        mimeType: 'text/html',
        encoding: 'utf-8',
        baseUrl: WebUri('https://epub.local/OEBPS/'),
      ),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        mediaPlaybackRequiresUserGesture: false,
        allowsInlineMediaPlayback: true,
        transparentBackground: true,
        supportZoom: false,
      ),
      // Mengizinkan scroll vertikal & coretan kanvas di dalam WebView tanpa terganggu parent widget
      gestureRecognizers: {
        Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
      },
      onWebViewCreated: (controller) {
        _webViewController = controller;
      },
      onLoadStop: (controller, url) {
        widget.onPageReady();
      },
    );
  }
}
