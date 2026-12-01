import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:vector_math/vector_math_64.dart' as math;

import 'object_3d_models.dart';
import 'vector_map_element.dart';

abstract class CanvasElement {
  String id = UniqueKey().toString();
  final RxString activeHandle = 'none'.obs;

  CanvasElement clone();
  Map<String, dynamic> toJson();

  static Future<CanvasElement> fromJsonAsync(Map<String, dynamic> json) async {
    String type = json['className'];
    if (type == 'InkStroke') return InkStroke.fromJson(json);
    if (type == 'GeometryElement') return GeometryElement.fromJson(json);
    if (type == 'TextElement') return TextElement.fromJson(json);
    if (type == 'RulerElement') return RulerElement.fromJson(json);
    if (type == 'VectorMapElement') return await VectorMapElement.fromJsonAsync(json);
    if (type == 'ImageElement') return await ImageElement.fromJsonAsync(json);
    if (type == 'GroupElement') return await GroupElement.fromJsonAsync(json);
    if (type == 'Object3DElement') return Object3DElement.fromJson(json);
    if (type == 'NodeConnectionElement') return NodeConnectionElement.fromJson(json);
    throw Exception('Unknown class type: $type');
  }
}

class GroupElement extends CanvasElement {
  final RxList<CanvasElement> children;
  final Rx<Offset> position;
  final RxDouble scale = 1.0.obs;
  final RxDouble rotation = 0.0.obs;
  final RxString editMode = 'move'.obs;

  GroupElement({required List<CanvasElement> initialChildren, required Offset initialPosition}) : children = RxList<CanvasElement>(initialChildren), position = initialPosition.obs;

  @override
  CanvasElement clone() {
    return GroupElement(initialChildren: children.map((c) => c.clone()).toList(), initialPosition: position.value)
      ..id = id
      ..scale.value = scale.value
      ..rotation.value = rotation.value
      ..activeHandle.value = activeHandle.value
      ..editMode.value = editMode.value;
  }

  @override
  Map<String, dynamic> toJson() => {
    'className': 'GroupElement',
    'id': id,
    'children': children.map((c) => c.toJson()).toList(),
    'position': {'dx': position.value.dx, 'dy': position.value.dy},
    'scale': scale.value,
    'rotation': rotation.value,
  };

  static Future<GroupElement> fromJsonAsync(Map<String, dynamic> json) async {
    List<CanvasElement> loadedChildren = [];
    for (var c in json['children']) {
      loadedChildren.add(await CanvasElement.fromJsonAsync(c));
    }
    return GroupElement(initialChildren: loadedChildren, initialPosition: Offset((json['position']['dx'] as num).toDouble(), (json['position']['dy'] as num).toDouble()))
      ..id = json['id']
      ..scale.value = (json['scale'] as num).toDouble()
      ..rotation.value = (json['rotation'] as num).toDouble();
  }
}

class InkStroke extends CanvasElement {
  final RxList<Offset> points;
  final Rx<Color> color;
  final RxDouble width;

  final Rx<Offset> position;
  final RxDouble scale = 1.0.obs;
  final RxDouble rotation = 0.0.obs;
  final RxString editMode = 'move'.obs;

  InkStroke({required List<Offset> initialPoints, required Offset initialPosition, Color initialColor = Colors.white, double initialWidth = 6.0}) : points = RxList<Offset>(initialPoints), position = initialPosition.obs, color = initialColor.obs, width = initialWidth.obs;

  @override
  CanvasElement clone() {
    return InkStroke(initialPoints: points.toList(), initialPosition: position.value, initialColor: color.value, initialWidth: width.value)
      ..id = id
      ..scale.value = scale.value
      ..rotation.value = rotation.value
      ..activeHandle.value = activeHandle.value
      ..editMode.value = editMode.value;
  }

  @override
  Map<String, dynamic> toJson() => {
    'className': 'InkStroke',
    'id': id,
    'points': points.map((p) => {'dx': p.dx, 'dy': p.dy}).toList(),
    'color': color.value.value,
    'width': width.value,
    'position': {'dx': position.value.dx, 'dy': position.value.dy},
    'scale': scale.value,
    'rotation': rotation.value,
  };

  static InkStroke fromJson(Map<String, dynamic> json) {
    var pts = (json['points'] as List).map((p) => Offset((p['dx'] as num).toDouble(), (p['dy'] as num).toDouble())).toList();
    return InkStroke(initialPoints: pts, initialPosition: Offset((json['position']['dx'] as num).toDouble(), (json['position']['dy'] as num).toDouble()), initialColor: Color(json['color'] as int), initialWidth: (json['width'] as num).toDouble())
      ..id = json['id']
      ..scale.value = (json['scale'] as num).toDouble()
      ..rotation.value = (json['rotation'] as num).toDouble();
  }
}

