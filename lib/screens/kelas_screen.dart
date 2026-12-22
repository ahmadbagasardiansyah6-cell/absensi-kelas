import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../empty_state_widget.dart';
import '../models/mata_kuliah_model.dart';
import '../providers/kelas_provider.dart';
import 'detail_kelas_screen.dart';

class KelasScreen extends StatefulWidget {
  const KelasScreen({super.key});

  @override
  State<KelasScreen> createState() => _KelasScreenState();
}

class _KelasScreenState extends State<KelasScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<KelasProvider>().loadKelas();
      }
    });
  }

  Future<void> _showKelasBottomSheet({MataKuliah? existing}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _KelasFormSheet(existing: existing),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Mata kuliah berhasil ditambahkan.'
                : 'Mata kuliah berhasil diperbarui.',
          ),
        ),
      );
    }
  }

  Future<void> _confirmDelete(MataKuliah kelas) async {
    final id = kelas.idMatkul;
    if (id == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Mata Kuliah?'),
        content: Text(
          'Hapus "${kelas.namaMatkul} (${kelas.kodeKelas})"? '
          'Seluruh data mahasiswa, pertemuan, dan absensi di kelas ini juga akan terhapus.',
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
      final ok = await context.read<KelasProvider>().deleteKelas(id);
      if (mounted && ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kelas "${kelas.namaMatkul}" dihapus.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Absen Kelas'),
        centerTitle: false,
      ),
      body: Consumer<KelasProvider>(
        builder: (context, provider, _) {
          if (provider.isLoadingKelas && provider.kelasList.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.errorMessage != null && provider.kelasList.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.error_outline,
              title: 'Gagal Membuka Database',
              description: provider.errorMessage!,
              action: FilledButton.icon(
                onPressed: provider.loadKelas,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            );
          }

          if (provider.kelasList.isEmpty) {
            return EmptyStateWidget(
              icon: Icons.class_outlined,
              title: 'Belum Ada Kelas',
              description:
                  'Tambahkan mata kuliah pertama Anda untuk mulai mencatat absensi mahasiswa secara offline.',
              action: FilledButton.icon(
                onPressed: () => _showKelasBottomSheet(),
                icon: const Icon(Icons.add),
                label: const Text('Tambah Kelas'),
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: provider.loadKelas,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              itemCount: provider.kelasList.length,
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final kelas = provider.kelasList[index];
                final mhsCount = provider.jumlahMahasiswa(kelas.idMatkul);
                final pertemuanCount = provider.jumlahPertemuan(kelas.idMatkul);

                return Card(
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => DetailKelasScreen(mataKuliah: kelas),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.primaryContainer,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  kelas.kodeKelas,
                                  style: textTheme.labelMedium?.copyWith(
                                    color: colorScheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  '${kelas.sks} SKS',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                tooltip: 'Edit kelas',
                                icon: const Icon(Icons.edit_outlined, size: 20),
                                visualDensity: VisualDensity.compact,
                                onPressed: () =>
                                    _showKelasBottomSheet(existing: kelas),
                              ),
                              IconButton(
                                tooltip: 'Hapus kelas',
                                icon: Icon(
                                  Icons.delete_outline,
                                  size: 20,
                                  color: colorScheme.error,
                                ),
                                visualDensity: VisualDensity.compact,
                                onPressed: () => _confirmDelete(kelas),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            kelas.namaMatkul,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Semester ${kelas.semester}',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 16,
                            runSpacing: 6,
                            children: [
                              _MetaInfo(
                                icon: Icons.people_outline,
                                label: '$mhsCount Mahasiswa',
                              ),
                              _MetaInfo(
                                icon: Icons.event_note_outlined,
                                label: '$pertemuanCount Pertemuan',
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showKelasBottomSheet(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Kelas'),
      ),
    );
  }
}

class _MetaInfo extends StatelessWidget {
  const _MetaInfo({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w500,
              ),
        ),
      ],
    );
  }
}

class _KelasFormSheet extends StatefulWidget {
  const _KelasFormSheet({this.existing});

  final MataKuliah? existing;

  @override
  State<_KelasFormSheet> createState() => _KelasFormSheetState();
}

class _KelasFormSheetState extends State<_KelasFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _kodeController;
  late final TextEditingController _namaController;
  late final TextEditingController _sksController;
  late final TextEditingController _semesterController;
  bool _isSaving = false;
  String? _formError;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _kodeController =
        TextEditingController(text: widget.existing?.kodeKelas ?? '');
    _namaController =
        TextEditingController(text: widget.existing?.namaMatkul ?? '');
    _sksController = TextEditingController(
      text: widget.existing != null ? widget.existing!.sks.toString() : '',
    );
    _semesterController =
        TextEditingController(text: widget.existing?.semester ?? '');
  }

  @override
  void dispose() {
    _kodeController.dispose();
    _namaController.dispose();
    _sksController.dispose();
    _semesterController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSaving = true;
      _formError = null;
    });
    final provider = context.read<KelasProvider>();
    final data = MataKuliah(
      idMatkul: widget.existing?.idMatkul,
      kodeKelas: _kodeController.text.trim(),
      namaMatkul: _namaController.text.trim(),
      sks: int.parse(_sksController.text.trim()),
      semester: _semesterController.text.trim(),
    );

    final ok = _isEdit
        ? await provider.updateKelas(data)
        : await provider.addKelas(data);

    if (!mounted) return;
    setState(() => _isSaving = false);

    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _formError = provider.errorMessage ?? 'Gagal menyimpan data kelas.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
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
                    color: Theme.of(context).colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _isEdit ? 'Edit Mata Kuliah' : 'Tambah Mata Kuliah',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _namaController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Mata Kuliah',
                  hintText: 'Contoh: Pemrograman Mobile',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama mata kuliah wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _kodeController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Kode Kelas',
                        hintText: 'Contoh: TI-5A',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Kode kelas wajib diisi';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _sksController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'SKS',
                        hintText: '3',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        final parsed = int.tryParse(value?.trim() ?? '');
                        if (parsed == null || parsed <= 0 || parsed > 10) {
                          return '1–10';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _semesterController,
                decoration: const InputDecoration(
                  labelText: 'Semester',
                  hintText: 'Contoh: Ganjil 2026/2027 atau 5',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Semester wajib diisi';
                  }
                  return null;
                },
              ),
              if (_formError != null) ...[
                const SizedBox(height: 12),
                Text(
                  _formError!,
                  style: textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.error,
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
                    : Text(_isEdit ? 'Simpan Perubahan' : 'Simpan Kelas'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
