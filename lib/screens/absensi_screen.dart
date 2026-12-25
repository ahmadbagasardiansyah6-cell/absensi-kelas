import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../empty_state_widget.dart';
import '../models/detail_absensi_model.dart';
import '../models/mata_kuliah_model.dart';
import '../models/pertemuan_model.dart';
import '../providers/absensi_provider.dart';

class AbsensiScreen extends StatefulWidget {
  const AbsensiScreen({
    super.key,
    required this.mataKuliah,
    required this.pertemuan,
  });

  final MataKuliah mataKuliah;
  final Pertemuan pertemuan;

  @override
  State<AbsensiScreen> createState() => _AbsensiScreenState();
}

class _AbsensiScreenState extends State<AbsensiScreen> {
  static const Color _colorHadir = Color(0xFF16A34A); // Hijau
  static const Color _colorIzin = Color(0xFF2563EB); // Biru
  static const Color _colorSakit = Color(0xFFCA8A04); // Kuning
  static const Color _colorAlpa = Color(0xFFDC2626); // Merah

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AbsensiProvider>().loadAbsensi(widget.pertemuan);
      }
    });
  }

  String _formatTanggal(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    return DateFormat('dd MMM yyyy').format(parsed);
  }

  Future<void> _onTapStatus(AbsensiItem item, String status) async {
    final provider = context.read<AbsensiProvider>();
    final ok = await provider.updateStatus(nim: item.nim, newStatus: status);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'Gagal menyimpan status.'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  Future<void> _showKeteranganDialog(AbsensiItem item) async {
    final result = await showDialog<String?>(
      context: context,
      builder: (_) => _KeteranganDialog(item: item),
    );

    if (result == null || !mounted) return;
    final provider = context.read<AbsensiProvider>();
    final ok = await provider.updateKeterangan(
      nim: item.nim,
      keterangan: result,
    );
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(provider.errorMessage ?? 'Gagal menyimpan keterangan.'),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final pertemuan = widget.pertemuan;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Pertemuan ${pertemuan.pertemuanKe} • ${widget.mataKuliah.kodeKelas}',
              overflow: TextOverflow.ellipsis,
            ),
            Text(
              [
                _formatTanggal(pertemuan.tanggal),
                if (pertemuan.materi != null && pertemuan.materi!.isNotEmpty)
                  pertemuan.materi!,
              ].join(' • '),
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: Consumer<AbsensiProvider>(
        builder: (context, provider, _) {
          if (provider.isLoading) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.errorMessage != null && provider.items.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.error_outline,
              title: 'Gagal Memuat Absensi',
              description: provider.errorMessage!,
              action: FilledButton.icon(
                onPressed: () => provider.loadAbsensi(widget.pertemuan),
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            );
          }

          if (provider.items.isEmpty) {
            return const EmptyStateWidget(
              icon: Icons.groups_outlined,
              title: 'Belum Ada Mahasiswa di Kelas',
              description:
                  'Tambahkan mahasiswa di tab Mahasiswa terlebih dahulu agar dapat mengisi absensi pada pertemuan ini.',
            );
          }

          return Column(
            children: [
              // Strip ringkasan live H/I/S/A + indikator auto-save.
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  border: Border(
                    bottom: BorderSide(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.6),
                    ),
                  ),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _SummaryChip(
                          label: 'H',
                          count: provider.totalHadir,
                          color: _colorHadir,
                        ),
                        _SummaryChip(
                          label: 'I',
                          count: provider.totalIzin,
                          color: _colorIzin,
                        ),
                        _SummaryChip(
                          label: 'S',
                          count: provider.totalSakit,
                          color: _colorSakit,
                        ),
                        _SummaryChip(
                          label: 'A',
                          count: provider.totalAlpa,
                          color: _colorAlpa,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          provider.isSaving
                              ? Icons.sync
                              : Icons.check_circle_outline,
                          size: 14,
                          color: provider.isSaving
                              ? colorScheme.primary
                              : _colorHadir,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          provider.isSaving
                              ? 'Menyimpan...'
                              : provider.lastSavedAt == null
                                  ? 'Auto-save aktif — ketuk H/I/S/A untuk mengubah'
                                  : 'Tersimpan otomatis ke SQLite',
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: provider.items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = provider.items[index];
                    return Card(
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color:
                              colorScheme.outlineVariant.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                SizedBox(
                                  width: 24,
                                  child: Text(
                                    '${index + 1}.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: colorScheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.namaLengkap,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        item.nim,
                                        style: textTheme.bodySmall?.copyWith(
                                          color: colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: item.hasKeterangan
                                      ? 'Edit keterangan'
                                      : 'Tambah keterangan',
                                  visualDensity: VisualDensity.compact,
                                  icon: Icon(
                                    item.hasKeterangan
                                        ? Icons.sticky_note_2
                                        : Icons.note_add_outlined,
                                    size: 20,
                                    color: item.hasKeterangan
                                        ? colorScheme.primary
                                        : colorScheme.onSurfaceVariant,
                                  ),
                                  onPressed: () => _showKeteranganDialog(item),
                                ),
                              ],
                            ),
                            if (item.hasKeterangan) ...[
                              Padding(
                                padding:
                                    const EdgeInsets.only(left: 24, top: 2),
                                child: Text(
                                  'Catatan: ${item.keterangan!}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colorScheme.primary,
                                    fontStyle: FontStyle.italic,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: _StatusButton(
                                      label: 'H',
                                      tooltip: 'Hadir',
                                      color: _colorHadir,
                                      selected: item.status ==
                                          DetailAbsensi.statusHadir,
                                      onTap: () => _onTapStatus(
                                        item,
                                        DetailAbsensi.statusHadir,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: _StatusButton(
                                      label: 'I',
                                      tooltip: 'Izin',
                                      color: _colorIzin,
                                      selected: item.status ==
                                          DetailAbsensi.statusIzin,
                                      onTap: () => _onTapStatus(
                                        item,
                                        DetailAbsensi.statusIzin,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: _StatusButton(
                                      label: 'S',
                                      tooltip: 'Sakit',
                                      color: _colorSakit,
                                      selected: item.status ==
                                          DetailAbsensi.statusSakit,
                                      onTap: () => _onTapStatus(
                                        item,
                                        DetailAbsensi.statusSakit,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: _StatusButton(
                                      label: 'A',
                                      tooltip: 'Alpa',
                                      color: _colorAlpa,
                                      selected: item.status ==
                                          DetailAbsensi.statusAlpa,
                                      onTap: () => _onTapStatus(
                                        item,
                                        DetailAbsensi.statusAlpa,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _KeteranganDialog extends StatefulWidget {
  const _KeteranganDialog({required this.item});

  final AbsensiItem item;

  @override
  State<_KeteranganDialog> createState() => _KeteranganDialogState();
}

class _KeteranganDialogState extends State<_KeteranganDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.item.keterangan ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final colorScheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text(
        item.namaLengkap,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'NIM: ${item.nim} • Status: ${item.status}',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            autofocus: true,
            maxLines: 3,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Keterangan (Opsional)',
              hintText: 'Contoh: Surat dokter, izin lomba...',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        if (item.hasKeterangan)
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: Text(
              'Hapus Catatan',
              style: TextStyle(color: colorScheme.error),
            ),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _SummaryChip extends StatelessWidget {
  const _SummaryChip({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            '$count',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusButton extends StatelessWidget {
  const _StatusButton({
    required this.label,
    required this.tooltip,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String tooltip;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: selected ? color : color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected ? color : colorScheme.outlineVariant,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : color,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
