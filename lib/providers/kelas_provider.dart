import 'package:flutter/foundation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../database/database_helper.dart';
import '../models/mahasiswa_model.dart';
import '../models/mata_kuliah_model.dart';
import '../models/pertemuan_model.dart';

class KelasProvider extends ChangeNotifier {
  KelasProvider({DatabaseHelper? dbHelper})
      : _dbHelper = dbHelper ?? DatabaseHelper.instance;

  final DatabaseHelper _dbHelper;

  List<MataKuliah> _kelasList = [];
  final Map<int, int> _jumlahMahasiswaMap = {};
  final Map<int, int> _jumlahPertemuanMap = {};
  bool _isLoadingKelas = false;
  String? _errorMessage;

  int? _activeMatkulId;
  List<Mahasiswa> _mahasiswaList = [];
  List<Pertemuan> _pertemuanList = [];
  bool _isLoadingDetail = false;

  List<MataKuliah> get kelasList => List.unmodifiable(_kelasList);
  bool get isLoadingKelas => _isLoadingKelas;
  String? get errorMessage => _errorMessage;

  int? get activeMatkulId => _activeMatkulId;
  List<Mahasiswa> get mahasiswaList => List.unmodifiable(_mahasiswaList);
  List<Pertemuan> get pertemuanList => List.unmodifiable(_pertemuanList);
  bool get isLoadingDetail => _isLoadingDetail;

  int jumlahMahasiswa(int? idMatkul) =>
      idMatkul == null ? 0 : (_jumlahMahasiswaMap[idMatkul] ?? 0);

  int jumlahPertemuan(int? idMatkul) =>
      idMatkul == null ? 0 : (_jumlahPertemuanMap[idMatkul] ?? 0);

  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  // ==================== FR-01: MATA KULIAH ====================