class RulerNode {
  Offset pos2D;
  math.Vector3? localPos3D;
  math.Vector3? worldPos3D;
  String? linkedGeoId;

  RulerNode({required this.pos2D, this.localPos3D, this.worldPos3D, this.linkedGeoId});

  RulerNode clone() {
    return RulerNode(pos2D: pos2D, localPos3D: localPos3D?.clone(), worldPos3D: worldPos3D?.clone(), linkedGeoId: linkedGeoId);
  }

  Map<String, dynamic> toJson() => {
    'pos2D': {'dx': pos2D.dx, 'dy': pos2D.dy},
    'localPos3D': localPos3D != null ? [localPos3D!.x, localPos3D!.y, localPos3D!.z] : null,
    'worldPos3D': worldPos3D != null ? [worldPos3D!.x, worldPos3D!.y, worldPos3D!.z] : null,
    'linkedGeoId': linkedGeoId,
  };

  static RulerNode fromJson(Map<String, dynamic> json) {
    return RulerNode(
      pos2D: Offset((json['pos2D']['dx'] as num).toDouble(), (json['pos2D']['dy'] as num).toDouble()),
      localPos3D: json['localPos3D'] != null ? math.Vector3((json['localPos3D'][0] as num).toDouble(), (json['localPos3D'][1] as num).toDouble(), (json['localPos3D'][2] as num).toDouble()) : null,
      worldPos3D: json['worldPos3D'] != null ? math.Vector3((json['worldPos3D'][0] as num).toDouble(), (json['worldPos3D'][1] as num).toDouble(), (json['worldPos3D'][2] as num).toDouble()) : null,
      linkedGeoId: json['linkedGeoId'],
    );
  }
}

class RulerElement extends CanvasElement {
  final RxList<RulerNode> points;
  final Rx<Color> color;
  final RxBool isClosed;
  final RxString editMode = 'move'.obs;

  RulerElement({required List<RulerNode> initialPoints, Color initialColor = const Color(0xFFEF4444), bool closed = false}) : points = RxList<RulerNode>(initialPoints), color = initialColor.obs, isClosed = closed.obs;

  @override
  CanvasElement clone() {
    return RulerElement(initialPoints: points.map((p) => p.clone()).toList(), initialColor: color.value, closed: isClosed.value)
      ..id = id
      ..activeHandle.value = activeHandle.value
      ..editMode.value = editMode.value;
  }

  @override
  Map<String, dynamic> toJson() => {'className': 'RulerElement', 'id': id, 'points': points.map((p) => p.toJson()).toList(), 'color': color.value.value, 'isClosed': isClosed.value};

  static RulerElement fromJson(Map<String, dynamic> json) {
    var pts = (json['points'] as List).map((p) => RulerNode.fromJson(p)).toList();
    return RulerElement(initialPoints: pts, initialColor: Color(json['color'] as int), closed: json['isClosed'] as bool)..id = json['id'];
  }
}

class GraphFunctionSpec {
  String formula;
  Color color;
  double a;
  double b;
  double c;
  double d;
  bool visible;

  GraphFunctionSpec({required this.formula, required this.color, this.a = 1.0, this.b = 1.0, this.c = 0.0, this.d = 0.0, this.visible = true});

  GraphFunctionSpec clone() => GraphFunctionSpec(formula: formula, color: color, a: a, b: b, c: c, d: d, visible: visible);

  Map<String, dynamic> toJson() => {'formula': formula, 'color': color.value, 'a': a, 'b': b, 'c': c, 'd': d, 'visible': visible};

  static GraphFunctionSpec fromJson(Map<String, dynamic> json) => GraphFunctionSpec(
    formula: (json['formula'] ?? 'x') as String,
    color: Color((json['color'] ?? 0xFF38BDF8) as int),
    a: json['a'] != null ? (json['a'] as num).toDouble() : 1.0,
    b: json['b'] != null ? (json['b'] as num).toDouble() : 1.0,
    c: json['c'] != null ? (json['c'] as num).toDouble() : 0.0,
    d: json['d'] != null ? (json['d'] as num).toDouble() : 0.0,
    visible: json['visible'] != null ? (json['visible'] as bool) : true,
  );
}

