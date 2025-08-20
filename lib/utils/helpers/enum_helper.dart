import 'package:enum_to_string/enum_to_string.dart';

class EnumHelper {
  static Map mapStringKey(List values) => {for (var value in values) EnumToString.convertToString(value): value};
  static Map mapEnumKey(List values) => {for (var value in values) value: EnumToString.convertToString(value)};
}
