import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../database/database_helper.dart';
import '../empty_state_widget.dart';
import '../models/mata_kuliah_model.dart';
import '../models/rekap_absensi_model.dart';
import '../providers/kelas_provider.dart';
import '../utils/csv_helper.dart';
import '../utils/pdf_helper.dart';

class RekapScreen extends StatefulWidget {
  const RekapScreen({super.key});

  @override
  State<RekapScreen> createState() => _RekapScreenState();
}

class _RekapScreenState extends State<RekapScreen> {
  static const Color _colorHadir = Color(0xFF16A34A);
  static const Color _colorIzin = Color(0xFF2563EB);
  static const Color _colorSakit = Color(0xFFCA8A04);
  static const Color _colorAlpa = Color(0xFFDC2626);

  int? _selectedMatkulId;
  List<RekapAbsensi> _rekapList = [];
  bool _isLoadingRekap = false;
  bool _isExporting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final kelasList = context.read<KelasProvider>().kelasList;
      if (kelasList.isNotEmpty) {
        final firstId = kelasList.first.idMatkul;
        if (firstId != null) {
          _selectMatkul(firstId);
        }
      }
    });
  }

  Future<void> _selectMatkul(int idMatkul) async {
    setState(() {
      _selectedMatkulId = idMatkul;
      _isLoadingRekap = true;
      _errorMessage = null;
    });

    try {
      final rows = await DatabaseHelper.instance.getRekapByMatkul(idMatkul);
      if (!mounted) return;
      setState(() {
        _rekapList = rows.map(RekapAbsensi.fromMap).toList();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat rekap kehadiran: $e';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoadingRekap = false);
      }
    }
  }

  MataKuliah? _getSelectedMataKuliah(List<MataKuliah> kelasList) {
    if (_selectedMatkulId == null) return null;
    for (final kelas in kelasList) {
      if (kelas.idMatkul == _selectedMatkulId) return kelas;
    }
    return null;
  }

  Future<void> _exportPdf(MataKuliah kelas) async {
    if (_rekapList.isEmpty || _isExporting) return;
    setState(() => _isExporting = true);
    try {
      await PdfHelper.printOrPreviewRekap(
        mataKuliah: kelas,
        rekapList: _rekapList,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengekspor PDF: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<void> _exportCsv(MataKuliah kelas) async {
    if (_rekapList.isEmpty || _isExporting) return;
    setState(() => _isExporting = true);
    try {
      final savedUri = await CsvHelper.exportRekapCsv(
        mataKuliah: kelas,
        rekapList: _rekapList,
      );
      if (!mounted || savedUri == null) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rekap CSV berhasil disimpan.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Gagal mengekspor CSV: $e'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Rekap Kehadiran'),
        actions: [
          if (_selectedMatkulId != null)
            IconButton(
              tooltip: 'Muat ulang rekap',
              icon: const Icon(Icons.refresh),
              onPressed: () => _selectMatkul(_selectedMatkulId!),
            ),
        ],
      ),
      body: Consumer<KelasProvider>(
        builder: (context, provider, _) {
          final kelasList = provider.kelasList;
          if (kelasList.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.bar_chart_outlined,
              title: 'Belum Ada Kelas',
              description:
                  'Tambahkan mata kuliah dan isi absensi terlebih dahulu untuk melihat rekap kehadiran otomatis.',
            );
          }

          final selectedKelas = _getSelectedMataKuliah(kelasList);
          final totalPertemuan =
              _rekapList.isEmpty ? 0 : _rekapList.first.totalPertemuan;
          final lowAttendanceCount =
              _rekapList.where((r) => r.isBelowThreshold).length;

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<int>(
                      initialValue: selectedKelas?.idMatkul,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Pilih Mata Kuliah',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                      items: kelasList
                          .where((k) => k.idMatkul != null)
                          .map(
                            (k) => DropdownMenuItem<int>(
                              value: k.idMatkul!,
                              child: Text(
                                '${k.kodeKelas} — ${k.namaMatkul}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) _selectMatkul(value);
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: selectedKelas == null ||
                                    _rekapList.isEmpty ||
                                    _isExporting
                                ? null
                                : () => _exportCsv(selectedKelas),
                            icon: const Icon(Icons.table_view_outlined, size: 18),
                            label: const Text('Export CSV'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: selectedKelas == null ||
                                    _rekapList.isEmpty ||
                                    _isExporting
                                ? null
                                : () => _exportPdf(selectedKelas),
                            icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                            label: const Text('Export PDF'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (selectedKelas != null && !_isLoadingRekap && _rekapList.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLow,
                    border: Border(
                      top: BorderSide(
                        color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                      ),
                      bottom: BorderSide(
                        color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    children: [
                      Text(
                        'Pertemuan: $totalPertemuan',
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Mahasiswa: ${_rekapList.length}',
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '< 75%: $lowAttendanceCount Mhs',
                        style: textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: lowAttendanceCount > 0
                              ? _colorAlpa
                              : _colorHadir,
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: _buildBody(
                  selectedKelas: selectedKelas,
                  colorScheme: colorScheme,
                  textTheme: textTheme,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBody({
    required MataKuliah? selectedKelas,
    required ColorScheme colorScheme,
    required TextTheme textTheme,
  }) {
    if (selectedKelas == null) {
      return const EmptyStateWidget(
        icon: Icons.touch_app_outlined,
        title: 'Pilih Mata Kuliah',
        description:
            'Pilih mata kuliah pada dropdown di atas untuk menampilkan rekap kehadiran otomatis.',
      );
    }

    if (_isLoadingRekap) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return EmptyStateWidget(
        icon: Icons.error_outline,
        title: 'Gagal Memuat Rekap',
        description: _errorMessage!,
        action: FilledButton.icon(
          onPressed: () {
            final id = selectedKelas.idMatkul;
            if (id != null) _selectMatkul(id);
          },
          icon: const Icon(Icons.refresh),
          label: const Text('Coba Lagi'),
        ),
      );
    }

    if (_rekapList.isEmpty) {
      return const EmptyStateWidget(
        icon: Icons.groups_outlined,
        title: 'Belum Ada Mahasiswa',
        description:
            'Tambahkan mahasiswa ke mata kuliah ini agar rekap kehadiran dapat dihitung.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: _rekapList.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = _rekapList[index];
        final isLow = item.isBelowThreshold;
        final accentColor = item.totalPertemuan == 0
            ? colorScheme.onSurfaceVariant
            : (isLow ? _colorAlpa : _colorHadir);

        return Card(
          elevation: 0,
          margin: EdgeInsets.zero,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: isLow
                  ? _colorAlpa.withValues(alpha: 0.65)
                  : colorScheme.outlineVariant.withValues(alpha: 0.6),
              width: isLow ? 1.4 : 1,
            ),
          ),
          color: isLow
              ? _colorAlpa.withValues(alpha: 0.05)
              : null,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.namaLengkap,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${item.nim} • Total ${item.totalPertemuan} pertemuan',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isLow) ...[
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 14,
                              color: accentColor,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            '${item.persentase.toStringAsFixed(1)}%',
                            style: TextStyle(
                              color: accentColor,
                              fontWeight: FontWeight.w800,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: (item.persentase / 100.0).clamp(0.0, 1.0),
                    minHeight: 6,
                    color: accentColor,
                    backgroundColor:
                        colorScheme.surfaceContainerHighest.withValues(alpha: 0.7),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _CountPill(label: 'H', value: item.hadir, color: _colorHadir),
                    const SizedBox(width: 8),
                    _CountPill(label: 'I', value: item.izin, color: _colorIzin),
                    const SizedBox(width: 8),
                    _CountPill(label: 'S', value: item.sakit, color: _colorSakit),
                    const SizedBox(width: 8),
                    _CountPill(label: 'A', value: item.alpa, color: _colorAlpa),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        alignment: Alignment.center,
        child: Text(
          '$label: $value',
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}