class GeometryElement extends CanvasElement {
  static const List<Color> defaultFunctionPalette = [
    Color(0xFFEF4444), // f1: Red
    Color(0xFF38BDF8), // f2: Cyan
    Color(0xFF10B981), // f3: Emerald
    Color(0xFFF59E0B), // f4: Amber
    Color(0xFFA855F7), // f5: Purple
    Color(0xFFEC4899), // f6: Pink
  ];

  final RxString type;
  final RxList<math.Vector3> vertices;
  final RxList<List<int>> edges;
  final RxList<List<int>> faces;
  final Rx<Offset> position;

  final Rx<math.Matrix4> rotation = math.Matrix4.identity().obs;
  final RxDouble scale = 1.0.obs;

  final RxInt activeVertexIndex = (-1).obs;
  final RxInt deleteVertexIdx = (-1).obs;

  final Rx<Color> color;

  final RxString formula;
  final RxDouble paramA;
  final RxDouble paramB;
  final RxDouble paramC;
  final RxDouble paramD;
  final RxDouble probeX;
  final RxBool showTangent;

  final RxString secondaryFormula;
  final RxList<GraphFunctionSpec> graphFunctions;
  final RxInt activeFunctionIndex;

  final RxBool showSubPyramid;
  final RxBool showUnfoldNet;
  final RxDouble unfoldProgress;
  final RxBool showInscribedSphere;
  final RxList<List<int>> customChords;

  final RxString linkedRulerId;
  final RxString editMode = 'move'.obs;
  final RxDouble sliceThickness = 60.0.obs;

  GeometryElement({
    required String initialType,
    required List<math.Vector3> initialVertices,
    required List<List<int>> initialEdges,
    required List<List<int>> initialFaces,
    required Offset initialPosition,
    Color initialColor = Colors.white,
    String initialFormula = '',
    double initialParamA = 1.0,
    double initialParamB = 1.0,
    double initialParamC = 0.0,
    double initialParamD = 0.0,
    double initialProbeX = 2.0,
    bool initialShowTangent = true,
    String initialSecondaryFormula = '',
    List<GraphFunctionSpec>? initialGraphFunctions,
    int initialActiveFunctionIndex = 0,
    bool initialShowSubPyramid = false,
    bool initialShowUnfoldNet = false,
    double initialUnfoldProgress = 0.0,
    bool initialShowInscribedSphere = false,
    List<List<int>>? initialCustomChords,
    String initialLinkedRulerId = '',
    double initialSliceThickness = 60.0,
  }) : type = initialType.obs,
       vertices = RxList<math.Vector3>(initialVertices),
       edges = RxList<List<int>>(initialEdges),
       faces = RxList<List<int>>(initialFaces),
       position = initialPosition.obs,
       color = initialColor.obs,
       formula = initialFormula.obs,
       paramA = initialParamA.obs,
       paramB = initialParamB.obs,
       paramC = initialParamC.obs,
       paramD = initialParamD.obs,
       probeX = initialProbeX.obs,
       showTangent = initialShowTangent.obs,
       secondaryFormula = initialSecondaryFormula.obs,
       graphFunctions = RxList<GraphFunctionSpec>(
         initialGraphFunctions ??
             _buildInitialGraphFunctions(initialType: initialType, initialFormula: initialFormula, initialSecondaryFormula: initialSecondaryFormula, initialColor: initialColor, initialParamA: initialParamA, initialParamB: initialParamB, initialParamC: initialParamC, initialParamD: initialParamD),
       ),
       activeFunctionIndex = initialActiveFunctionIndex.obs,
       showSubPyramid = initialShowSubPyramid.obs,
       showUnfoldNet = initialShowUnfoldNet.obs,
       unfoldProgress = initialUnfoldProgress.obs,
       showInscribedSphere = initialShowInscribedSphere.obs,
       customChords = RxList<List<int>>(initialCustomChords ?? <List<int>>[]),
       linkedRulerId = initialLinkedRulerId.obs {
    sliceThickness.value = initialSliceThickness;
    if (graphFunctions.isNotEmpty) {
      if (initialSecondaryFormula.trim().isNotEmpty && initialActiveFunctionIndex == 0 && graphFunctions.length > 1) {
        activeFunctionIndex.value = 1;
      }
      syncLegacyFieldsFromFunctions();
    }
  }

