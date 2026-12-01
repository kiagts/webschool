import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:skulhub/models/setting/institution_setting_model.dart';
import 'package:universal_web/js_interop.dart';
import 'package:universal_web/web.dart' as web; // Use package:web

class WebService {
  void updatePageTitleFaviconAndManifest(InstitutionSettingModel? school) {
    final schoolName = school?.name ?? ' ';
    final faviconUrl = school?.logo ?? '';
    final metaDescription = school?.description ?? '';

    // Update page title
    web.document.title = schoolName;

    // Update favicon
    var favicon = web.document.querySelector("link[rel~='icon']") as web.HTMLLinkElement?;
    if (favicon == null) {
      favicon = web.document.createElement('link') as web.HTMLLinkElement;
      favicon.rel = 'icon';
      favicon.type = 'image/x-icon';
      web.document.head?.append(favicon); // Non-nullable append
    }
    favicon.href = faviconUrl;

    // Update meta description
    var meta = web.document.querySelector("meta[name='description']") as web.HTMLMetaElement?;
    if (meta == null) {
      meta = web.document.createElement('meta') as web.HTMLMetaElement;
      meta.name = 'description';
      web.document.head?.append(meta); // Non-nullable append
    }
    meta.content = metaDescription;

    // Update manifest dynamically (JavaScript only)
    //updateManifest(schoolName, faviconUrl, metaDescription);
  }

  void updateManifest(String name, String iconUrl, String description) {
    // Define the dynamic manifest content
    final manifest = {
      'name': name,
      'short_name': name,
      'start_url': '.',
      'display': 'standalone',
      'background_color': '#0175C2',
      'theme_color': '#0175C2',
      'description': description,
      'orientation': 'portrait-primary',
      'prefer_related_applications': false,
      'icons': [
        {
          'src': iconUrl.isNotEmpty ? iconUrl : 'icons/Icon-512.png',
          'sizes': '512x512',
          'type': 'image/png',
        },
        {
          'src': iconUrl.isNotEmpty ? iconUrl : 'icons/Icon-192.png',
          'sizes': '192x192',
          'type': 'image/png',
        },
      ],
    };

    // Convert manifest to JSON string
    final manifestJson = jsonEncode(manifest);

    try {
      // Create a Blob with the manifest content
      final blobParts = <JSAny>[manifestJson as JSAny].toJS;
      final blob = web.Blob(
        blobParts,
        web.BlobPropertyBag(type: 'application/json'),
      );

      // Create a Blob URL
      final manifestUrl = web.URL.createObjectURL(blob);

      // Update or create the manifest link in the DOM
      var manifestLink = web.document.querySelector("link[rel='manifest']") as web.HTMLLinkElement?;
      if (manifestLink == null) {
        manifestLink = web.document.createElement('link') as web.HTMLLinkElement;
        manifestLink.rel = 'manifest';
        web.document.head?.append(manifestLink); // Non-nullable append
      }
      manifestLink.href = manifestUrl;
    } catch (e) {
      debugPrint('Failed to update manifest: $e (possibly Wasm environment)');
    }
  }
}
