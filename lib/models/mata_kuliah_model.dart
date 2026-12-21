class MataKuliah {
  const MataKuliah({
    this.idMatkul,
    required this.kodeKelas,
    required this.namaMatkul,
    required this.sks,
    required this.semester,
  });

  final int? idMatkul;
  final String kodeKelas;
  final String namaMatkul;
  final int sks;
  final String semester;

  factory MataKuliah.fromMap(Map<String, dynamic> map) {
    return MataKuliah(
      idMatkul: map['id_matkul'] as int?,
      kodeKelas: map['kode_kelas'] as String,
      namaMatkul: map['nama_matkul'] as String,
      sks: map['sks'] as int,
      semester: map['semester'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (idMatkul != null) 'id_matkul': idMatkul,
      'kode_kelas': kodeKelas,
      'nama_matkul': namaMatkul,
      'sks': sks,
      'semester': semester,
    };
  }

  MataKuliah copyWith({
    int? idMatkul,
    String? kodeKelas,
    String? namaMatkul,
    int? sks,
    String? semester,
  }) {
    return MataKuliah(
      idMatkul: idMatkul ?? this.idMatkul,
      kodeKelas: kodeKelas ?? this.kodeKelas,
      namaMatkul: namaMatkul ?? this.namaMatkul,
      sks: sks ?? this.sks,
      semester: semester ?? this.semester,
    );
  }

  @override
  String toString() {
    return 'MataKuliah(idMatkul: $idMatkul, kodeKelas: $kodeKelas, namaMatkul: $namaMatkul, sks: $sks, semester: $semester)';
  }
}
