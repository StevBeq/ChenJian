import 'package:material_ui/material_ui.dart';

import '../../state/app_controller.dart';
import '../widgets/chenjian_logo.dart';

Future<bool> showVaultUnlockDialog(
  BuildContext context,
  AppController controller,
) async {
  if (controller.isVaultUnlocked) return true;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: VaultGateView(
            controller: controller,
            compactDialogMode: true,
            onUnlocked: () => Navigator.of(ctx).pop(true),
          ),
        ),
      ),
    ),
  );
  return result ?? false;
}

class VaultGateView extends StatefulWidget {
  const VaultGateView({
    super.key,
    required this.controller,
    this.compactDialogMode = false,
    this.onUnlocked,
  });

  final AppController controller;
  final bool compactDialogMode;
  final VoidCallback? onUnlocked;

  @override
  State<VaultGateView> createState() => _VaultGateViewState();
}

class _VaultGateViewState extends State<VaultGateView> {
  final TextEditingController _pinCtrl = TextEditingController();
  final TextEditingController _confirmCtrl = TextEditingController();

  bool _obscure = true;
  bool _enableBio = true;
  bool _busy = false;
  String? _errorText;

  @override
  void dispose() {
    _pinCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitSetup() async {
    final pin = _pinCtrl.text.trim();
    final confirm = _confirmCtrl.text.trim();
    if (pin.length < 4) {
      setState(() => _errorText = 'Master PIN / Password minimal 4 karakter.');
      return;
    }
    if (pin != confirm) {
      setState(() => _errorText = 'Konfirmasi PIN / Password tidak sama.');
      return;
    }

    setState(() {
      _busy = true;
      _errorText = null;
    });
    await widget.controller.setupNewVault(
      masterSecret: pin,
      enableBiometric: _enableBio && widget.controller.canUseBiometrics,
    );
    if (!mounted) return;
    setState(() => _busy = false);
    widget.onUnlocked?.call();
  }

  Future<void> _submitUnlock() async {
    final pin = _pinCtrl.text.trim();
    if (pin.isEmpty) {
      setState(() => _errorText = 'Masukkan Master PIN / Password.');
      return;
    }
    setState(() {
      _busy = true;
      _errorText = null;
    });
    final ok = await widget.controller.unlockWithMasterSecret(pin);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!ok) _errorText = 'Master PIN / Password salah.';
    });
    if (ok) {
      _pinCtrl.clear();
      widget.onUnlocked?.call();
    }
  }

  Future<void> _tryBiometric() async {
    setState(() {
      _busy = true;
      _errorText = null;
    });
    final ok = await widget.controller.unlockWithBiometric();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      widget.onUnlocked?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = widget.controller;
    final isSetup = !c.isVaultInitialized;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (isSetup)
              const ChenJianLogo(size: 64, showWordmark: true)
            else
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.lock_outline_rounded,
                  color: theme.colorScheme.primary,
                  size: 24,
                ),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          isSetup ? 'Siapkan Ruang Akun Mandiri' : 'Ruang Akun Terkunci',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          isSetup
              ? 'Buat Master PIN atau Password utama. Seluruh akun, PIN bank, dan API/Secret Key dienkripsi AES-256-GCM secara lokal maupun saat sinkronisasi Google Drive.'
              : 'Tersimpan ${c.totalVaultCount} kredensial terenkripsi. Buka kunci untuk melihat atau menyalin data.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 22),

        TextField(
          controller: _pinCtrl,
          obscureText: _obscure,
          autofocus: true,
          onSubmitted: (_) => isSetup ? _submitSetup() : _submitUnlock(),
          decoration: InputDecoration(
            labelText: 'Master PIN / Password',
            prefixIcon: const Icon(Icons.key_rounded, size: 19),
            suffixIcon: IconButton(
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 19,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
        ),

        if (isSetup) ...<Widget>[
          const SizedBox(height: 12),
          TextField(
            controller: _confirmCtrl,
            obscureText: _obscure,
            onSubmitted: (_) => _submitSetup(),
            decoration: const InputDecoration(
              labelText: 'Ulangi Master PIN / Password',
              prefixIcon: Icon(Icons.verified_user_outlined, size: 19),
            ),
          ),
          if (c.canUseBiometrics) ...<Widget>[
            const SizedBox(height: 10),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Aktifkan Sidik Jari / Windows Hello',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              value: _enableBio,
              onChanged: (v) => setState(() => _enableBio = v),
            ),
          ],
        ],

        if (_errorText != null) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            _errorText!,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: theme.colorScheme.error,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],

        const SizedBox(height: 18),

        FilledButton(
          onPressed: _busy ? null : (isSetup ? _submitSetup : _submitUnlock),
          child: Text(
            _busy
                ? 'Memproses Enkripsi...'
                : (isSetup ? 'Aktifkan Ruang Akun' : 'Buka Ruang Akun'),
          ),
        ),

        if (!isSetup && c.biometricUnlockEnabled && c.canUseBiometrics) ...<Widget>[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _tryBiometric,
            icon: const Icon(Icons.fingerprint_rounded, size: 19),
            label: const Text('Buka dengan Biometrik / Windows Hello'),
          ),
        ],

        if (widget.compactDialogMode) ...<Widget>[
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
        ],
      ],
    );

    if (widget.compactDialogMode) return content;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            padding: const EdgeInsets.all(26),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.colorScheme.outline),
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}
