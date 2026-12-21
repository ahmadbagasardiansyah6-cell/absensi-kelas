class DetailAbsensi {
  const DetailAbsensi({
    this.idAbsen,
    required this.idPertemuan,
    required this.nim,
    required this.idMatkul,
    required this.status,
    this.keterangan,
  });

  static const String statusHadir = 'H';
  static const String statusIzin = 'I';
  static const String statusSakit = 'S';
  static const String statusAlpa = 'A';

  static const List<String> validStatuses = [
    statusHadir,
    statusIzin,
    statusSakit,
    statusAlpa,
  ];

  final int? idAbsen;
  final int idPertemuan;
  final String nim;
  final int idMatkul;
  final String status;
  final String? keterangan;

  factory DetailAbsensi.fromMap(Map<String, dynamic> map) {
    return DetailAbsensi(
      idAbsen: map['id_absen'] as int?,
      idPertemuan: map['id_pertemuan'] as int,
      nim: map['nim'] as String,
      idMatkul: map['id_matkul'] as int,
      status: map['status'] as String,
      keterangan: map['keterangan'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (idAbsen != null) 'id_absen': idAbsen,
      'id_pertemuan': idPertemuan,
      'nim': nim,
      'id_matkul': idMatkul,
      'status': status,
      'keterangan': keterangan,
    };
  }

  DetailAbsensi copyWith({
    int? idAbsen,
    int? idPertemuan,
    String? nim,
    int? idMatkul,
    String? status,
    String? keterangan,
  }) {
    return DetailAbsensi(
      idAbsen: idAbsen ?? this.idAbsen,
      idPertemuan: idPertemuan ?? this.idPertemuan,
      nim: nim ?? this.nim,
      idMatkul: idMatkul ?? this.idMatkul,
      status: status ?? this.status,
      keterangan: keterangan ?? this.keterangan,
    );
  }

  @override
  String toString() {
    return 'DetailAbsensi(idAbsen: $idAbsen, idPertemuan: $idPertemuan, nim: $nim, idMatkul: $idMatkul, status: $status, keterangan: $keterangan)';
  }
}