  Future<void> loadKelas() async {
    _isLoadingKelas = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final list = await _dbHelper.getAllMataKuliah();
      final mhsCounts = <int, int>{};
      final pertemuanCounts = <int, int>{};

      for (final kelas in list) {
        final id = kelas.idMatkul;
        if (id != null) {
          final mhs = await _dbHelper.getMahasiswaByMatkul(id);
          final ptm = await _dbHelper.getPertemuanByMatkul(id);
          mhsCounts[id] = mhs.length;
          pertemuanCounts[id] = ptm.length;
        }
      }

      _kelasList = list;
      _jumlahMahasiswaMap
        ..clear()
        ..addAll(mhsCounts);
      _jumlahPertemuanMap
        ..clear()
        ..addAll(pertemuanCounts);
    } catch (e) {
      _errorMessage = 'Gagal memuat daftar kelas: $e';
    } finally {
      _isLoadingKelas = false;
      notifyListeners();
    }
  }

  Future<bool> addKelas(MataKuliah mataKuliah) async {
    try {
      await _dbHelper.insertMataKuliah(mataKuliah);
      await loadKelas();
      return true;
    } catch (e) {
      _errorMessage = 'Gagal menambahkan kelas: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> updateKelas(MataKuliah mataKuliah) async {
    try {
      await _dbHelper.updateMataKuliah(mataKuliah);
      await loadKelas();
      return true;
    } catch (e) {
      _errorMessage = 'Gagal memperbarui kelas: $e';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteKelas(int idMatkul) async {
    try {
      await _dbHelper.deleteMataKuliah(idMatkul);
      if (_activeMatkulId == idMatkul) {
        _activeMatkulId = null;
        _mahasiswaList = [];
        _pertemuanList = [];
      }
      await loadKelas();
      return true;
    } catch (e) {
      _errorMessage = 'Gagal menghapus kelas: $e';
      notifyListeners();
      return false;
    }
  }

  // ==================== DETAIL KELAS (MAHASISWA & PERTEMUAN) ====================

  Future<void> loadDetailKelas(int idMatkul) async {
    _activeMatkulId = idMatkul;
    _isLoadingDetail = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _dbHelper.getMahasiswaByMatkul(idMatkul),
        _dbHelper.getPertemuanByMatkul(idMatkul),
      ]);

      final mhs = results[0] as List<Mahasiswa>;
      final ptm = results[1] as List<Pertemuan>;

      _mahasiswaList = mhs;
      _pertemuanList = ptm;
      _jumlahMahasiswaMap[idMatkul] = mhs.length;
      _jumlahPertemuanMap[idMatkul] = ptm.length;
    } catch (e) {
      _errorMessage = 'Gagal memuat detail kelas: $e';
    } finally {
      _isLoadingDetail = false;
      notifyListeners();
    }
  }

  // ==================== FR-02: MAHASISWA ====================

  Future<void> loadMahasiswa(int idMatkul) async {
    try {
      final list = await _dbHelper.getMahasiswaByMatkul(idMatkul);
      if (_activeMatkulId == idMatkul) {
        _mahasiswaList = list;
      }
      _jumlahMahasiswaMap[idMatkul] = list.length;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Gagal memuat daftar mahasiswa: $e';
      notifyListeners();
    }
  }

  /// Mengembalikan `null` jika berhasil, atau pesan error jika gagal (mis. NIM duplikat).
  Future<String?> addMahasiswa(Mahasiswa mahasiswa) async {
    try {
      await _dbHelper.insertMahasiswa(mahasiswa);
      await loadMahasiswa(mahasiswa.idMatkul);
      return null;
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        return 'NIM ${mahasiswa.nim} sudah terdaftar di kelas ini.';
      }
      return 'Gagal menambahkan mahasiswa: ${e.toString()}';
    } catch (e) {
      return 'Gagal menambahkan mahasiswa: $e';
    }
  }

  /// Mengembalikan `null` jika berhasil, atau pesan error jika gagal.
  Future<String?> updateMahasiswa(
    Mahasiswa mahasiswa, {
    String? oldNim,
  }) async {
    try {
      await _dbHelper.updateMahasiswa(mahasiswa, oldNim: oldNim);
      await loadMahasiswa(mahasiswa.idMatkul);
      return null;
    } on DatabaseException catch (e) {
      if (e.isUniqueConstraintError()) {
        return 'NIM ${mahasiswa.nim} sudah digunakan mahasiswa lain di kelas ini.';
      }
      return 'Gagal memperbarui mahasiswa: ${e.toString()}';
    } catch (e) {
      return 'Gagal memperbarui mahasiswa: $e';
    }
  }

  Future<bool> deleteMahasiswa({
    required String nim,
    required int idMatkul,
  }) async {
    try {
      await _dbHelper.deleteMahasiswa(nim: nim, idMatkul: idMatkul);
      await loadMahasiswa(idMatkul);
      return true;
    } catch (e) {
      _errorMessage = 'Gagal menghapus mahasiswa: $e';
      notifyListeners();
      return false;
    }
  }

  /// Mengimpor daftar mahasiswa secara batch; baris duplikat (NIM sudah ada) diabaikan.
  Future<int> importMahasiswaBatch(
    int idMatkul,
    List<Mahasiswa> mahasiswaList,
  ) async {
    try {
      final inserted = await _dbHelper.insertMahasiswaBatch(
        mahasiswaList,
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
      await loadMahasiswa(idMatkul);
      return inserted;
    } catch (e) {
      _errorMessage = 'Gagal mengimpor mahasiswa: $e';
      notifyListeners();
      return 0;
    }
  }

  // ==================== PERTEMUAN (PRATINJAU / KESIAPAN FR-03) ====================

  Future<void> loadPertemuan(int idMatkul) async {
    try {
      final list = await _dbHelper.getPertemuanByMatkul(idMatkul);
      if (_activeMatkulId == idMatkul) {
        _pertemuanList = list;
      }
      _jumlahPertemuanMap[idMatkul] = list.length;
      notifyListeners();
    } catch (e) {
      _errorMessage = 'Gagal memuat daftar pertemuan: $e';
      notifyListeners();
    }
  }

  Future<Pertemuan?> createPertemuan({
    required int idMatkul,
    required String tanggal,
    String? materi,
  }) async {
    try {
      final created = await _dbHelper.createPertemuanWithDefaultAbsen(
        idMatkul: idMatkul,
        tanggal: tanggal,
        materi: materi,
      );
      await loadPertemuan(idMatkul);
      return created;
    } catch (e) {
      _errorMessage = 'Gagal membuat pertemuan: $e';
      notifyListeners();
      return null;
    }
  }

  Future<bool> deletePertemuan(int idPertemuan, int idMatkul) async {
    try {
      await _dbHelper.deletePertemuan(idPertemuan);
      await loadPertemuan(idMatkul);
      return true;
    } catch (e) {
      _errorMessage = 'Gagal menghapus pertemuan: $e';
      notifyListeners();
      return false;
    }
  }
}