  static List<GraphFunctionSpec> _buildInitialGraphFunctions({
    required String initialType,
    required String initialFormula,
    required String initialSecondaryFormula,
    required Color initialColor,
    required double initialParamA,
    required double initialParamB,
    required double initialParamC,
    required double initialParamD,
  }) {
    if (!initialType.startsWith('Graph:') && initialFormula.trim().isEmpty) {
      return <GraphFunctionSpec>[];
    }
    final List<GraphFunctionSpec> list = [];
    final String f1 = initialFormula.trim().isEmpty ? 'x' : initialFormula.trim();
    final bool hasSec = initialSecondaryFormula.trim().isNotEmpty;
    list.add(GraphFunctionSpec(formula: f1, color: hasSec ? const Color(0xFFEF4444) : (initialColor == Colors.white ? const Color(0xFF38BDF8) : initialColor), a: hasSec ? 1.0 : initialParamA, b: hasSec ? 1.0 : initialParamB, c: hasSec ? 0.0 : initialParamC, d: hasSec ? 0.0 : initialParamD));
    if (hasSec) {
      list.add(GraphFunctionSpec(formula: initialSecondaryFormula.trim(), color: const Color(0xFF38BDF8), a: initialParamA, b: initialParamB, c: initialParamC, d: initialParamD));
    }
    return list;
  }

  void syncLegacyFieldsFromFunctions() {
    if (!type.value.startsWith('Graph:') && graphFunctions.isEmpty) return;
    if (graphFunctions.isEmpty) {
      graphFunctions.add(GraphFunctionSpec(formula: formula.value.isEmpty ? 'x' : formula.value, color: color.value == Colors.white ? const Color(0xFF38BDF8) : color.value, a: paramA.value, b: paramB.value, c: paramC.value, d: paramD.value));
    }
    final int idx = activeFunctionIndex.value.clamp(0, graphFunctions.length - 1);
    activeFunctionIndex.value = idx;
    final GraphFunctionSpec activeSpec = graphFunctions[idx];
    formula.value = graphFunctions[0].formula;
    secondaryFormula.value = graphFunctions.length > 1 ? graphFunctions[1].formula : '';
    paramA.value = activeSpec.a;
    paramB.value = activeSpec.b;
    paramC.value = activeSpec.c;
    paramD.value = activeSpec.d;
    color.value = graphFunctions[0].color;
    type.value = 'Graph: ${graphFunctions.map((f) => 'y = ${f.formula}').join(' & ')}';
  }

  @override
  CanvasElement clone() {
    final clonedElement = GeometryElement(
      initialType: type.value,
      initialVertices: vertices.map((v) => v.clone()).toList(),
      initialEdges: edges.map((e) => List<int>.from(e)).toList(),
      initialFaces: faces.map((f) => List<int>.from(f)).toList(),
      initialPosition: position.value,
      initialColor: color.value,
      initialFormula: formula.value,
      initialParamA: paramA.value,
      initialParamB: paramB.value,
      initialParamC: paramC.value,
      initialParamD: paramD.value,
      initialProbeX: probeX.value,
      initialShowTangent: showTangent.value,
      initialSecondaryFormula: secondaryFormula.value,
      initialGraphFunctions: graphFunctions.map((f) => f.clone()).toList(),
      initialActiveFunctionIndex: activeFunctionIndex.value,
      initialShowSubPyramid: showSubPyramid.value,
      initialShowUnfoldNet: showUnfoldNet.value,
      initialUnfoldProgress: unfoldProgress.value,
      initialShowInscribedSphere: showInscribedSphere.value,
      initialCustomChords: customChords.map((c) => List<int>.from(c)).toList(),
      initialLinkedRulerId: linkedRulerId.value,
      initialSliceThickness: sliceThickness.value,
    );
    clonedElement.id = id;
    clonedElement.rotation.value = rotation.value.clone();
    clonedElement.scale.value = scale.value;
    clonedElement.activeHandle.value = activeHandle.value;
    clonedElement.editMode.value = editMode.value;
    return clonedElement;
  }

  @override
  Map<String, dynamic> toJson() => {
    'className': 'GeometryElement',
    'id': id,
    'type': type.value,
    'vertices': vertices.map((v) => [v.x, v.y, v.z]).toList(),
    'edges': edges.map((e) => List<int>.from(e)).toList(),
    'faces': faces.map((f) => List<int>.from(f)).toList(),
    'position': {'dx': position.value.dx, 'dy': position.value.dy},
    'rotation': rotation.value.storage.toList(),
    'scale': scale.value,
    'color': color.value.value,
    'formula': formula.value,
    'paramA': paramA.value,
    'paramB': paramB.value,
    'paramC': paramC.value,
    'paramD': paramD.value,
    'probeX': probeX.value,
    'showTangent': showTangent.value,
    'secondaryFormula': secondaryFormula.value,
    'graphFunctions': graphFunctions.map((f) => f.toJson()).toList(),
    'activeFunctionIndex': activeFunctionIndex.value,
    'showSubPyramid': showSubPyramid.value,
    'showUnfoldNet': showUnfoldNet.value,
    'unfoldProgress': unfoldProgress.value,
    'showInscribedSphere': showInscribedSphere.value,
    'customChords': customChords.map((c) => List<int>.from(c)).toList(),
    'linkedRulerId': linkedRulerId.value,
    'sliceThickness': sliceThickness.value,
  };

