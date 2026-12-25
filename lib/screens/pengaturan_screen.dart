import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/kelas_provider.dart';
import '../utils/backup_helper.dart';

class PengaturanScreen extends StatefulWidget {
  const PengaturanScreen({super.key});

  @override
  State<PengaturanScreen> createState() => _PengaturanScreenState();
}

class _PengaturanScreenState extends State<PengaturanScreen> {
  DatabaseFileInfo? _dbInfo;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _loadDbInfo();
  }

  Future<void> _loadDbInfo() async {
    try {
      final info = await BackupHelper.getDatabaseInfo();
      if (mounted) {
        setState(() => _dbInfo = info);
      }
    } catch (_) {
      // Abaikan jika platform tidak mendukung akses file langsung.
    }
  }

  Future<void> _handleBackup() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);

    final result = await BackupHelper.backupDatabase();
    if (!mounted) return;
    setState(() => _isBusy = false);

    if (result.canceled) return;
    await _loadDbInfo();
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message ?? 'Backup selesai.'),
        backgroundColor: result.success
            ? null
            : Theme.of(context).colorScheme.error,
      ),
    );
  }

  Future<void> _handleRestore() async {
    if (_isBusy) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Restore Database?'),
        content: const Text(
          'Data mata kuliah, mahasiswa, pertemuan, dan absensi saat ini akan '
          'digantikan seluruhnya oleh file backup (.db) yang Anda pilih.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Pilih File .db'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    setState(() => _isBusy = true);

    final result = await BackupHelper.restoreDatabase();
    if (!mounted) return;
    setState(() => _isBusy = false);

    if (result.canceled) return;

    if (result.success) {
      await context.read<KelasProvider>().loadKelas();
      await _loadDbInfo();
    }

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message ?? 'Restore selesai.'),
        backgroundColor: result.success
            ? null
            : Theme.of(context).colorScheme.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Database & Backup Lokal',
            style: textTheme.titleSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: colorScheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.storage_outlined,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'SQLite Lokal (absen_kelas.db)',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Ukuran: ${_dbInfo?.formattedSize ?? 'Memuat...'}',
                              style: textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_dbInfo != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _dbInfo!.path,
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: _isBusy ? null : _handleBackup,
                    icon: _isBusy
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.backup_outlined),
                    label: const Text('Backup Database (.db)'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: _isBusy ? null : _handleRestore,
                    icon: const Icon(Icons.restore_outlined),
                    label: const Text('Restore Database (.db)'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Tentang Aplikasi',
            style: textTheme.titleSmall?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: colorScheme.outlineVariant.withValues(alpha: 0.7),
              ),
            ),
            child: const Column(
              children: [
                ListTile(
                  leading: Icon(Icons.school_outlined),
                  title: Text('absen_kelas'),
                  subtitle: Text('Versi 1.0.0 • 100% Offline (Flutter + SQLite)'),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.wifi_off_outlined),
                  title: Text('Mode Offline Penuh'),
                  subtitle: Text(
                    'Seluruh data tersimpan lokal di perangkat tanpa internet atau server eksternal.',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
