import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crypto_service.dart';
import '../../core/platform_security.dart';
import '../../state/app_controller.dart';
import '../theme/chenjian_theme.dart';
import '../vault/vault_gate_view.dart';

class SettingsWorkspace extends StatefulWidget {
  const SettingsWorkspace({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsWorkspace> createState() => _SettingsWorkspaceState();
}

class _SettingsWorkspaceState extends State<SettingsWorkspace> {
  bool _busyAuth = false;

  Future<void> _handleConnectGoogle() async {
    setState(() => _busyAuth = true);
    try {
      final email = await widget.controller.connectGoogleDrive();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Terhubung ke Google Drive ($email) & tersinkronisasi.'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menghubungkan Google Drive: $e')),
      );
    } finally {
      if (mounted) setState(() => _busyAuth = false);
    }
  }

  Future<void> _handleSyncNow() async {
    try {
      await widget.controller.syncNow(silent: false);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sinkronisasi Google Drive selesai.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Sinkronisasi gagal: $e')),
      );
    }
  }

  Future<void> _handleExportBackup() async {
    try {
      final bytes = widget.controller.exportPortableBackupBytes();
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final savedUri = await FilePicker.saveFile(
        dialogTitle: 'Simpan Backup Terenkripsi ChenJian',
        fileName: 'chenjian_backup_$stamp.cjvault',
        bytes: bytes,
      );
      if (savedUri != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('File backup .cjvault berhasil disimpan.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengekspor backup: $e')),
        );
      }
    }
  }

  Future<void> _handleImportBackup() async {
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Pilih File Backup ChenJian (.cjvault / .json)',
        type: FileType.any,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final count = await widget.controller.importPortableBackupBytes(bytes);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Pemulihan selesai: $count entri baru/terbaru digabungkan.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('File backup tidak valid: $e')),
        );
      }
    }
  }

  Future<void> _showChangePinDialog() async {
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: const Text('Ubah Master PIN / Password'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: oldCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Master PIN / Password Saat Ini',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Master PIN / Password Baru',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'Ulangi PIN / Password Baru',
                  ),
                ),
                if (err != null) ...<Widget>[
                  const SizedBox(height: 10),
                  Text(
                    err!,
                    style: TextStyle(
                      color: Theme.of(ctx).colorScheme.error,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                if (newCtrl.text.trim().length < 4) {
                  setModal(() => err = 'Minimal 4 karakter.');
                  return;
                }
                if (newCtrl.text.trim() != confirmCtrl.text.trim()) {
                  setModal(() => err = 'Konfirmasi tidak cocok.');
                  return;
                }
                final ok = await widget.controller.changeMasterSecret(
                  currentSecret: oldCtrl.text.trim(),
                  newSecret: newCtrl.text.trim(),
                );
                if (!ok) {
                  setModal(() => err = 'Master PIN / Password lama salah.');
                  return;
                }
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                }
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Master PIN / Password berhasil diperbarui.'),
                    ),
                  );
                }
              },
              child: const Text('Perbarui'),
            ),
          ],
        ),
      ),
    );
  }

  void _showQuickPasswordGenerator() {
    int len = 24;
    bool sym = true;
    String generated = CryptoService.generatePassword(length: len, symbols: sym);

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: const Text('Generator Password & Secret Key'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    generated,
                    style: const TextStyle(
                      fontFamily: ChenJianTheme.monoFontFamily,
                      fontSize: 15.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Text('Panjang: $len'),
                    Expanded(
                      child: Slider(
                        min: 8,
                        max: 64,
                        divisions: 56,
                        value: len.toDouble(),
                        onChanged: (v) {
                          setModal(() {
                            len = v.round();
                            generated = CryptoService.generatePassword(
                              length: len,
                              symbols: sym,
                            );
                          });
                        },
                      ),
                    ),
                  ],
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Gunakan Simbol Khusus'),
                  value: sym,
                  onChanged: (v) {
                    setModal(() {
                      sym = v;
                      generated = CryptoService.generatePassword(
                        length: len,
                        symbols: sym,
                      );
                    });
                  },
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                setModal(() {
                  generated = CryptoService.generatePassword(
                    length: len,
                    symbols: sym,
                  );
                });
              },
              child: const Text('Acak Lagi'),
            ),
            FilledButton.icon(
              onPressed: () async {
                await PlatformSecurity.copySensitive(
                  generated,
                  label: 'Generated Secret',
                );
                if (ctx.mounted) Navigator.pop(ctx);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Teks disalin (otomatis bersih 30 detik).'),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text('Salin'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = widget.controller;
    final syncTimeStr = c.lastSyncedAtMs != null
        ? DateFormat('dd MMM yyyy, HH:mm:ss')
            .format(DateTime.fromMillisecondsSinceEpoch(c.lastSyncedAtMs!))
        : 'Belum pernah disinkronkan';

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 48),
              children: <Widget>[
                // Brand Identity Card
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.tertiary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        '陈笺',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'ChenJian — Setelan & Sinkronisasi',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                            ),
                          ),
                          Text(
                            'Menata catatan harian & kredensial mandiri (Android & Windows)',
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // 1. Google Drive E2EE Auto-Sync Section
                _SettingsCard(
                  title: 'Sinkronisasi Otomatis Google Drive (Zero-Knowledge E2EE)',
                  subtitle:
                      'Menyimpan paket terenkripsi di ruang tersembunyi appDataFolder Google Drive milikmu agar PC Windows dan HP Android selalu sinkron.',
                  children: <Widget>[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        c.isGoogleConnected
                            ? Icons.cloud_done_outlined
                            : Icons.cloud_off_outlined,
                        color: c.isGoogleConnected
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      title: Text(
                        c.isGoogleConnected
                            ? 'Terhubung: ${c.connectedGoogleEmail}'
                            : 'Belum terhubung ke Google Drive',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('Sinkron terakhir: $syncTimeStr'),
                      trailing: c.isGoogleConnected
                          ? OutlinedButton(
                              onPressed: c.disconnectGoogleDrive,
                              child: const Text('Putuskan'),
                            )
                          : FilledButton.icon(
                              onPressed: _busyAuth ? null : _handleConnectGoogle,
                              icon: const Icon(Icons.login_rounded, size: 17),
                              label: Text(
                                _busyAuth ? 'Menghubungkan...' : 'Hubungkan',
                              ),
                            ),
                    ),
                    if (c.isGoogleConnected) ...<Widget>[
                      const Divider(height: 16),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Sinkronisasi Otomatis saat Ada Perubahan',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Menggabungkan perubahan catatan & akun antar-perangkat via HLC tanpa saling menimpa.',
                        ),
                        value: c.autoSyncEnabled,
                        onChanged: c.setAutoSyncEnabled,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          FilledButton.icon(
                            onPressed: c.isSyncing ? null : _handleSyncNow,
                            icon: c.isSyncing
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.sync_rounded, size: 18),
                            label: Text(
                              c.isSyncing
                                  ? 'Menyinkronkan...'
                                  : 'Sinkronkan Sekarang',
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (c.lastSyncError != null) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        'Info sinkronisasi terakhir: ${c.lastSyncError}',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),

                const SizedBox(height: 16),

                // 2. Portable Backup File (.cjvault)
                _SettingsCard(
                  title: 'Cadangan File Mandiri (.cjvault)',
                  subtitle:
                      'Simpan seluruh catatan dan brankas akun terenkripsi ke 1 file lokal untuk arsip cadangan atau pindah perangkat manual.',
                  children: <Widget>[
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: <Widget>[
                        FilledButton.icon(
                          onPressed: _handleExportBackup,
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text('Ekspor File .cjvault'),
                        ),
                        OutlinedButton.icon(
                          onPressed: _handleImportBackup,
                          icon: const Icon(Icons.upload_file_rounded, size: 18),
                          label: const Text('Impor / Gabungkan .cjvault'),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // 3. Vault Security & Tools
                _SettingsCard(
                  title: 'Keamanan Ruang Akun & Alat Kriptografi',
                  children: <Widget>[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Kunci Otomatis Saat Aplikasi di Background',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: DropdownButton<int>(
                        value: c.autoLockSeconds,
                        underline: const SizedBox.shrink(),
                        items: const <DropdownMenuItem<int>>[
                          DropdownMenuItem<int>(
                            value: 0,
                            child: Text('Langsung'),
                          ),
                          DropdownMenuItem<int>(
                            value: 30,
                            child: Text('30 Detik'),
                          ),
                          DropdownMenuItem<int>(
                            value: 60,
                            child: Text('1 Menit'),
                          ),
                          DropdownMenuItem<int>(
                            value: 300,
                            child: Text('5 Menit'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) c.setAutoLockSeconds(v);
                        },
                      ),
                    ),
                    if (c.isVaultInitialized && c.canUseBiometrics)
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Buka Cepat dengan Sidik Jari / Windows Hello',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Memerlukan Ruang Akun dalam kondisi terbuka saat diaktifkan.',
                        ),
                        value: c.biometricUnlockEnabled,
                        onChanged: (val) async {
                          if (val && !c.isVaultUnlocked) {
                            final ok = await showVaultUnlockDialog(context, c);
                            if (!ok) return;
                          }
                          await c.setBiometricEnabled(val);
                        },
                      ),
                    const Divider(height: 18),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: <Widget>[
                        if (c.isVaultInitialized)
                          OutlinedButton.icon(
                            onPressed: _showChangePinDialog,
                            icon: const Icon(Icons.password_rounded, size: 18),
                            label: const Text('Ubah Master PIN / Password'),
                          ),
                        OutlinedButton.icon(
                          onPressed: _showQuickPasswordGenerator,
                          icon: const Icon(Icons.casino_outlined, size: 18),
                          label: const Text('Generator Password & Secret'),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // 4. Theme & Note Preferences
                _SettingsCard(
                  title: 'Tampilan & Preferensi Catatan',
                  children: <Widget>[
                    const Text(
                      'Tema Warna',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: const <ButtonSegment<ThemeMode>>[
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.system,
                          label: Text('Sistem'),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.light,
                          label: Text('Kertas Jian'),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.dark,
                          label: Text('Malam Tinta'),
                        ),
                      ],
                      selected: <ThemeMode>{c.themeMode},
                      onSelectionChanged: (s) => c.setThemeMode(s.first),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Pindahkan Item Checklist Selesai ke Bawah Otomatis',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      value: c.autoSortChecklist,
                      onChanged: c.setAutoSortChecklist,
                    ),
                    const Divider(height: 18),
                    const Text(
                      'Kelola Folder Catatan',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: c.folders.map((folder) {
                        return InputChip(
                          label: Text(folder),
                          onDeleted: folder == 'Umum'
                              ? null
                              : () => c.removeFolder(folder),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({
    required this.title,
    this.subtitle,
    required this.children,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          if (subtitle != null) ...<Widget>[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }
}
