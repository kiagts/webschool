enum InstitutionalHierarchyEntityType { institution, faculty, department, trackMajor, studyYear, section, classroom }

enum NodeLevel { root, level1, level2, level3, level4, level5, level6 }

abstract class InstitutionalHierarchyEntity {
  final String id;
  final String title;
  final String? briefDescription;
  final int order;
  final dynamic data;
  final NodeLevel level;
  final List<InstitutionalHierarchyEntity> children;
  InstitutionalHierarchyEntity? parent;

  InstitutionalHierarchyEntity({
    required this.id,
    required this.title,
    this.briefDescription,
    required this.order,
    this.data,
    required this.level,
    List<InstitutionalHierarchyEntity>? children,
    this.parent,
  }) : children = children ?? <InstitutionalHierarchyEntity>[] {
    if (parent != null) {
      parent!.children.add(this);
    }
  }

  InstitutionalHierarchyEntityType get type;

  int get index => parent?.children.indexOf(this) ?? -1;

  void insertChild(int index, InstitutionalHierarchyEntity node) {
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

class InstitutionEntity extends InstitutionalHierarchyEntity {
  InstitutionEntity({
    required super.id,
    required super.title,
    super.briefDescription,
    required super.order,
    super.data,
    super.parent,
  }) : super(level: NodeLevel.root);

  @override
  InstitutionalHierarchyEntityType get type => InstitutionalHierarchyEntityType.institution;
}

class FacultyEntity extends InstitutionalHierarchyEntity {
  String institutionId;

  FacultyEntity({
    required super.id,
    required super.title,
    super.briefDescription,
    required super.order,
    required this.institutionId,
    super.data,
    super.parent,
  }) : super(level: NodeLevel.level1);

  @override
  InstitutionalHierarchyEntityType get type => InstitutionalHierarchyEntityType.faculty;
}

class DepartmentEntity extends InstitutionalHierarchyEntity {
  String? facultyId;

  DepartmentEntity({
    required super.id,
    required super.title,
    super.briefDescription,
    required super.order,
    this.facultyId,
    super.data,
    super.parent,
  }) : super(level: NodeLevel.level2);

  @override
  InstitutionalHierarchyEntityType get type => InstitutionalHierarchyEntityType.department;
}

class TrackMajorEntity extends InstitutionalHierarchyEntity {
  String departmentId;
  String? facultyId;

  TrackMajorEntity({
    required super.id,
    required super.title,
    super.briefDescription,
    required super.order,
    required this.departmentId,
    this.facultyId,
    super.data,
    super.parent,
  }) : super(level: NodeLevel.level3);

  @override
  InstitutionalHierarchyEntityType get type => InstitutionalHierarchyEntityType.trackMajor;
}

class StudyYearEntity extends InstitutionalHierarchyEntity {
  StudyYearEntity({
    required super.id,
    required super.title,
    super.briefDescription,
    required super.order,
    super.data,
    super.parent,
  }) : super(level: NodeLevel.level4);

  @override
  InstitutionalHierarchyEntityType get type => InstitutionalHierarchyEntityType.studyYear;
}

class SectionEntity extends InstitutionalHierarchyEntity {
  String studyYearId;
  int? studyDuration;

  SectionEntity({
    required super.id,
    required super.title,
    super.briefDescription,
    required super.order,
    required this.studyYearId,
    this.studyDuration,
    super.data,
    super.parent,
  }) : super(level: NodeLevel.level5);

  @override
  InstitutionalHierarchyEntityType get type => InstitutionalHierarchyEntityType.section;
}

class ClassroomEntity extends InstitutionalHierarchyEntity {
  String sectionId;
  String studyYearId;
  String? trackMajorId;
  String? departmentId;
  String? facultyId;

  ClassroomEntity({
    required super.id,
    required super.title,
    super.briefDescription,
    required super.order,
    required this.sectionId,
    required this.studyYearId,
    this.trackMajorId,
    this.departmentId,
    this.facultyId,
    super.data,
    super.parent,
  }) : super(level: NodeLevel.level6);

  @override
  InstitutionalHierarchyEntityType get type => InstitutionalHierarchyEntityType.classroom;
}
