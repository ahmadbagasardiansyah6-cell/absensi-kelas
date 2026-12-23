import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../empty_state_widget.dart';
import '../models/mahasiswa_model.dart';
import '../models/mata_kuliah_model.dart';
import '../models/pertemuan_model.dart';
import '../providers/kelas_provider.dart';
import '../utils/csv_helper.dart';
import 'absensi_screen.dart';

class DetailKelasScreen extends StatefulWidget {
  const DetailKelasScreen({
    super.key,
    required this.mataKuliah,
  });

  final MataKuliah mataKuliah;

  @override
  State<DetailKelasScreen> createState() => _DetailKelasScreenState();
}

class _DetailKelasScreenState extends State<DetailKelasScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final idMatkul = widget.mataKuliah.idMatkul;
      if (mounted && idMatkul != null) {
        context.read<KelasProvider>().loadDetailKelas(idMatkul);
      }
    });
  }

  Future<void> _showMahasiswaBottomSheet({Mahasiswa? existing}) async {
    final idMatkul = widget.mataKuliah.idMatkul;
    if (idMatkul == null) return;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _MahasiswaFormSheet(
        idMatkul: idMatkul,
        existing: existing,
      ),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Mahasiswa berhasil ditambahkan.'
                : 'Data mahasiswa berhasil diperbarui.',
          ),
        ),
      );
    }
  }

  Future<void> _importCsv() async {
    final idMatkul = widget.mataKuliah.idMatkul;
    if (idMatkul == null) return;

    try {
      final result = await CsvHelper.pickAndParseMahasiswa(idMatkul);
      if (result.canceled || !mounted) return;

      if (result.mahasiswa.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tidak ada data valid ditemukan. Gunakan format: NIM,Nama Lengkap',
            ),
          ),
        );
        return;
      }

      final inserted = await context
          .read<KelasProvider>()
          .importMahasiswaBatch(idMatkul, result.mahasiswa);

      if (!mounted) return;

      final duplicates = result.mahasiswa.length - inserted;
      final extraInfo = <String>[];
      if (duplicates > 0) extraInfo.add('$duplicates duplikat');
      if (result.skippedRows > 0) extraInfo.add('${result.skippedRows} dilewati');

      final suffix = extraInfo.isEmpty ? '' : ' (${extraInfo.join(', ')})';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Berhasil mengimpor $inserted mahasiswa$suffix.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membaca file CSV: $e')),
      );
    }
  }

  Future<void> _confirmDeleteMahasiswa(Mahasiswa mahasiswa) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Mahasiswa?'),
        content: Text(
          'Hapus "${mahasiswa.namaLengkap} (${mahasiswa.nim})" dari kelas ini? '
          'Riwayat absensi mahasiswa ini pada kelas ini juga akan terhapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final ok = await context.read<KelasProvider>().deleteMahasiswa(
            nim: mahasiswa.nim,
            idMatkul: mahasiswa.idMatkul,
          );
      if (mounted && ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${mahasiswa.namaLengkap} dihapus.')),
        );
      }
    }
  }

  Future<void> _showCreatePertemuanSheet() async {
    final idMatkul = widget.mataKuliah.idMatkul;
    if (idMatkul == null) return;

    final provider = context.read<KelasProvider>();
    final nextKe = provider.pertemuanList.isEmpty
        ? 1
        : (provider.pertemuanList
                .map((p) => p.pertemuanKe)
                .reduce((a, b) => a > b ? a : b) +
            1);

    final created = await showModalBottomSheet<Pertemuan>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _PertemuanFormSheet(
        idMatkul: idMatkul,
        nextPertemuanKe: nextKe,
      ),
    );

    if (created != null && mounted) {
      await _openAbsensiScreen(created);
    }
  }

  Future<void> _openAbsensiScreen(Pertemuan pertemuan) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => AbsensiScreen(
          mataKuliah: widget.mataKuliah,
          pertemuan: pertemuan,
        ),
      ),
    );
    final idMatkul = widget.mataKuliah.idMatkul;
    if (mounted && idMatkul != null) {
      context.read<KelasProvider>().loadPertemuan(idMatkul);
    }
  }

  Future<void> _confirmDeletePertemuan(Pertemuan pertemuan) async {
    final idPertemuan = pertemuan.idPertemuan;
    if (idPertemuan == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Hapus Pertemuan ${pertemuan.pertemuanKe}?'),
        content: const Text(
          'Seluruh catatan absensi pada pertemuan ini juga akan terhapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(dialogContext).colorScheme.error,
              foregroundColor: Theme.of(dialogContext).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final ok = await context.read<KelasProvider>().deletePertemuan(
            idPertemuan,
            pertemuan.idMatkul,
          );
      if (mounted && ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Pertemuan ${pertemuan.pertemuanKe} dihapus.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final kelas = widget.mataKuliah;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                kelas.namaMatkul,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                '${kelas.kodeKelas} • ${kelas.sks} SKS • Smt ${kelas.semester}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
          bottom: const TabBar(
            tabs: [
              Tab(
                icon: Icon(Icons.people_outline),
                text: 'Mahasiswa',
              ),
              Tab(
                icon: Icon(Icons.event_note_outlined),
                text: 'Pertemuan',
              ),
            ],
          ),
        ),
        body: Consumer<KelasProvider>(
          builder: (context, provider, _) {
            if (provider.isLoadingDetail &&
                provider.activeMatkulId == kelas.idMatkul) {
              return const Center(child: CircularProgressIndicator());
            }

            return TabBarView(
              children: [
                _MahasiswaTab(
                  mahasiswaList: provider.mahasiswaList,
                  onAddManual: () => _showMahasiswaBottomSheet(),
                  onImportCsv: _importCsv,
                  onEdit: (mhs) => _showMahasiswaBottomSheet(existing: mhs),
                  onDelete: _confirmDeleteMahasiswa,
                ),
                _PertemuanTab(
                  pertemuanList: provider.pertemuanList,
                  onAddPertemuan: _showCreatePertemuanSheet,
                  onOpenPertemuan: _openAbsensiScreen,
                  onDeletePertemuan: _confirmDeletePertemuan,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MahasiswaTab extends StatelessWidget {
  const _MahasiswaTab({
    required this.mahasiswaList,
    required this.onAddManual,
    required this.onImportCsv,
    required this.onEdit,
    required this.onDelete,
  });

  final List<Mahasiswa> mahasiswaList;
  final VoidCallback onAddManual;
  final VoidCallback onImportCsv;
  final ValueChanged<Mahasiswa> onEdit;
  final ValueChanged<Mahasiswa> onDelete;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${mahasiswaList.length} Mahasiswa',
                  style: textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: onImportCsv,
                icon: const Icon(Icons.upload_file_outlined, size: 18),
                label: const Text('Import CSV'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: onAddManual,
                icon: const Icon(Icons.person_add_outlined, size: 18),
                label: const Text('Tambah'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: mahasiswaList.isEmpty
              ? EmptyStateWidget(
                  icon: Icons.groups_outlined,
                  title: 'Belum Ada Mahasiswa',
                  description:
                      'Tambahkan mahasiswa secara manual atau impor file CSV dengan format:\nNIM,Nama Lengkap',
                  action: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: onImportCsv,
                        icon: const Icon(Icons.upload_file_outlined),
                        label: const Text('Import CSV'),
                      ),
                      FilledButton.icon(
                        onPressed: onAddManual,
                        icon: const Icon(Icons.person_add_outlined),
                        label: const Text('Input Manual'),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: mahasiswaList.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final mhs = mahasiswaList[index];
                    return Card(
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color:
                              colorScheme.outlineVariant.withValues(alpha: 0.6),
                        ),
                      ),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: colorScheme.primaryContainer,
                          foregroundColor: colorScheme.onPrimaryContainer,
                          child: Text(
                            '${index + 1}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        title: Text(
                          mhs.namaLengkap,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(mhs.nim),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Edit mahasiswa',
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              onPressed: () => onEdit(mhs),
                            ),
                            IconButton(
                              tooltip: 'Hapus mahasiswa',
                              icon: Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: colorScheme.error,
                              ),
                              onPressed: () => onDelete(mhs),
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
  }
}

class _PertemuanTab extends StatelessWidget {
  const _PertemuanTab({
    required this.pertemuanList,
    required this.onAddPertemuan,
    required this.onOpenPertemuan,
    required this.onDeletePertemuan,
  });

  final List<Pertemuan> pertemuanList;
  final VoidCallback onAddPertemuan;
  final ValueChanged<Pertemuan> onOpenPertemuan;
  final ValueChanged<Pertemuan> onDeletePertemuan;

  String _formatTanggal(String raw) {
    final parsed = DateTime.tryParse(raw);
    if (parsed == null) return raw;
    return DateFormat('dd MMM yyyy').format(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${pertemuanList.length} Pertemuan',
                  style: textTheme.titleSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: onAddPertemuan,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Pertemuan Baru'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: pertemuanList.isEmpty
              ? EmptyStateWidget(
                  icon: Icons.event_available_outlined,
                  title: 'Belum Ada Sesi Pertemuan',
                  description:
                      'Buat sesi pertemuan baru untuk mulai mencatat kehadiran mahasiswa dengan status default Hadir (H).',
                  action: FilledButton.icon(
                    onPressed: onAddPertemuan,
                    icon: const Icon(Icons.add),
                    label: const Text('Buat Pertemuan Baru'),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: pertemuanList.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final pertemuan = pertemuanList[index];
                    return Card(
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color:
                              colorScheme.outlineVariant.withValues(alpha: 0.6),
                        ),
                      ),
                      child: ListTile(
                        onTap: () => onOpenPertemuan(pertemuan),
                        leading: CircleAvatar(
                          backgroundColor: colorScheme.secondaryContainer,
                          foregroundColor: colorScheme.onSecondaryContainer,
                          child: Text(
                            '${pertemuan.pertemuanKe}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        title: Text(
                          'Pertemuan ${pertemuan.pertemuanKe}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          [
                            _formatTanggal(pertemuan.tanggal),
                            if (pertemuan.materi != null &&
                                pertemuan.materi!.isNotEmpty)
                              pertemuan.materi!,
                          ].join(' • '),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Hapus pertemuan',
                              icon: Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: colorScheme.error,
                              ),
                              onPressed: () => onDeletePertemuan(pertemuan),
                            ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _PertemuanFormSheet extends StatefulWidget {
  const _PertemuanFormSheet({
    required this.idMatkul,
    required this.nextPertemuanKe,
  });

  final int idMatkul;
  final int nextPertemuanKe;

  @override
  State<_PertemuanFormSheet> createState() => _PertemuanFormSheetState();
}

class _PertemuanFormSheetState extends State<_PertemuanFormSheet> {
  final _materiController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  bool _isSaving = false;
  String? _formError;

  @override
  void dispose() {
    _materiController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _submit() async {
    setState(() {
      _isSaving = true;
      _formError = null;
    });

    final provider = context.read<KelasProvider>();
    final tanggalIso = DateFormat('yyyy-MM-dd').format(_selectedDate);
    final materi = _materiController.text.trim();

    final created = await provider.createPertemuan(
      idMatkul: widget.idMatkul,
      tanggal: tanggalIso,
      materi: materi.isEmpty ? null : materi,
    );

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (created != null) {
      Navigator.pop(context, created);
    } else {
      setState(() {
        _formError =
            provider.errorMessage ?? 'Gagal membuat sesi pertemuan baru.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final formattedDate = DateFormat('dd MMM yyyy').format(_selectedDate);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Pertemuan Ke-${widget.nextPertemuanKe}',
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Seluruh mahasiswa otomatis diset Hadir (H) saat sesi dibuat.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(8),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Tanggal Pertemuan',
                  border: OutlineInputBorder(),
                  suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                ),
                child: Text(formattedDate),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _materiController,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Catatan Materi (Opsional)',
                hintText: 'Contoh: Pengenalan SQLite & CRUD',
                border: OutlineInputBorder(),
              ),
            ),
            if (_formError != null) ...[
              const SizedBox(height: 12),
              Text(
                _formError!,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _isSaving ? null : _submit,
              icon: _isSaving
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.how_to_reg_outlined),
              label: const Text('Buat & Mulai Absensi'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MahasiswaFormSheet extends StatefulWidget {
  const _MahasiswaFormSheet({
    required this.idMatkul,
    this.existing,
  });

  final int idMatkul;
  final Mahasiswa? existing;

  @override
  State<_MahasiswaFormSheet> createState() => _MahasiswaFormSheetState();
}

class _MahasiswaFormSheetState extends State<_MahasiswaFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nimController;
  late final TextEditingController _namaController;
  bool _isSaving = false;
  String? _formError;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _nimController = TextEditingController(text: widget.existing?.nim ?? '');
    _namaController =
        TextEditingController(text: widget.existing?.namaLengkap ?? '');
  }

  @override
  void dispose() {
    _nimController.dispose();
    _namaController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSaving = true;
      _formError = null;
    });

    final provider = context.read<KelasProvider>();
    final mahasiswa = Mahasiswa(
      nim: _nimController.text.trim(),
      idMatkul: widget.idMatkul,
      namaLengkap: _namaController.text.trim(),
    );

    final error = _isEdit
        ? await provider.updateMahasiswa(
            mahasiswa,
            oldNim: widget.existing!.nim,
          )
        : await provider.addMahasiswa(mahasiswa);

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (error == null) {
      Navigator.pop(context, true);
    } else {
      setState(() => _formError = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _isEdit ? 'Edit Mahasiswa' : 'Tambah Mahasiswa',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _nimController,
                keyboardType: TextInputType.text,
                decoration: const InputDecoration(
                  labelText: 'NIM',
                  hintText: 'Contoh: 701240001',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'NIM wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _namaController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap',
                  hintText: 'Contoh: Ahmad Bagas Ardiansyah',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama lengkap wajib diisi';
                  }
                  return null;
                },
              ),
              if (_formError != null) ...[
                const SizedBox(height: 12),
                Text(
                  _formError!,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.error,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _isSaving ? null : _submit,
                child: _isSaving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isEdit ? 'Simpan Perubahan' : 'Simpan Mahasiswa'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
