import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/crypto_service.dart';
import '../../core/platform_security.dart';
import '../../state/app_controller.dart';
import '../theme/chenjian_theme.dart';
import '../vault/vault_gate_view.dart';
import '../widgets/chenjian_logo.dart';

class SettingsWorkspace extends StatefulWidget {
  const SettingsWorkspace({super.key, required this.controller});

  final AppController controller;

  @override
  State<SettingsWorkspace> createState() => _SettingsWorkspaceState();
}

class _SettingsWorkspaceState extends State<SettingsWorkspace> {
  bool _busyAuth = false;
  late String _quickPassword;

  @override
  void initState() {
    super.initState();
    _quickPassword = CryptoService.generatePassword(length: 20, symbols: true);
  }

  Future<void> _handleConnectGoogle() async {
    setState(() => _busyAuth = true);
    try {
      final email = await widget.controller.connectGoogleDrive();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${widget.controller.s.connectedLabel}: $email')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$e')),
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
        SnackBar(content: Text(widget.controller.s.syncActive)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    }
  }

  Future<void> _handleExportBackup() async {
    try {
      final bytes = widget.controller.exportPortableBackupBytes();
      final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
      final savedUri = await FilePicker.saveFile(
        dialogTitle: widget.controller.s.exportBackup,
        fileName: 'chenjian_backup_$stamp.cjvault',
        bytes: bytes,
      );
      if (savedUri != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(widget.controller.s.backupExported)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _handleImportBackup() async {
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: widget.controller.s.importBackup,
        type: FileType.any,
      );
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      final count = await widget.controller.importPortableBackupBytes(bytes);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.controller.s.backupImported(count))),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }

  Future<void> _showChangePinDialog() async {
    final s = widget.controller.s;
    final oldCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();
    String? err;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: Text(s.changeMasterPin),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                TextField(
                  controller: oldCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: s.isEn ? 'Current Master PIN' : 'Master PIN Lama',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: newCtrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: s.isEn ? 'New Master PIN' : 'Master PIN Baru',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: confirmCtrl,
                  obscureText: true,
                  decoration: InputDecoration(labelText: s.confirmPinLabel),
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
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () async {
                if (newCtrl.text.trim().length < 4) {
                  setModal(() => err = s.pinTooShort);
                  return;
                }
                if (newCtrl.text.trim() != confirmCtrl.text.trim()) {
                  setModal(() => err = s.pinMismatch);
                  return;
                }
                final ok = await widget.controller.changeMasterSecret(
                  currentSecret: oldCtrl.text.trim(),
                  newSecret: newCtrl.text.trim(),
                );
                if (!ok) {
                  setModal(() => err = s.pinWrong);
                  return;
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(s.save),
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
    final s = c.s;
    final syncTimeStr = c.lastSyncedAtMs != null
        ? DateFormat('dd MMM yyyy, HH:mm')
            .format(DateTime.fromMillisecondsSinceEpoch(c.lastSyncedAtMs!))
        : s.neverSynced;

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 48),
              children: <Widget>[
                // Minimal Header (no tagline fluff)
                Row(
                  children: <Widget>[
                    const ChenJianLogo(size: 46, showWordmark: true),
                    const SizedBox(width: 14),
                    Text(
                      s.settingsTitle,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                // 1. Appearance & Language
                _SettingsCard(
                  title: s.appearanceSection,
                  children: <Widget>[
                    Text(
                      s.languageLabel,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const <ButtonSegment<String>>[
                        ButtonSegment<String>(
                          value: 'id',
                          label: Text('Indonesia'),
                        ),
                        ButtonSegment<String>(
                          value: 'en',
                          label: Text('English'),
                        ),
                      ],
                      selected: <String>{c.localeCode},
                      onSelectionChanged: (sel) => c.setLocaleCode(sel.first),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      s.themeLabel,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<ThemeMode>(
                      showSelectedIcon: false,
                      segments: <ButtonSegment<ThemeMode>>[
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.system,
                          label: Text(s.themeSystem),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.light,
                          label: Text(s.themeLight),
                        ),
                        ButtonSegment<ThemeMode>(
                          value: ThemeMode.dark,
                          label: Text(s.themeDark),
                        ),
                      ],
                      selected: <ThemeMode>{c.themeMode},
                      onSelectionChanged: (sel) => c.setThemeMode(sel.first),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        s.autoSortChecklistLabel,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      value: c.autoSortChecklist,
                      onChanged: c.setAutoSortChecklist,
                    ),
                    if (c.folders.isNotEmpty) ...<Widget>[
                      const Divider(height: 18),
                      Text(
                        s.manageFoldersLabel,
                        style: const TextStyle(fontWeight: FontWeight.w600),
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
                  ],
                ),

                const SizedBox(height: 14),

                // 2. Google Drive E2EE Auto-Sync
                _SettingsCard(
                  title: s.syncSection,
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
                            ? c.connectedGoogleEmail!
                            : s.notConnectedLabel,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('${s.lastSyncLabel}: $syncTimeStr'),
                      trailing: c.isGoogleConnected
                          ? OutlinedButton(
                              onPressed: c.disconnectGoogleDrive,
                              child: Text(s.disconnectBtn),
                            )
                          : FilledButton(
                              onPressed: _busyAuth ? null : _handleConnectGoogle,
                              child: Text(
                                _busyAuth ? s.connectingBtn : s.connectBtn,
                              ),
                            ),
                    ),
                    if (c.isGoogleConnected) ...<Widget>[
                      const Divider(height: 12),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          s.autoSyncLabel,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        value: c.autoSyncEnabled,
                        onChanged: c.setAutoSyncEnabled,
                      ),
                      const SizedBox(height: 6),
                      FilledButton.icon(
                        onPressed: c.isSyncing ? null : _handleSyncNow,
                        icon: c.isSyncing
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.sync_rounded, size: 18),
                        label: Text(c.isSyncing ? s.syncSyncing : s.syncNowBtn),
                      ),
                    ],
                    if (c.lastSyncError != null) ...<Widget>[
                      const SizedBox(height: 8),
                      Text(
                        c.lastSyncError!,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                ),

                const SizedBox(height: 14),

                // 3. Portable Backup File (.cjvault)
                _SettingsCard(
                  title: s.backupSection,
                  children: <Widget>[
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: <Widget>[
                        FilledButton.icon(
                          onPressed: _handleExportBackup,
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: Text(s.exportBackup),
                        ),
                        OutlinedButton.icon(
                          onPressed: _handleImportBackup,
                          icon: const Icon(Icons.upload_file_rounded, size: 18),
                          label: Text(s.importBackup),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // 4. Security & Instant 1-Row Password Generator
                _SettingsCard(
                  title: s.securitySection,
                  children: <Widget>[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        s.autoLockLabel,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: DropdownButton<int>(
                        value: c.autoLockSeconds,
                        underline: const SizedBox.shrink(),
                        items: <DropdownMenuItem<int>>[
                          DropdownMenuItem<int>(
                            value: 0,
                            child: Text(s.immediate),
                          ),
                          DropdownMenuItem<int>(
                            value: 30,
                            child: Text(s.secondsLabel(30)),
                          ),
                          DropdownMenuItem<int>(
                            value: 60,
                            child: Text(s.minutesLabel(1)),
                          ),
                          DropdownMenuItem<int>(
                            value: 300,
                            child: Text(s.minutesLabel(5)),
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
                        title: Text(
                          s.enableBiometric,
                          style: const TextStyle(fontWeight: FontWeight.w600),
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
                    if (c.isVaultInitialized) ...<Widget>[
                      const SizedBox(height: 6),
                      OutlinedButton.icon(
                        onPressed: _showChangePinDialog,
                        icon: const Icon(Icons.password_rounded, size: 18),
                        label: Text(s.changeMasterPin),
                      ),
                    ],
                    const Divider(height: 20),
                    Text(
                      s.quickPasswordGen,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: theme.colorScheme.outline),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: SelectableText(
                              _quickPassword,
                              style: const TextStyle(
                                fontFamily: ChenJianTheme.monoFontFamily,
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            onPressed: () {
                              setState(() {
                                _quickPassword = CryptoService.generatePassword(
                                  length: 20,
                                  symbols: true,
                                );
                              });
                            },
                          ),
                          IconButton(
                            visualDensity: VisualDensity.compact,
                            icon: Icon(
                              Icons.copy_rounded,
                              size: 18,
                              color: theme.colorScheme.primary,
                            ),
                            onPressed: () async {
                              final messenger = ScaffoldMessenger.of(context);
                              await PlatformSecurity.copySensitive(
                                _quickPassword,
                                label: 'Password',
                              );
                              if (mounted) {
                                messenger.showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      s.copiedSecretToast('Password'),
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                        ],
                      ),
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
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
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
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }
}