  static GeometryElement fromJson(Map<String, dynamic> json) {
    var vList = (json['vertices'] as List).map((v) => math.Vector3((v[0] as num).toDouble(), (v[1] as num).toDouble(), (v[2] as num).toDouble())).toList();
    var eList = (json['edges'] as List).map((e) => List<int>.from(e)).toList();
    var fList = json['faces'] != null ? (json['faces'] as List).map((f) => List<int>.from(f)).toList() : <List<int>>[];
    List<GraphFunctionSpec>? fnList;
    if (json['graphFunctions'] != null) {
      fnList = (json['graphFunctions'] as List).map((item) => GraphFunctionSpec.fromJson(item as Map<String, dynamic>)).toList();
    }

    var el =
        GeometryElement(
            initialType: json['type'],
            initialVertices: vList,
            initialEdges: eList,
            initialFaces: fList,
            initialPosition: Offset((json['position']['dx'] as num).toDouble(), (json['position']['dy'] as num).toDouble()),
            initialColor: Color(json['color'] as int),
            initialFormula: json['formula'] ?? '',
            initialParamA: json['paramA'] != null ? (json['paramA'] as num).toDouble() : 1.0,
            initialParamB: json['paramB'] != null ? (json['paramB'] as num).toDouble() : 1.0,
            initialParamC: json['paramC'] != null ? (json['paramC'] as num).toDouble() : 0.0,
            initialParamD: json['paramD'] != null ? (json['paramD'] as num).toDouble() : 0.0,
            initialProbeX: json['probeX'] != null ? (json['probeX'] as num).toDouble() : 2.0,
            initialShowTangent: json['showTangent'] != null ? (json['showTangent'] as bool) : true,
            initialSecondaryFormula: json['secondaryFormula'] ?? '',
            initialGraphFunctions: fnList,
            initialActiveFunctionIndex: json['activeFunctionIndex'] != null ? (json['activeFunctionIndex'] as num).toInt() : 0,
            initialShowSubPyramid: json['showSubPyramid'] != null ? (json['showSubPyramid'] as bool) : false,
            initialShowUnfoldNet: json['showUnfoldNet'] != null ? (json['showUnfoldNet'] as bool) : false,
            initialUnfoldProgress: json['unfoldProgress'] != null ? (json['unfoldProgress'] as num).toDouble() : 0.85,
            initialShowInscribedSphere: json['showInscribedSphere'] != null ? (json['showInscribedSphere'] as bool) : false,
            initialCustomChords: json['customChords'] != null ? (json['customChords'] as List).map((c) => List<int>.from(c)).toList() : <List<int>>[],
            initialLinkedRulerId: json['linkedRulerId'] ?? '',
            initialSliceThickness: json['sliceThickness'] != null ? (json['sliceThickness'] as num).toDouble() : 60.0,
          )
          ..id = json['id']
          ..scale.value = (json['scale'] as num).toDouble();

    el.rotation.value = math.Matrix4.fromList((json['rotation'] as List).map((x) => (x as num).toDouble()).toList());
    return el;
  }
}

class TextElement extends CanvasElement {
  final RxString text;
  final Rx<Offset> position;
  final RxDouble scale = 1.0.obs;
  final RxDouble rotation = 0.0.obs;
  final Rx<Color> color;
  final RxString editMode = 'move'.obs;

  TextElement({required String initialText, required Offset initialPosition, Color initialColor = Colors.white}) : text = initialText.obs, position = initialPosition.obs, color = initialColor.obs;

  @override
  CanvasElement clone() {
    return TextElement(initialText: text.value, initialPosition: position.value, initialColor: color.value)
      ..id = id
      ..scale.value = scale.value
      ..rotation.value = rotation.value
      ..activeHandle.value = activeHandle.value
      ..editMode.value = editMode.value;
  }

  @override
  Map<String, dynamic> toJson() => {
    'className': 'TextElement',
    'id': id,
    'text': text.value,
    'position': {'dx': position.value.dx, 'dy': position.value.dy},
    'scale': scale.value,
    'rotation': rotation.value,
    'color': color.value.value,
  };

