class IdCardTemplateModel {
  final String title;
  final String subtitle;
  final String issuePlaceDate;
  final String signerRole;
  final String signerName;
  final String signerNip;
  final String orientation; // 'vertical' atau 'horizontal'

  IdCardTemplateModel({
    required this.title,
    required this.subtitle,
    required this.issuePlaceDate,
    required this.signerRole,
    required this.signerName,
    required this.signerNip,
    required this.orientation,
  });

  factory IdCardTemplateModel.fromMap(Map<String, dynamic> map) {
    return IdCardTemplateModel(
      title: map['title'] ?? 'KARTU PELAJAR',
      subtitle: map['subtitle'] ?? 'TAHUN PELAJARAN berjalan',
      issuePlaceDate: map['issuePlaceDate'] ?? 'Jakarta, 16 Juli 2024',
      signerRole: map['signerRole'] ?? 'Kepala Sekolah',
      signerName: map['signerName'] ?? 'Nama Lengkap, S.Pd',
      signerNip: map['signerNip'] ?? 'NIP. -',
      orientation: map['orientation'] ?? 'vertical',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'subtitle': subtitle,
      'issuePlaceDate': issuePlaceDate,
      'signerRole': signerRole,
      'signerName': signerName,
      'signerNip': signerNip,
      'orientation': orientation,
    };
  }
}
