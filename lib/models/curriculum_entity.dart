enum CurriculumEntityType { studyProgram, module, learningUnit, activity }

enum NodeLevel { root, level1, level2, level3 }

abstract class CurriculumEntity {
  final String id;
  final String title;
  final String? briefDescription; // Added briefDescription field
  final int order;
  final dynamic data;
  final NodeLevel level;
  final List<CurriculumEntity> children;
  CurriculumEntity? parent;

  CurriculumEntity({
    required this.id,
    required this.title,
    this.briefDescription, // Added to constructor
    required this.order,
    this.data,
    required this.level,
    List<CurriculumEntity>? children,
    this.parent,
  }) : children = children ?? <CurriculumEntity>[] {
    if (parent != null) {
      parent!.children.add(this);
    }
  }

  CurriculumEntityType get type;

  int get index => parent?.children.indexOf(this) ?? -1;

  void insertChild(int index, CurriculumEntity node) {
    if (node.parent == this && node.index < index) {
      index--;
    }
    node.parent?.children.remove(node);
    node.parent = this;
    children.insert(index, node);
  }

  @override
  String toString() => title;
}

class StudyProgramEntity extends CurriculumEntity {
  StudyProgramEntity({
    required super.id,
    required super.title,
    super.briefDescription, // Added to constructor
    required super.order,
    super.data,
    super.parent,
  }) : super(level: NodeLevel.root);

  @override
  CurriculumEntityType get type => CurriculumEntityType.studyProgram;
}

class ModuleEntity extends CurriculumEntity {
  ModuleEntity({
    required super.id,
    required super.title,
    super.briefDescription, // Added to constructor
    required super.order,
    super.data,
    super.parent,
  }) : super(level: NodeLevel.level1);

  @override
  CurriculumEntityType get type => CurriculumEntityType.module;
}

class LearningUnitEntity extends CurriculumEntity {
  String moduleId;

  LearningUnitEntity({
    required super.id,
    required super.title,
    super.briefDescription, // Added to constructor
    required super.order,
    required this.moduleId,
    super.data,
    super.parent,
  }) : super(level: NodeLevel.level2);

  @override
  CurriculumEntityType get type => CurriculumEntityType.learningUnit;
}

class ActivityEntity extends CurriculumEntity {
  String moduleId;
  String unitId;

  ActivityEntity({
    required super.id,
    required super.title,
    super.briefDescription, // Added to constructor
    required super.order,
    required this.moduleId,
    required this.unitId,
    super.data,
    super.parent,
  }) : super(level: NodeLevel.level3);

  @override
  CurriculumEntityType get type => CurriculumEntityType.activity;
}
