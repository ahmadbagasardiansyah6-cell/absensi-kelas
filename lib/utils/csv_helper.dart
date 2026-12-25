import 'dart:convert';
import 'dart:typed_data';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';

import '../models/mahasiswa_model.dart';
import '../models/mata_kuliah_model.dart';
import '../models/rekap_absensi_model.dart';

class CsvImportResult {
  const CsvImportResult({
    required this.mahasiswa,
    this.skippedRows = 0,
    this.canceled = false,
    this.fileName,
  });

  final List<Mahasiswa> mahasiswa;
  final int skippedRows;
  final bool canceled;
  final String? fileName;
}

class CsvHelper {
  CsvHelper._();

  /// Membuka pemilih file untuk memilih file `.csv` dengan format:
  /// `NIM,Nama Lengkap` (mendukung pemisah `,` maupun `;` serta header opsional).
  static Future<CsvImportResult> pickAndParseMahasiswa(int idMatkul) async {
    final file = await FilePicker.pickFile(
      dialogTitle: 'Pilih File CSV Mahasiswa',
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );

    if (file == null) {
      return const CsvImportResult(mahasiswa: [], canceled: true);
    }

    final bytes = await file.readAsBytes();
    final content = utf8.decode(bytes, allowMalformed: true);
    final parsed = parseMahasiswaFromString(content, idMatkul);

    return CsvImportResult(
      mahasiswa: parsed.mahasiswa,
      skippedRows: parsed.skippedRows,
      fileName: file.name,
    );
  }

  /// Mem-parsing string CSV berformat `NIM,Nama Lengkap` menjadi daftar [Mahasiswa].
  static CsvImportResult parseMahasiswaFromString(
    String rawContent,
    int idMatkul,
  ) {
    final sanitized = rawContent.startsWith('\uFEFF')
        ? rawContent.substring(1)
        : rawContent;

    if (sanitized.trim().isEmpty) {
      return const CsvImportResult(mahasiswa: []);
    }

    final decoder = Csv(
      autoDetect: true,
      skipEmptyLines: true,
    );
    final rows = decoder.decode(sanitized);

    final result = <Mahasiswa>[];
    final seenNims = <String>{};
    var skipped = 0;

    for (var i = 0; i < rows.length; i++) {
      final row = rows[i];
      if (row.length < 2) {
        skipped++;
        continue;
      }

      final nim = row[0].toString().trim();
      final nama = row[1].toString().trim();

      if (nim.isEmpty || nama.isEmpty) {
        skipped++;
        continue;
      }

      // Lewati baris header jika terdeteksi di baris pertama.
      if (i == 0 && _isHeaderRow(nim, nama)) {
        continue;
      }

      if (seenNims.contains(nim)) {
        skipped++;
        continue;
      }

      seenNims.add(nim);
      result.add(
        Mahasiswa(
          nim: nim,
          idMatkul: idMatkul,
          namaLengkap: nama,
        ),
      );
    }

    return CsvImportResult(
      mahasiswa: result,
      skippedRows: skipped,
    );
  }

  static bool _isHeaderRow(String col1, String col2) {
    final c1 = col1.toLowerCase();
    final c2 = col2.toLowerCase();
    return c1 == 'nim' || (c1.contains('nim') && c2.contains('nama'));
  }

  /// Menyusun string CSV dari daftar [RekapAbsensi] siap ekspor.
  static String encodeRekapToCsv({
    required MataKuliah mataKuliah,
    required List<RekapAbsensi> rekapList,
  }) {
    final rows = <List<dynamic>>[
      ['No', 'NIM', 'Nama Lengkap', 'Total Pertemuan', 'H', 'I', 'S', 'A', 'Persentase (%)'],
      for (var i = 0; i < rekapList.length; i++)
        [
          i + 1,
          rekapList[i].nim,
          rekapList[i].namaLengkap,
          rekapList[i].totalPertemuan,
          rekapList[i].hadir,
          rekapList[i].izin,
          rekapList[i].sakit,
          rekapList[i].alpa,
          rekapList[i].persentase.toStringAsFixed(1),
        ],
    ];

    return Csv().encode(rows);
  }

  /// Mengekspor rekap kehadiran ke file `.csv` di penyimpanan lokal perangkat.
  /// Mengembalikan [Uri] file yang tersimpan, atau `null` jika dibatalkan.
  static Future<Uri?> exportRekapCsv({
    required MataKuliah mataKuliah,
    required List<RekapAbsensi> rekapList,
  }) async {
    final csvString = encodeRekapToCsv(
      mataKuliah: mataKuliah,
      rekapList: rekapList,
    );

    // Tambahkan BOM UTF-8 agar karakter rapi saat dibuka di Excel.
    final bytes = Uint8List.fromList(utf8.encode('\uFEFF$csvString'));
    final timestamp = DateFormat('yyyyMMdd_HHmmss').format(DateTime.now());
    final safeKode = mataKuliah.kodeKelas
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final fileName = 'rekap_${safeKode}_$timestamp.csv';

    return FilePicker.saveFile(
      dialogTitle: 'Simpan Rekap Absensi (CSV)',
      fileName: fileName,
      bytes: bytes,
      mimeType: 'text/csv',
    );
  }
}
