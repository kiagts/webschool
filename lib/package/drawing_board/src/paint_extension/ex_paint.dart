import 'dart:ui';

import 'ex_color_filter.dart';
import 'ex_image_filter.dart';
import 'ex_mask_filter.dart';

/// Safe parsing helpers (your favorite style)
double _d(dynamic v) => double.tryParse(v?.toString() ?? '') ?? 0.0;
int _i(dynamic v) => int.tryParse(v?.toString() ?? '') ?? 0;
bool _b(dynamic v) => v is bool ? v : false;

/// 为 Paint 扩展 copyWith 和 JSON 序列化
extension ExPaint on Paint {
  Paint copyWith({
    BlendMode? blendMode,
    Color? color,
    ColorFilter? colorFilter,
    FilterQuality? filterQuality,
    ImageFilter? imageFilter,
    bool? invertColors,
    bool? isAntiAlias,
    MaskFilter? maskFilter,
    Shader? shader,
    StrokeCap? strokeCap,
    StrokeJoin? strokeJoin,
    double? strokeWidth,
    PaintingStyle? style,
  }) {
    return Paint()
      ..blendMode = blendMode ?? this.blendMode
      ..color = color ?? this.color
      ..colorFilter = colorFilter ?? this.colorFilter
      ..filterQuality = filterQuality ?? this.filterQuality
      ..imageFilter = imageFilter ?? this.imageFilter
      ..invertColors = invertColors ?? this.invertColors
      ..isAntiAlias = isAntiAlias ?? this.isAntiAlias
      ..maskFilter = maskFilter ?? this.maskFilter
      ..shader = shader ?? this.shader
      ..strokeCap = strokeCap ?? this.strokeCap
      ..strokeJoin = strokeJoin ?? this.strokeJoin
      ..strokeWidth = strokeWidth ?? this.strokeWidth
      ..style = style ?? this.style;
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'blendMode': blendMode.index,
      'color': color.value,
      if (colorFilter != null) 'colorFilter': colorFilter.toString(),
      'filterQuality': filterQuality.index,
      if (imageFilter != null) 'imageFilter': imageFilter.toString(),
      'invertColors': invertColors,
      'isAntiAlias': isAntiAlias,
      if (maskFilter != null) 'maskFilter': maskFilter.toString(),
      // Shader 无法可靠序列化，暂时跳过（可后期扩展）
      'strokeCap': strokeCap.index,
      'strokeJoin': strokeJoin.index,
      'strokeWidth': strokeWidth,
      'style': style.index,
    };
  }
}

/// 完全安全的 json → Paint 转换，永远不会抛异常
Paint jsonToPaint(Map<String, dynamic> data) {
  return Paint()
    ..blendMode = BlendMode.values[_i(data['blendMode'])]
    ..color = Color(_i(data['color']))
    ..colorFilter = data['colorFilter'] == null ? null : stringToColorFilter(data['colorFilter'] as String)
    ..filterQuality = FilterQuality.values[_i(data['filterQuality'])]
    ..imageFilter = data['imageFilter'] == null ? null : stringToImageFilter(data['imageFilter'] as String)
    ..invertColors = _b(data['invertColors'])
    ..isAntiAlias = _b(data['isAntiAlias'])
    ..maskFilter = data['maskFilter'] == null ? null : stringToMaskFilter(data['maskFilter'] as String)
    // ..shader = null // 暂不支持序列化
    ..strokeCap = StrokeCap.values[_i(data['strokeCap'])]
    ..strokeJoin = StrokeJoin.values[_i(data['strokeJoin'])]
    ..strokeWidth = _d(data['strokeWidth'])
    ..style = PaintingStyle.values[_i(data['style'])];
}