  static TextElement fromJson(Map<String, dynamic> json) {
    return TextElement(initialText: json['text'], initialPosition: Offset((json['position']['dx'] as num).toDouble(), (json['position']['dy'] as num).toDouble()), initialColor: Color(json['color'] as int))
      ..id = json['id']
      ..scale.value = (json['scale'] as num).toDouble()
      ..rotation.value = (json['rotation'] as num).toDouble();
  }
}

/// Represents one stage in a Multi-Stage PNG/Image Slider Morph sequence
class MorphImageStage {
  final ui.Image image;
  final Uint8List imageBytes;
  String title;
  String description;
  double scaleMultiplier;

  /// [PRO] Transisi MENUJU tahap ini: fade, dissolve, slide, zoom, wipe, flip, blur.
  String transition;

  MorphImageStage({required this.image, required this.imageBytes, required this.title, this.description = '', this.scaleMultiplier = 1.0, this.transition = 'fade'});

  MorphImageStage clone() => MorphImageStage(image: image, imageBytes: imageBytes, title: title, description: description, scaleMultiplier: scaleMultiplier, transition: transition);

  Map<String, dynamic> toJson() => {'imageBytesBase64': base64Encode(imageBytes), 'title': title, 'description': description, 'scaleMultiplier': scaleMultiplier, 'transition': transition};

  static Future<MorphImageStage> fromJsonAsync(Map<String, dynamic> json) async {
    final Uint8List bytes = base64Decode(json['imageBytesBase64'] as String);
    final ui.Codec codec = await ui.instantiateImageCodec(bytes);
    final ui.FrameInfo frame = await codec.getNextFrame();
    return MorphImageStage(image: frame.image, imageBytes: bytes, title: (json['title'] ?? 'Tahap') as String, description: (json['description'] ?? '') as String, scaleMultiplier: (json['scaleMultiplier'] as num? ?? 1.0).toDouble(), transition: (json['transition'] ?? 'fade') as String);
  }
}

class ImageElement extends CanvasElement {
  final ui.Image image;
  final Uint8List imageBytes;
  final Rx<Offset> position;
  final RxDouble scale = 1.0.obs;
  final RxDouble rotation = 0.0.obs;
  final RxString editMode = 'move'.obs;

  /// Optional Multi-Stage PNG/Image Morph sequence controlled by an interactive slider (0.0 .. 1.0)
  final RxList<MorphImageStage> morphStages = <MorphImageStage>[].obs;
  final RxDouble morphProgress = 0.0.obs;
  final RxString morphTitle = ''.obs;
  final RxBool autoPlayMorph = false.obs;

  /// [PRO] Transparansi (0..1) — bisa dianimasikan di timeline.
  final RxDouble opacity = 1.0.obs;

  ImageElement({required this.image, required this.imageBytes, required Offset initialPosition, List<MorphImageStage>? initialMorphStages, double initialMorphProgress = 0.0, String initialMorphTitle = ''}) : position = initialPosition.obs {
    if (initialMorphStages != null && initialMorphStages.isNotEmpty) {
      morphStages.assignAll(initialMorphStages);
    }
    morphProgress.value = initialMorphProgress.clamp(0.0, 1.0);
    morphTitle.value = initialMorphTitle;
  }

  @override
  CanvasElement clone() {
    return ImageElement(image: image, imageBytes: imageBytes, initialPosition: position.value, initialMorphStages: morphStages.map((s) => s.clone()).toList(), initialMorphProgress: morphProgress.value, initialMorphTitle: morphTitle.value)
      ..id = id
      ..scale.value = scale.value
      ..rotation.value = rotation.value
      ..activeHandle.value = activeHandle.value
      ..editMode.value = editMode.value
      ..autoPlayMorph.value = autoPlayMorph.value
      ..opacity.value = opacity.value;
  }

  @override
  Map<String, dynamic> toJson() => {
    'className': 'ImageElement',
    'id': id,
    'imageBytesBase64': base64Encode(imageBytes),
    'position': {'dx': position.value.dx, 'dy': position.value.dy},
    'scale': scale.value,
    'rotation': rotation.value,
    'morphProgress': morphProgress.value,
    'morphTitle': morphTitle.value,
    if (opacity.value < 0.999) 'opacity': opacity.value,
    if (morphStages.isNotEmpty) 'morphStages': morphStages.map((s) => s.toJson()).toList(),
  };

