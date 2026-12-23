import 'package:flutter/foundation.dart';

import '../database/database_helper.dart';
import '../models/detail_absensi_model.dart';
import '../models/mahasiswa_model.dart';
import '../models/pertemuan_model.dart';

/// Model gabungan untuk menampilkan baris absensi mahasiswa beserta datanya.
class AbsensiItem {
  const AbsensiItem({
    required this.mahasiswa,
    required this.detail,
  });

  final Mahasiswa mahasiswa;
  final DetailAbsensi detail;

  String get nim => mahasiswa.nim;
  String get namaLengkap => mahasiswa.namaLengkap;
  String get status => detail.status;
  String? get keterangan => detail.keterangan;
  bool get hasKeterangan => keterangan != null && keterangan!.trim().isNotEmpty;

  AbsensiItem copyWith({
    Mahasiswa? mahasiswa,
    DetailAbsensi? detail,
  }) {
    return AbsensiItem(
      mahasiswa: mahasiswa ?? this.mahasiswa,
      detail: detail ?? this.detail,
    );
  }
}

class AbsensiProvider extends ChangeNotifier {
  AbsensiProvider({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  int? _activePertemuanId;
  Pertemuan? _activePertemuan;
  List<AbsensiItem> _items = [];
  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  DateTime? _lastSavedAt;

  int? get activePertemuanId => _activePertemuanId;
  Pertemuan? get activePertemuan => _activePertemuan;
  List<AbsensiItem> get items => List.unmodifiable(_items);
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get errorMessage => _errorMessage;
  DateTime? get lastSavedAt => _lastSavedAt;

  int get totalHadir =>
      _items.where((e) => e.status == DetailAbsensi.statusHadir).length;
  int get totalIzin =>
      _items.where((e) => e.status == DetailAbsensi.statusIzin).length;
  int get totalSakit =>
      _items.where((e) => e.status == DetailAbsensi.statusSakit).length;
  int get totalAlpa =>
      _items.where((e) => e.status == DetailAbsensi.statusAlpa).length;

  /// Memuat seluruh data absensi untuk suatu pertemuan (baik sesi baru maupun lama).
  Future<void> loadAbsensi(Pertemuan pertemuan) async {
    final idPertemuan = pertemuan.idPertemuan;
    if (idPertemuan == null) return;

    _activePertemuanId = idPertemuan;
    _activePertemuan = pertemuan;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _dbHelper.getMahasiswaByMatkul(pertemuan.idMatkul),
        _dbHelper.getDetailAbsensiByPertemuan(idPertemuan),
      ]);

      final mahasiswaList = results[0] as List<Mahasiswa>;
      final detailList = results[1] as List<DetailAbsensi>;

      final detailByNim = <String, DetailAbsensi>{
        for (final detail in detailList) detail.nim: detail,
      };

      final merged = <AbsensiItem>[];
      for (final mhs in mahasiswaList) {
        var detail = detailByNim[mhs.nim];
        if (detail == null) {
          // Jika mahasiswa baru ditambahkan setelah pertemuan lama dibuat,
          // buatkan baris absensi default 'H' agar tetap bisa dicatat/diubah.
          final newDetail = DetailAbsensi(
            idPertemuan: idPertemuan,
            nim: mhs.nim,
            idMatkul: mhs.idMatkul,
            status: DetailAbsensi.statusHadir,
          );
          final idAbsen = await _dbHelper.insertDetailAbsensi(newDetail);
          detail = newDetail.copyWith(idAbsen: idAbsen);
        }
        merged.add(AbsensiItem(mahasiswa: mhs, detail: detail));
      }

      _items = merged;
      _lastSavedAt = null;
    } catch (e) {
      _errorMessage = 'Gagal memuat data absensi: $e';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Mengubah status H/I/S/A satu mahasiswa secara instan (optimistic UI + auto-save SQLite).
  Future<bool> updateStatus({
    required String nim,
    required String newStatus,
  }) async {
    final idPertemuan = _activePertemuanId;
    if (idPertemuan == null) return false;
    if (!DetailAbsensi.validStatuses.contains(newStatus)) return false;

    final index = _items.indexWhere((item) => item.nim == nim);
    if (index == -1) return false;

    final previous = _items[index];
    if (previous.status == newStatus) return true;

    // Update UI langsung agar respons one-tap terasa instan.
    _items = List<AbsensiItem>.from(_items);
    _items[index] = previous.copyWith(
      detail: previous.detail.copyWith(status: newStatus),
    );
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _dbHelper.updateStatusAbsensi(
        idPertemuan: idPertemuan,
        nim: nim,
        status: newStatus,
        keterangan: previous.keterangan,
      );
      _lastSavedAt = DateTime.now();
      return true;
    } catch (e) {
      // Kembalikan state lama jika penyimpanan gagal.
      _items = List<AbsensiItem>.from(_items);
      _items[index] = previous;
      _errorMessage = 'Gagal menyimpan status: $e';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Menyimpan atau memperbarui catatan keterangan mahasiswa pada pertemuan aktif.
  Future<bool> updateKeterangan({
    required String nim,
    required String? keterangan,
  }) async {
    final idPertemuan = _activePertemuanId;
    if (idPertemuan == null) return false;

    final index = _items.indexWhere((item) => item.nim == nim);
    if (index == -1) return false;

    final normalized =
        (keterangan == null || keterangan.trim().isEmpty) ? null : keterangan.trim();
    final previous = _items[index];

    _items = List<AbsensiItem>.from(_items);
    _items[index] = previous.copyWith(
      detail: DetailAbsensi(
        idAbsen: previous.detail.idAbsen,
        idPertemuan: previous.detail.idPertemuan,
        nim: previous.detail.nim,
        idMatkul: previous.detail.idMatkul,
        status: previous.detail.status,
        keterangan: normalized,
      ),
    );
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _dbHelper.updateStatusAbsensi(
        idPertemuan: idPertemuan,
        nim: nim,
        status: previous.status,
        keterangan: normalized,
      );
      _lastSavedAt = DateTime.now();
      return true;
    } catch (e) {
      _items = List<AbsensiItem>.from(_items);
      _items[index] = previous;
      _errorMessage = 'Gagal menyimpan keterangan: $e';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Memperbarui metadata pertemuan (mis. tanggal atau catatan materi).
  Future<bool> updatePertemuanInfo({
    required Pertemuan pertemuan,
  }) async {
    try {
      await _dbHelper.updatePertemuan(pertemuan);
      if (_activePertemuanId == pertemuan.idPertemuan) {
        _activePertemuan = pertemuan;
      }
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = 'Gagal memperbarui info pertemuan: $e';
      notifyListeners();
      return false;
    }
  }

  /// Mengembalikan nomor pertemuan berikutnya untuk kelas tertentu.
  Future<int> getNextPertemuanKe(int idMatkul) {
    return _dbHelper.getNextPertemuanKe(idMatkul);
  }
}
