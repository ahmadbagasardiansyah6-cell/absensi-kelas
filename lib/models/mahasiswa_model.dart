class Mahasiswa {
  const Mahasiswa({
    required this.nim,
    required this.idMatkul,
    required this.namaLengkap,
  });

  final String nim;
  final int idMatkul;
  final String namaLengkap;

  factory Mahasiswa.fromMap(Map<String, dynamic> map) {
    return Mahasiswa(
      nim: map['nim'] as String,
      idMatkul: map['id_matkul'] as int,
      namaLengkap: map['nama_lengkap'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'nim': nim,
      'id_matkul': idMatkul,
      'nama_lengkap': namaLengkap,
    };
  }

  Mahasiswa copyWith({
    String? nim,
    int? idMatkul,
    String? namaLengkap,
  }) {
    return Mahasiswa(
      nim: nim ?? this.nim,
      idMatkul: idMatkul ?? this.idMatkul,
      namaLengkap: namaLengkap ?? this.namaLengkap,
    );
  }

  @override
  String toString() {
    return 'Mahasiswa(nim: $nim, idMatkul: $idMatkul, namaLengkap: $namaLengkap)';
  }
}
