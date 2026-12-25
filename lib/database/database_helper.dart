import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../models/detail_absensi_model.dart';
import '../models/mahasiswa_model.dart';
import '../models/mata_kuliah_model.dart';
import '../models/pertemuan_model.dart';

class DatabaseHelper {
  DatabaseHelper._internal();

  static final DatabaseHelper instance = DatabaseHelper._internal();

  static const String databaseName = 'absen_kelas.db';
  static const int databaseVersion = 1;

  static const String tableMataKuliah = 'mata_kuliah';
  static const String tableMahasiswa = 'mahasiswa';
  static const String tablePertemuan = 'pertemuan';
  static const String tableDetailAbsensi = 'detail_absensi';

  Database? _database;
  bool _ffiInitialized = false;

  Future<Database> get database async {
    final existing = _database;
    if (existing != null && existing.isOpen) {
      return existing;
    }
    _database = await _initDatabase();
    return _database!;
  }

  void _ensureDatabaseFactory() {
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux) && !_ffiInitialized) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      _ffiInitialized = true;
    }
  }

  Future<String> getDatabaseFilePath() async {
    _ensureDatabaseFactory();
    final dbDir = await getDatabasesPath();
    return p.join(dbDir, databaseName);
  }

  Future<Database> _initDatabase() async {
    final path = await getDatabaseFilePath();
    return openDatabase(
      path,
      version: databaseVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
    );
  }

  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON;');
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableMataKuliah (
        id_matkul INTEGER PRIMARY KEY AUTOINCREMENT,
        kode_kelas TEXT NOT NULL,
        nama_matkul TEXT NOT NULL,
        sks INTEGER NOT NULL,
        semester TEXT NOT NULL
      );
    ''');

    await db.execute('''
      CREATE TABLE $tableMahasiswa (
        nim TEXT NOT NULL,
        id_matkul INTEGER NOT NULL,
        nama_lengkap TEXT NOT NULL,
        PRIMARY KEY (nim, id_matkul),
        FOREIGN KEY (id_matkul) REFERENCES $tableMataKuliah (id_matkul) ON DELETE CASCADE
      );
    ''');

    await db.execute('''
      CREATE TABLE $tablePertemuan (
        id_pertemuan INTEGER PRIMARY KEY AUTOINCREMENT,
        id_matkul INTEGER NOT NULL,
        pertemuan_ke INTEGER NOT NULL,
        tanggal TEXT NOT NULL,
        materi TEXT,
        UNIQUE (id_matkul, pertemuan_ke),
        FOREIGN KEY (id_matkul) REFERENCES $tableMataKuliah (id_matkul) ON DELETE CASCADE
      );
    ''');

    await db.execute('''
      CREATE TABLE $tableDetailAbsensi (
        id_absen INTEGER PRIMARY KEY AUTOINCREMENT,
        id_pertemuan INTEGER NOT NULL,
        nim TEXT NOT NULL,
        id_matkul INTEGER NOT NULL,
        status TEXT NOT NULL CHECK (status IN ('H', 'I', 'S', 'A')),
        keterangan TEXT,
        UNIQUE (id_pertemuan, nim),
        FOREIGN KEY (id_pertemuan) REFERENCES $tablePertemuan (id_pertemuan) ON DELETE CASCADE,
        FOREIGN KEY (nim, id_matkul) REFERENCES $tableMahasiswa (nim, id_matkul) ON DELETE CASCADE
      );
    ''');
  }

  Future<void> close() async {
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
    }
    _database = null;
  }

  // ==================== CRUD: mata_kuliah ====================

  Future<int> insertMataKuliah(MataKuliah mataKuliah) async {
    final db = await database;
    return db.insert(tableMataKuliah, mataKuliah.toMap());
  }

  Future<List<MataKuliah>> getAllMataKuliah() async {
    final db = await database;
    final maps = await db.query(
      tableMataKuliah,
      orderBy: 'nama_matkul ASC, kode_kelas ASC',
    );
    return maps.map(MataKuliah.fromMap).toList();
  }

  Future<MataKuliah?> getMataKuliahById(int idMatkul) async {
    final db = await database;
    final maps = await db.query(
      tableMataKuliah,
      where: 'id_matkul = ?',
      whereArgs: [idMatkul],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return MataKuliah.fromMap(maps.first);
  }

  Future<int> updateMataKuliah(MataKuliah mataKuliah) async {
    final id = mataKuliah.idMatkul;
    if (id == null) {
      throw ArgumentError('idMatkul wajib diisi untuk updateMataKuliah.');
    }
    final db = await database;
    return db.update(
      tableMataKuliah,
      mataKuliah.toMap(),
      where: 'id_matkul = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteMataKuliah(int idMatkul) async {
    final db = await database;
    return db.delete(
      tableMataKuliah,
      where: 'id_matkul = ?',
      whereArgs: [idMatkul],
    );
  }

  // ==================== CRUD: mahasiswa ====================

  Future<int> insertMahasiswa(Mahasiswa mahasiswa) async {
    final db = await database;
    return db.insert(
      tableMahasiswa,
      mahasiswa.toMap(),
      conflictAlgorithm: ConflictAlgorithm.abort,
    );
  }

  Future<int> insertMahasiswaBatch(
    List<Mahasiswa> mahasiswaList, {
    ConflictAlgorithm conflictAlgorithm = ConflictAlgorithm.ignore,
  }) async {
    if (mahasiswaList.isEmpty) return 0;
    final db = await database;
    return db.transaction((txn) async {
      final batch = txn.batch();
      for (final mahasiswa in mahasiswaList) {
        batch.insert(
          tableMahasiswa,
          mahasiswa.toMap(),
          conflictAlgorithm: conflictAlgorithm,
        );
      }
      final results = await batch.commit(noResult: false);
      return results.where((result) => result is int && result > 0).length;
    });
  }

  Future<List<Mahasiswa>> getMahasiswaByMatkul(int idMatkul) async {
    final db = await database;
    final maps = await db.query(
      tableMahasiswa,
      where: 'id_matkul = ?',
      whereArgs: [idMatkul],
      orderBy: 'nim ASC',
    );
    return maps.map(Mahasiswa.fromMap).toList();
  }

  Future<Mahasiswa?> getMahasiswaByKey({
    required String nim,
    required int idMatkul,
  }) async {
    final db = await database;
    final maps = await db.query(
      tableMahasiswa,
      where: 'nim = ? AND id_matkul = ?',
      whereArgs: [nim, idMatkul],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return Mahasiswa.fromMap(maps.first);
  }

  Future<int> updateMahasiswa(
    Mahasiswa mahasiswa, {
    String? oldNim,
  }) async {
    final db = await database;
    return db.update(
      tableMahasiswa,
      mahasiswa.toMap(),
      where: 'nim = ? AND id_matkul = ?',
      whereArgs: [oldNim ?? mahasiswa.nim, mahasiswa.idMatkul],
    );
  }

  Future<int> deleteMahasiswa({
    required String nim,
    required int idMatkul,
  }) async {
    final db = await database;
    return db.delete(
      tableMahasiswa,
      where: 'nim = ? AND id_matkul = ?',
      whereArgs: [nim, idMatkul],
    );
  }

  // ==================== CRUD: pertemuan ====================

  Future<int> getNextPertemuanKe(int idMatkul) async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COALESCE(MAX(pertemuan_ke), 0) + 1 AS next_ke FROM $tablePertemuan WHERE id_matkul = ?',
      [idMatkul],
    );
    return (result.first['next_ke'] as int?) ?? 1;
  }

  Future<int> insertPertemuan(Pertemuan pertemuan) async {
    final db = await database;
    return db.insert(tablePertemuan, pertemuan.toMap());
  }

  Future<List<Pertemuan>> getPertemuanByMatkul(int idMatkul) async {
    final db = await database;
    final maps = await db.query(
      tablePertemuan,
      where: 'id_matkul = ?',
      whereArgs: [idMatkul],
      orderBy: 'pertemuan_ke ASC',
    );
    return maps.map(Pertemuan.fromMap).toList();
  }

  Future<Pertemuan?> getPertemuanById(int idPertemuan) async {
    final db = await database;
    final maps = await db.query(
      tablePertemuan,
      where: 'id_pertemuan = ?',
      whereArgs: [idPertemuan],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return Pertemuan.fromMap(maps.first);
  }

  Future<int> updatePertemuan(Pertemuan pertemuan) async {
    final id = pertemuan.idPertemuan;
    if (id == null) {
      throw ArgumentError('idPertemuan wajib diisi untuk updatePertemuan.');
    }
    final db = await database;
    return db.update(
      tablePertemuan,
      pertemuan.toMap(),
      where: 'id_pertemuan = ?',
      whereArgs: [id],
    );
  }

  Future<int> deletePertemuan(int idPertemuan) async {
    final db = await database;
    return db.delete(
      tablePertemuan,
      where: 'id_pertemuan = ?',
      whereArgs: [idPertemuan],
    );
  }

  /// Membuat sesi pertemuan baru sekaligus membuat baris absensi awal
  /// berstatus 'H' (Hadir) untuk seluruh mahasiswa pada mata kuliah tersebut
  /// dalam satu transaksi atomik.
  Future<Pertemuan> createPertemuanWithDefaultAbsen({
    required int idMatkul,
    required String tanggal,
    String? materi,
    int? pertemuanKe,
  }) async {
    final db = await database;
    return db.transaction((txn) async {
      final resolvedPertemuanKe = pertemuanKe ??
          (((await txn.rawQuery(
                'SELECT COALESCE(MAX(pertemuan_ke), 0) + 1 AS next_ke FROM $tablePertemuan WHERE id_matkul = ?',
                [idMatkul],
              ))
                  .first['next_ke'] as int?) ??
              1);

      final pertemuan = Pertemuan(
        idMatkul: idMatkul,
        pertemuanKe: resolvedPertemuanKe,
        tanggal: tanggal,
        materi: materi,
      );

      final idPertemuan = await txn.insert(tablePertemuan, pertemuan.toMap());

      final mahasiswaRows = await txn.query(
        tableMahasiswa,
        columns: ['nim'],
        where: 'id_matkul = ?',
        whereArgs: [idMatkul],
        orderBy: 'nim ASC',
      );

      if (mahasiswaRows.isNotEmpty) {
        final batch = txn.batch();
        for (final row in mahasiswaRows) {
          final nim = row['nim'] as String;
          batch.insert(
            tableDetailAbsensi,
            DetailAbsensi(
              idPertemuan: idPertemuan,
              nim: nim,
              idMatkul: idMatkul,
              status: DetailAbsensi.statusHadir,
            ).toMap(),
          );
        }
        await batch.commit(noResult: true);
      }

      return pertemuan.copyWith(idPertemuan: idPertemuan);
    });
  }

  // ==================== CRUD: detail_absensi ====================

  Future<int> insertDetailAbsensi(DetailAbsensi detail) async {
    final db = await database;
    return db.insert(tableDetailAbsensi, detail.toMap());
  }

  Future<List<DetailAbsensi>> getDetailAbsensiByPertemuan(
    int idPertemuan,
  ) async {
    final db = await database;
    final maps = await db.query(
      tableDetailAbsensi,
      where: 'id_pertemuan = ?',
      whereArgs: [idPertemuan],
      orderBy: 'nim ASC',
    );
    return maps.map(DetailAbsensi.fromMap).toList();
  }

  Future<DetailAbsensi?> getDetailAbsensiById(int idAbsen) async {
    final db = await database;
    final maps = await db.query(
      tableDetailAbsensi,
      where: 'id_absen = ?',
      whereArgs: [idAbsen],
      limit: 1,
    );
    if (maps.isEmpty) return null;
    return DetailAbsensi.fromMap(maps.first);
  }

  Future<int> updateDetailAbsensi(DetailAbsensi detail) async {
    final id = detail.idAbsen;
    if (id == null) {
      throw ArgumentError('idAbsen wajib diisi untuk updateDetailAbsensi.');
    }
    final db = await database;
    return db.update(
      tableDetailAbsensi,
      detail.toMap(),
      where: 'id_absen = ?',
      whereArgs: [id],
    );
  }

  Future<int> updateStatusAbsensi({
    required int idPertemuan,
    required String nim,
    required String status,
    String? keterangan,
  }) async {
    if (!DetailAbsensi.validStatuses.contains(status)) {
      throw ArgumentError(
        'Status absensi tidak valid: $status. Gunakan H, I, S, atau A.',
      );
    }
    final db = await database;
    return db.update(
      tableDetailAbsensi,
      {
        'status': status,
        'keterangan': keterangan,
      },
      where: 'id_pertemuan = ? AND nim = ?',
      whereArgs: [idPertemuan, nim],
    );
  }

  Future<int> deleteDetailAbsensi(int idAbsen) async {
    final db = await database;
    return db.delete(
      tableDetailAbsensi,
      where: 'id_absen = ?',
      whereArgs: [idAbsen],
    );
  }

  // ==================== FR-06: REKAP KEHADIRAN ====================

  /// Mengambil rekap kehadiran otomatis seluruh mahasiswa pada satu mata kuliah.
  Future<List<Map<String, dynamic>>> getRekapByMatkul(int idMatkul) async {
    final db = await database;
    return db.rawQuery('''
      SELECT
        m.nim,
        m.nama_lengkap,
        (
          SELECT COUNT(*)
          FROM $tablePertemuan p
          WHERE p.id_matkul = m.id_matkul
        ) AS total_pertemuan,
        SUM(CASE WHEN d.status = 'H' THEN 1 ELSE 0 END) AS jumlah_h,
        SUM(CASE WHEN d.status = 'I' THEN 1 ELSE 0 END) AS jumlah_i,
        SUM(CASE WHEN d.status = 'S' THEN 1 ELSE 0 END) AS jumlah_s,
        SUM(CASE WHEN d.status = 'A' THEN 1 ELSE 0 END) AS jumlah_a
      FROM $tableMahasiswa m
      LEFT JOIN $tableDetailAbsensi d
        ON d.nim = m.nim AND d.id_matkul = m.id_matkul
      WHERE m.id_matkul = ?
      GROUP BY m.nim, m.nama_lengkap
      ORDER BY m.nim ASC
    ''', [idMatkul]);
  }
}