  static Future<ImageElement> fromJsonAsync(Map<String, dynamic> json) async {
    Uint8List bytes = base64Decode(json['imageBytesBase64']);
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final List<MorphImageStage> loadedStages = <MorphImageStage>[];
    if (json['morphStages'] is List) {
      for (final item in (json['morphStages'] as List)) {
        if (item is Map<String, dynamic>) {
          loadedStages.add(await MorphImageStage.fromJsonAsync(item));
        } else if (item is Map) {
          loadedStages.add(await MorphImageStage.fromJsonAsync(Map<String, dynamic>.from(item)));
        }
      }
    }
    return ImageElement(
        image: frame.image,
        imageBytes: bytes,
        initialPosition: Offset((json['position']['dx'] as num).toDouble(), (json['position']['dy'] as num).toDouble()),
        initialMorphStages: loadedStages,
        initialMorphProgress: (json['morphProgress'] as num? ?? 0.0).toDouble(),
        initialMorphTitle: (json['morphTitle'] ?? '') as String,
      )
      ..id = json['id']
      ..scale.value = (json['scale'] as num).toDouble()
      ..rotation.value = (json['rotation'] as num).toDouble()
      ..opacity.value = (json['opacity'] as num? ?? 1.0).toDouble();
  }
}

/// Interactive Node Learning Connector linking any two CanvasElement objects on the board
/// Supports exact per-corner, per-side, or interior surface anchor offsets (`sourceLocalAnchor` & `targetLocalAnchor`)
/// so a teacher can pull multiple explanation lines from different parts/sides/corners of the same object!
class NodeConnectionElement extends CanvasElement {
  final RxString sourceId;
  final RxString targetId;
  final RxString label;
  final RxString note;
  final Rx<Color> color;
  final RxString style; // 'curved', 'straight', 'dashed'
  final RxBool animatedFlow;
  final Rx<Offset> controlOffset;
  final Rx<Offset?> sourceLocalAnchor;
  final Rx<Offset?> targetLocalAnchor;

  /// Exact 3D surface component & 3D local coordinates so node lines touch the actual 3D organ/part/atom and rotate in 3D!
  final RxString sourceComponentId;
  final RxString targetComponentId;
  final Rx<math.Vector3?> sourceLocalPos3D;
  final Rx<math.Vector3?> targetLocalPos3D;
  final RxInt sourceVertexIndex;
  final RxInt targetVertexIndex;
  final RxString editMode = 'move'.obs;

  NodeConnectionElement({
    String? id,
    required String initialSourceId,
    required String initialTargetId,
    required String initialLabel,
    String initialNote = '',
    Color initialColor = const Color(0xFF38BDF8),
    String initialStyle = 'curved',
    bool initialAnimatedFlow = true,
    Offset initialControlOffset = Offset.zero,
    Offset? initialSourceLocalAnchor,
    Offset? initialTargetLocalAnchor,
    String initialSourceComponentId = '',
    String initialTargetComponentId = '',
    math.Vector3? initialSourceLocalPos3D,
    math.Vector3? initialTargetLocalPos3D,
    int initialSourceVertexIndex = -1,
    int initialTargetVertexIndex = -1,
  }) : sourceId = initialSourceId.obs,
       targetId = initialTargetId.obs,
       label = initialLabel.obs,
       note = initialNote.obs,
       color = initialColor.obs,
       style = initialStyle.obs,
       animatedFlow = initialAnimatedFlow.obs,
       controlOffset = initialControlOffset.obs,
       sourceLocalAnchor = Rx<Offset?>(initialSourceLocalAnchor),
       targetLocalAnchor = Rx<Offset?>(initialTargetLocalAnchor),
       sourceComponentId = initialSourceComponentId.obs,
       targetComponentId = initialTargetComponentId.obs,
       sourceLocalPos3D = Rx<math.Vector3?>(initialSourceLocalPos3D?.clone()),
       targetLocalPos3D = Rx<math.Vector3?>(initialTargetLocalPos3D?.clone()),
       sourceVertexIndex = initialSourceVertexIndex.obs,
       targetVertexIndex = initialTargetVertexIndex.obs {
    if (id != null && id.isNotEmpty) {
      this.id = id;
    }
  }

  @override
  CanvasElement clone() {
    return NodeConnectionElement(
        id: id,
        initialSourceId: sourceId.value,
        initialTargetId: targetId.value,
        initialLabel: label.value,
        initialNote: note.value,
        initialColor: color.value,
        initialStyle: style.value,
        initialAnimatedFlow: animatedFlow.value,
        initialControlOffset: controlOffset.value,
        initialSourceLocalAnchor: sourceLocalAnchor.value,
        initialTargetLocalAnchor: targetLocalAnchor.value,
        initialSourceComponentId: sourceComponentId.value,
        initialTargetComponentId: targetComponentId.value,
        initialSourceLocalPos3D: sourceLocalPos3D.value?.clone(),
        initialTargetLocalPos3D: targetLocalPos3D.value?.clone(),
        initialSourceVertexIndex: sourceVertexIndex.value,
        initialTargetVertexIndex: targetVertexIndex.value,
      )
      ..activeHandle.value = activeHandle.value
      ..editMode.value = editMode.value;
  }

