class RekapAbsensi {
  const RekapAbsensi({
    required this.nim,
    required this.namaLengkap,
    required this.totalPertemuan,
    required this.hadir,
    required this.izin,
    required this.sakit,
    required this.alpa,
  });

  final String nim;
  final String namaLengkap;
  final int totalPertemuan;
  final int hadir;
  final int izin;
  final int sakit;
  final int alpa;

  double get persentase =>
      totalPertemuan == 0 ? 0.0 : (hadir / totalPertemuan) * 100.0;

  bool get isBelowThreshold => totalPertemuan > 0 && persentase < 75.0;

  factory RekapAbsensi.fromMap(Map<String, dynamic> map) {
    return RekapAbsensi(
      nim: map['nim'] as String,
      namaLengkap: map['nama_lengkap'] as String,
      totalPertemuan: (map['total_pertemuan'] as int?) ?? 0,
      hadir: (map['jumlah_h'] as int?) ?? 0,
      izin: (map['jumlah_i'] as int?) ?? 0,
      sakit: (map['jumlah_s'] as int?) ?? 0,
      alpa: (map['jumlah_a'] as int?) ?? 0,
    );
  }
}
