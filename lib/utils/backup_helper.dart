import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';

import '../database/database_helper.dart';

class BackupResult {
  const BackupResult({
    required this.success,
    this.canceled = false,
    this.message,
    this.fileName,
  });

  final bool success;
  final bool canceled;
  final String? message;
  final String? fileName;
}

class DatabaseFileInfo {
  const DatabaseFileInfo({
    required this.path,
    required this.exists,
    required this.sizeBytes,
  });

  final String path;
  final bool exists;
  final int sizeBytes;

  String get formattedSize {
    if (!exists) return 'Belum dibuat';
    if (sizeBytes < 1024) return '$sizeBytes B';
    final kb = sizeBytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(1)} KB';
    final mb = kb / 1024;
    return '${mb.toStringAsFixed(2)} MB';
  }
}

class BackupHelper {
  BackupHelper._();

  static const List<int> _sqliteMagicHeader = [
    0x53, 0x51, 0x4C, 0x69, 0x74, 0x65, 0x20, 0x66,
    0x6F, 0x72, 0x6D, 0x61, 0x74, 0x20, 0x33, 0x00,
  ];

  static Future<DatabaseFileInfo> getDatabaseInfo() async {
    final dbPath = await DatabaseHelper.instance.getDatabaseFilePath();
    final file = File(dbPath);
    final exists = await file.exists();
    final size = exists ? await file.length() : 0;
    return DatabaseFileInfo(path: dbPath, exists: exists, sizeBytes: size);
  }

  /// Menyalin file database SQLite (`.db`) ke penyimpanan lokal yang dipilih pengguna.
  static Future<BackupResult> backupDatabase() async {
    try {
      // Pastikan database terbuka setidaknya sekali dan tutup agar seluruh data ter-flush.
      await DatabaseHelper.instance.database;
      await DatabaseHelper.instance.close();

      final dbPath = await DatabaseHelper.instance.getDatabaseFilePath();
      final dbFile = File(dbPath);
      if (!await dbFile.exists()) {
        return const BackupResult(
          success: false,
          message: 'File database belum ditemukan.',
        );
      }

      final bytes = await dbFile.readAsBytes();
      final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
      final fileName = 'backup_absen_kelas_$timestamp.db';

      final savedUri = await FilePicker.saveFile(
        dialogTitle: 'Simpan Backup Database (.db)',
        fileName: fileName,
        bytes: bytes,
        mimeType: 'application/octet-stream',
      );

      if (savedUri == null) {
        return const BackupResult(success: false, canceled: true);
      }

      return BackupResult(
        success: true,
        fileName: fileName,
        message: 'Backup berhasil disimpan sebagai $fileName.',
      );
    } catch (e) {
      return BackupResult(
        success: false,
        message: 'Gagal membuat backup database: $e',
      );
    }
  }

  /// Memilih file `.db` SQLite dari penyimpanan lokal lalu mengganti database saat ini.
  static Future<BackupResult> restoreDatabase() async {
    try {
      // Menggunakan FileType.any agar file .db tidak dinonaktifkan di file manager Android.
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Pilih File Backup Database (.db)',
        type: FileType.any,
      );

      if (picked == null) {
        return const BackupResult(success: false, canceled: true);
      }

      final bytes = await picked.readAsBytes();
      if (!_isValidSqliteFile(bytes)) {
        return const BackupResult(
          success: false,
          message:
              'File yang dipilih bukan database SQLite (.db) yang valid.',
        );
      }

      final dbPath = await DatabaseHelper.instance.getDatabaseFilePath();
      await DatabaseHelper.instance.close();

      final targetFile = File(dbPath);
      await targetFile.parent.create(recursive: true);

      // Bersihkan file sidecar WAL/SHM jika ada agar SQLite membaca file baru dengan bersih.
      for (final suffix in ['-wal', '-shm', '-journal']) {
        final sidecar = File('$dbPath$suffix');
        if (await sidecar.exists()) {
          await sidecar.delete();
        }
      }

      await targetFile.writeAsBytes(bytes, flush: true);

      // Buka ulang database untuk memverifikasi integritas koneksi.
      await DatabaseHelper.instance.database;

      return BackupResult(
        success: true,
        fileName: picked.name,
        message: 'Database berhasil dipulihkan dari ${picked.name}.',
      );
    } catch (e) {
      return BackupResult(
        success: false,
        message: 'Gagal memulihkan database: $e',
      );
    }
  }

  static bool _isValidSqliteFile(List<int> bytes) {
    if (bytes.length < _sqliteMagicHeader.length) return false;
    for (var i = 0; i < _sqliteMagicHeader.length; i++) {
      if (bytes[i] != _sqliteMagicHeader[i]) return false;
    }
    return true;
  }
}
