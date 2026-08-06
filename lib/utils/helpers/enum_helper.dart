class EnumHelper {
  static Map mapStringKey(List values) => {for (var value in values) (value as Enum).name: value};
  static Map mapEnumKey(List values) => {for (var value in values) value: (value as Enum).name};
}