  @override
  Map<String, dynamic> toJson() => {
    'className': 'NodeConnectionElement',
    'id': id,
    'sourceId': sourceId.value,
    'targetId': targetId.value,
    'label': label.value,
    'note': note.value,
    'color': color.value.value,
    'style': style.value,
    'animatedFlow': animatedFlow.value,
    'controlOffset': {'dx': controlOffset.value.dx, 'dy': controlOffset.value.dy},
    if (sourceLocalAnchor.value != null) 'sourceLocalAnchor': {'dx': sourceLocalAnchor.value!.dx, 'dy': sourceLocalAnchor.value!.dy},
    if (targetLocalAnchor.value != null) 'targetLocalAnchor': {'dx': targetLocalAnchor.value!.dx, 'dy': targetLocalAnchor.value!.dy},
    if (sourceComponentId.value.isNotEmpty) 'sourceComponentId': sourceComponentId.value,
    if (targetComponentId.value.isNotEmpty) 'targetComponentId': targetComponentId.value,
    if (sourceLocalPos3D.value != null) 'sourceLocalPos3D': [sourceLocalPos3D.value!.x, sourceLocalPos3D.value!.y, sourceLocalPos3D.value!.z],
    if (targetLocalPos3D.value != null) 'targetLocalPos3D': [targetLocalPos3D.value!.x, targetLocalPos3D.value!.y, targetLocalPos3D.value!.z],
    if (sourceVertexIndex.value >= 0) 'sourceVertexIndex': sourceVertexIndex.value,
    if (targetVertexIndex.value >= 0) 'targetVertexIndex': targetVertexIndex.value,
  };

  static NodeConnectionElement fromJson(Map<String, dynamic> json) {
    final co = json['controlOffset'];
    final Offset ctrlOff = (co is Map) ? Offset((co['dx'] as num? ?? 0.0).toDouble(), (co['dy'] as num? ?? 0.0).toDouble()) : Offset.zero;
    final sla = json['sourceLocalAnchor'];
    final Offset? srcAnc = (sla is Map) ? Offset((sla['dx'] as num? ?? 0.0).toDouble(), (sla['dy'] as num? ?? 0.0).toDouble()) : null;
    final tla = json['targetLocalAnchor'];
    final Offset? dstAnc = (tla is Map) ? Offset((tla['dx'] as num? ?? 0.0).toDouble(), (tla['dy'] as num? ?? 0.0).toDouble()) : null;
    final slp3 = json['sourceLocalPos3D'];
    final math.Vector3? srcPos3D = (slp3 is List && slp3.length >= 3) ? math.Vector3((slp3[0] as num).toDouble(), (slp3[1] as num).toDouble(), (slp3[2] as num).toDouble()) : null;
    final tlp3 = json['targetLocalPos3D'];
    final math.Vector3? dstPos3D = (tlp3 is List && tlp3.length >= 3) ? math.Vector3((tlp3[0] as num).toDouble(), (tlp3[1] as num).toDouble(), (tlp3[2] as num).toDouble()) : null;
    return NodeConnectionElement(
      id: json['id'] as String?,
      initialSourceId: (json['sourceId'] ?? '') as String,
      initialTargetId: (json['targetId'] ?? '') as String,
      initialLabel: (json['label'] ?? 'Keterangan') as String,
      initialNote: (json['note'] ?? '') as String,
      initialColor: Color((json['color'] ?? 0xFF38BDF8) as int),
      initialStyle: (json['style'] ?? 'curved') as String,
      initialAnimatedFlow: (json['animatedFlow'] ?? true) as bool,
      initialControlOffset: ctrlOff,
      initialSourceLocalAnchor: srcAnc,
      initialTargetLocalAnchor: dstAnc,
      initialSourceComponentId: (json['sourceComponentId'] ?? '') as String,
      initialTargetComponentId: (json['targetComponentId'] ?? '') as String,
      initialSourceLocalPos3D: srcPos3D,
      initialTargetLocalPos3D: dstPos3D,
      initialSourceVertexIndex: (json['sourceVertexIndex'] as num? ?? -1).toInt(),
      initialTargetVertexIndex: (json['targetVertexIndex'] as num? ?? -1).toInt(),
    );
  }
}
