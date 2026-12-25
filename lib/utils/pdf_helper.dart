import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/mata_kuliah_model.dart';
import '../models/rekap_absensi_model.dart';

class PdfHelper {
  PdfHelper._();

  /// Membuat dokumen PDF rekap kehadiran siap cetak (100% offline dengan font bawaan PDF).
  static Future<Uint8List> buildRekapPdfBytes({
    required MataKuliah mataKuliah,
    required List<RekapAbsensi> rekapList,
  }) async {
    final doc = pw.Document();
    final totalPertemuan =
        rekapList.isEmpty ? 0 : rekapList.first.totalPertemuan;
    final jumlahKurang75 = rekapList.where((r) => r.isBelowThreshold).length;
    final tanggalCetak = DateFormat('dd MMM yyyy, HH:mm').format(DateTime.now());

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (_) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'REKAPITULASI KEHADIRAN MAHASISWA',
              style: pw.TextStyle(
                fontSize: 15,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Mata Kuliah : ${mataKuliah.namaMatkul}',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                    pw.Text(
                      'Kode Kelas  : ${mataKuliah.kodeKelas} (${mataKuliah.sks} SKS)',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                    pw.Text(
                      'Semester    : ${mataKuliah.semester}',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Total Pertemuan: $totalPertemuan',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                    pw.Text(
                      'Jumlah Mahasiswa: ${rekapList.length}',
                      style: const pw.TextStyle(fontSize: 10),
                    ),
                    pw.Text(
                      'Dicetak: $tanggalCetak',
                      style: const pw.TextStyle(
                        fontSize: 9,
                        color: PdfColors.grey700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 8),
            pw.Divider(thickness: 1, color: PdfColors.grey500),
            pw.SizedBox(height: 8),
          ],
        ),
        footer: (context) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'Aplikasi Absen Kelas (Offline)',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
            pw.Text(
              'Halaman ${context.pageNumber} dari ${context.pagesCount}',
              style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600),
            ),
          ],
        ),
        build: (_) => [
          pw.Table(
            border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.6),
            columnWidths: const {
              0: pw.FixedColumnWidth(28),
              1: pw.FixedColumnWidth(82),
              2: pw.FlexColumnWidth(3),
              3: pw.FixedColumnWidth(32),
              4: pw.FixedColumnWidth(32),
              5: pw.FixedColumnWidth(32),
              6: pw.FixedColumnWidth(32),
              7: pw.FixedColumnWidth(58),
            },
            children: [
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.indigo50),
                children: [
                  _headerCell('No'),
                  _headerCell('NIM'),
                  _headerCell('Nama Lengkap', align: pw.TextAlign.left),
                  _headerCell('H'),
                  _headerCell('I'),
                  _headerCell('S'),
                  _headerCell('A'),
                  _headerCell('Persen'),
                ],
              ),
              for (var i = 0; i < rekapList.length; i++)
                _buildDataRow(i + 1, rekapList[i]),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Text(
            'Catatan: Persentase kehadiran dihitung dari (H / Total Pertemuan) x 100%. '
            'Mahasiswa dengan kehadiran < 75% ditandai warna merah ($jumlahKurang75 mahasiswa).',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _headerCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.center,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
      ),
    );
  }

  static pw.TableRow _buildDataRow(int no, RekapAbsensi item) {
    final isLow = item.isBelowThreshold;
    final pctColor = isLow ? PdfColors.red700 : PdfColors.black;

    return pw.TableRow(
      decoration: isLow
          ? const pw.BoxDecoration(color: PdfColors.red50)
          : null,
      children: [
        _dataCell('$no', align: pw.TextAlign.center),
        _dataCell(item.nim, align: pw.TextAlign.center),
        _dataCell(item.namaLengkap, align: pw.TextAlign.left),
        _dataCell('${item.hadir}', align: pw.TextAlign.center),
        _dataCell('${item.izin}', align: pw.TextAlign.center),
        _dataCell('${item.sakit}', align: pw.TextAlign.center),
        _dataCell('${item.alpa}', align: pw.TextAlign.center),
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: pw.Text(
            '${item.persentase.toStringAsFixed(1)}%',
            textAlign: pw.TextAlign.center,
            style: pw.TextStyle(
              fontSize: 9,
              fontWeight: isLow ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: pctColor,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _dataCell(
    String text, {
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      child: pw.Text(
        text,
        textAlign: align,
        style: const pw.TextStyle(fontSize: 9),
      ),
    );
  }

  /// Menampilkan pratinjau cetak / simpan PDF menggunakan package `printing`.
  static Future<void> printOrPreviewRekap({
    required MataKuliah mataKuliah,
    required List<RekapAbsensi> rekapList,
  }) async {
    final safeKode = mataKuliah.kodeKelas
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final bytes = await buildRekapPdfBytes(
      mataKuliah: mataKuliah,
      rekapList: rekapList,
    );

    await Printing.layoutPdf(
      name: 'Rekap_Absensi_$safeKode.pdf',
      onLayout: (_) async => bytes,
    );
  }
}
