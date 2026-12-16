part of 'object_store.dart';

class _Codec implements IsarReader, IsarWriter {
  final List<String> fields;
  final Map<String, dynamic> values;
  _Codec(this.fields, this.values);
  @override
  void writeDateTime(int i, DateTime? v) =>
      writeLong(i, v?.microsecondsSinceEpoch);
  @override
  DateTime? readDateTimeOrNull(int i) {
    final n = readLongOrNull(i);
    return n == null ? null : DateTime.fromMicrosecondsSinceEpoch(n);
  }

  @override
  DateTime readDateTime(int i) => readDateTimeOrNull(i)!;
  @override
  void writeStringList(int i, List<String?>? v) => values[fields[i]] = v;
  @override
  List<String>? readStringList(int i) =>
      (values[fields[i]] as List?)?.cast<String>();
  @override
  void writeLong(int i, int? v) => values[fields[i]] = v;
  @override
  int? readLongOrNull(int i) => values[fields[i]] as int?;
  @override
  int readLong(int i) => readLongOrNull(i)!;
  @override
  void writeByte(int i, int? v) => values[fields[i]] = v;
  @override
  int? readByteOrNull(int i) => values[fields[i]] as int?;
  @override
  int readByte(int i) => readByteOrNull(i)!;
  @override
  void writeDouble(int i, double? v) => values[fields[i]] = v;
  @override
  double? readDoubleOrNull(int i) => values[fields[i]] as double?;
  @override
  double readDouble(int i) => readDoubleOrNull(i)!;
  @override
  void writeBool(int i, bool? v) => values[fields[i]] = v;
  @override
  bool? readBoolOrNull(int i) => values[fields[i]] as bool?;
  @override
  bool readBool(int i) => readBoolOrNull(i)!;
  @override
  void writeString(int i, String? v) => values[fields[i]] = v;
  @override
  String? readStringOrNull(int i) => values[fields[i]] as String?;
  @override
  String readString(int i) => readStringOrNull(i)!;
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('Unsupported field ${invocation.memberName}');
}
