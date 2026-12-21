class Pertemuan {
  const Pertemuan({
    this.idPertemuan,
    required this.idMatkul,
    required this.pertemuanKe,
    required this.tanggal,
    this.materi,
  });

  final int? idPertemuan;
  final int idMatkul;
  final int pertemuanKe;
  final String tanggal;
  final String? materi;

  factory Pertemuan.fromMap(Map<String, dynamic> map) {
    return Pertemuan(
      idPertemuan: map['id_pertemuan'] as int?,
      idMatkul: map['id_matkul'] as int,
      pertemuanKe: map['pertemuan_ke'] as int,
      tanggal: map['tanggal'] as String,
      materi: map['materi'] as String?,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (idPertemuan != null) 'id_pertemuan': idPertemuan,
      'id_matkul': idMatkul,
      'pertemuan_ke': pertemuanKe,
      'tanggal': tanggal,
      'materi': materi,
    };
  }

  Pertemuan copyWith({
    int? idPertemuan,
    int? idMatkul,
    int? pertemuanKe,
    String? tanggal,
    String? materi,
  }) {
    return Pertemuan(
      idPertemuan: idPertemuan ?? this.idPertemuan,
      idMatkul: idMatkul ?? this.idMatkul,
      pertemuanKe: pertemuanKe ?? this.pertemuanKe,
      tanggal: tanggal ?? this.tanggal,
      materi: materi ?? this.materi,
    );
  }

  @override
  String toString() {
    return 'Pertemuan(idPertemuan: $idPertemuan, idMatkul: $idMatkul, pertemuanKe: $pertemuanKe, tanggal: $tanggal, materi: $materi)';
  }
}
