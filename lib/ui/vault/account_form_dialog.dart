import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/brand_catalog.dart';
import '../../core/crypto_service.dart';
import '../../core/hlc.dart';
import '../../models/account_model.dart';
import '../../state/app_controller.dart';
import '../theme/chenjian_theme.dart';
import '../widgets/brand_avatar.dart';

Future<AccountItem?> showAccountFormDialog(
  BuildContext context, {
  required AppController controller,
  AccountItem? existing,
  AccountKind initialKind = AccountKind.general,
}) {
  return showDialog<AccountItem>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => Dialog.fullscreen(
      child: _AccountFormScreen(
        controller: controller,
        existing: existing,
        initialKind: existing?.kind ?? initialKind,
      ),
    ),
  );
}

class _AccountFormScreen extends StatefulWidget {
  const _AccountFormScreen({
    required this.controller,
    this.existing,
    required this.initialKind,
  });

  final AppController controller;
  final AccountItem? existing;
  final AccountKind initialKind;

  @override
  State<_AccountFormScreen> createState() => _AccountFormScreenState();
}

class _AccountFormScreenState extends State<_AccountFormScreen> {
  late AccountKind _kind;
  late AccountCategory _category;
  late String _brandKey;
  String? _customLogoBase64;
  bool _manualBrandChosen = false;
  bool _isFavorite = false;

  late TextEditingController _serviceCtrl;
  late TextEditingController _labelCtrl;
  late TextEditingController _usernameCtrl;
  late TextEditingController _emailCtrl;
  late TextEditingController _phoneCtrl;
  late TextEditingController _passwordCtrl;
  late TextEditingController _pinCtrl;
  late TextEditingController _urlCtrl;

  // Finance
  late TextEditingController _accountNumCtrl;
  late TextEditingController _cardExpCtrl;

  // API & Secret Key
  late TextEditingController _apiKeyCtrl;
  late TextEditingController _secretKeyCtrl;
  late TextEditingController _projectCtrl;
  String _environment = 'Production';
  int? _expiresAtMs;

  // SSO Relation, TOTP, Recovery & Notes
  String? _linkedAccountId;
  String _loginMethod = 'Password Sendiri';
  late TextEditingController _totpCtrl;
  late TextEditingController _recoveryCtrl;
  late TextEditingController _notesCtrl;
  late List<CustomFieldEntry> _customFields;

  bool _showPassword = false;
  bool _showPin = false;
  bool _showSecretKey = false;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _kind = widget.initialKind;
    _category = e?.category ??
        (_kind == AccountKind.apiKey
            ? AccountCategory.developer
            : (_kind == AccountKind.finance
                ? AccountCategory.finance
                : AccountCategory.other));
    _brandKey = e?.brandKey ?? 'custom';
    _customLogoBase64 = e?.customLogoBase64;
    _manualBrandChosen = e != null;
    _isFavorite = e?.isFavorite ?? false;

    _serviceCtrl = TextEditingController(text: e?.serviceName ?? '');
    _labelCtrl = TextEditingController(text: e?.accountLabel ?? '');
    _usernameCtrl = TextEditingController(text: e?.username ?? '');
    _emailCtrl = TextEditingController(text: e?.email ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _passwordCtrl = TextEditingController(text: e?.password ?? '');
    _pinCtrl = TextEditingController(text: e?.pin ?? '');
    _urlCtrl = TextEditingController(text: e?.url ?? '');

    _accountNumCtrl = TextEditingController(text: e?.accountNumber ?? '');
    _cardExpCtrl = TextEditingController(text: e?.cardExpiry ?? '');

    _apiKeyCtrl = TextEditingController(text: e?.apiKey ?? '');
    _secretKeyCtrl = TextEditingController(text: e?.secretKey ?? '');
    _projectCtrl = TextEditingController(text: e?.projectName ?? '');
    _environment = e?.environment ?? 'Production';
    _expiresAtMs = e?.expiresAtMs;

    _linkedAccountId = e?.linkedAccountId;
    _loginMethod = e?.loginMethod ?? 'Password Sendiri';
    _totpCtrl = TextEditingController(text: e?.totpSecret ?? '');
    _recoveryCtrl = TextEditingController(
      text: e?.recoveryCodes.map((c) => c.code).join('\n') ?? '',
    );
    _notesCtrl = TextEditingController(text: e?.notes ?? '');
    _customFields = List<CustomFieldEntry>.from(
      e?.customFields ?? const <CustomFieldEntry>[],
    );
  }

  @override
  void dispose() {
    _serviceCtrl.dispose();
    _labelCtrl.dispose();
    _usernameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _pinCtrl.dispose();
    _urlCtrl.dispose();
    _accountNumCtrl.dispose();
    _cardExpCtrl.dispose();
    _apiKeyCtrl.dispose();
    _secretKeyCtrl.dispose();
    _projectCtrl.dispose();
    _totpCtrl.dispose();
    _recoveryCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _onServiceOrUrlChanged() {
    if (_manualBrandChosen) {
      setState(() {});
      return;
    }
    final detected = BrandCatalog.detect(_serviceCtrl.text, _urlCtrl.text);
    setState(() {
      if (detected != null) {
        _brandKey = detected.key;
        _category = detected.defaultCategory;
        if (widget.existing == null &&
            detected.defaultKind != AccountKind.general) {
          _kind = detected.defaultKind;
        }
      } else {
        _brandKey = 'custom';
      }
    });
  }

  Future<void> _pickCustomLogo() async {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Pilih Gambar Logo Akun',
      type: FileType.image,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (bytes.length > 512 * 1024) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pilih ikon berukuran di bawah 500 KB agar sinkronisasi ringan.'),
          ),
        );
      }
      return;
    }
    setState(() {
      _customLogoBase64 = base64Encode(bytes);
      _manualBrandChosen = true;
    });
  }

  void _openBrandCatalogPicker() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          maxChildSize: 0.9,
          builder: (_, scrollCtrl) {
            return Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        'Pilih Logo Brand Resmi',
                        style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _pickCustomLogo();
                        },
                        icon: const Icon(Icons.upload_file_rounded, size: 18),
                        label: const Text('Upload Gambar'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: GridView.builder(
                      controller: scrollCtrl,
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 110,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.95,
                          ),
                      itemCount: BrandCatalog.all.length,
                      itemBuilder: (_, i) {
                        final b = BrandCatalog.all[i];
                        return InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () {
                            setState(() {
                              _brandKey = b.key;
                              _customLogoBase64 = null;
                              _manualBrandChosen = true;
                              if (_serviceCtrl.text.trim().isEmpty) {
                                _serviceCtrl.text = b.name;
                              }
                              _category = b.defaultCategory;
                            });
                            Navigator.pop(ctx);
                          },
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: Theme.of(ctx).colorScheme.outline,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                BrandAvatar(
                                  serviceName: b.name,
                                  brandKey: b.key,
                                  size: 36,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  b.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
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
              ),
            );
          },
        );
      },
    );
  }

  void _openPasswordGenerator(TextEditingController targetCtrl) {
    int len = 20;
    bool symbols = true;
    String generated = CryptoService.generatePassword(length: len, symbols: symbols);

    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: const Text('Generator Password & Secret'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(ctx).colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: SelectableText(
                    generated,
                    style: const TextStyle(
                      fontFamily: ChenJianTheme.monoFontFamily,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Text('Panjang: $len'),
                    Expanded(
                      child: Slider(
                        min: 8,
                        max: 48,
                        divisions: 40,
                        value: len.toDouble(),
                        onChanged: (v) {
                          setModal(() {
                            len = v.round();
                            generated = CryptoService.generatePassword(
                              length: len,
                              symbols: symbols,
                            );
                          });
                        },
                      ),
                    ),
                  ],
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sertakan Simbol (!@#\$%)'),
                  value: symbols,
                  onChanged: (v) {
                    setModal(() {
                      symbols = v;
                      generated = CryptoService.generatePassword(
                        length: len,
                        symbols: symbols,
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
                    symbols: symbols,
                  );
                });
              },
              child: const Text('Acak Ulang'),
            ),
            FilledButton(
              onPressed: () {
                setState(() => targetCtrl.text = generated);
                Navigator.pop(ctx);
              },
              child: const Text('Gunakan'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    final service = _serviceCtrl.text.trim();
    if (service.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nama Layanan / Platform wajib diisi.')),
      );
      return;
    }

    // Preserve `used` status for existing recovery codes
    final existingUsedMap = <String, bool>{
      if (widget.existing != null)
        for (final r in widget.existing!.recoveryCodes) r.code: r.used,
    };
    final parsedCodes = _recoveryCtrl.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .map(
          (code) => RecoveryCodeEntry(
            code: code,
            used: existingUsedMap[code] ?? false,
          ),
        )
        .toList();

    final now = DateTime.now().millisecondsSinceEpoch;
    final item = AccountItem(
      id: widget.existing?.id ?? IdGenerator.newId(),
      serviceName: service,
      brandKey: _brandKey,
      customLogoBase64: _customLogoBase64,
      accountLabel: _labelCtrl.text.trim(),
      kind: _kind,
      category: _category,
      username: _usernameCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      password: _passwordCtrl.text,
      pin: _pinCtrl.text.trim(),
      url: _urlCtrl.text.trim(),
      accountNumber: _accountNumCtrl.text.trim(),
      cardExpiry: _cardExpCtrl.text.trim(),
      apiKey: _apiKeyCtrl.text.trim(),
      secretKey: _secretKeyCtrl.text.trim(),
      environment: _environment,
      projectName: _projectCtrl.text.trim(),
      expiresAtMs: _expiresAtMs,
      linkedAccountId: _linkedAccountId,
      loginMethod: _loginMethod,
      totpSecret: _totpCtrl.text.trim(),
      recoveryCodes: parsedCodes,
      customFields: _customFields
          .where((f) => f.label.trim().isNotEmpty || f.value.trim().isNotEmpty)
          .toList(),
      notes: _notesCtrl.text.trim(),
      isFavorite: _isFavorite,
      createdAtMs: widget.existing?.createdAtMs ?? now,
      updatedAtMs: now,
      hlc: widget.existing?.hlc ?? '',
    );

    final saved = await widget.controller.saveAccount(item);
    if (mounted) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final otherAccounts = widget.controller.allUnlockedAccounts
        .where((a) => a.id != widget.existing?.id)
        .toList();

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.existing == null ? 'Tambah Entri Akun' : 'Edit Entri Akun',
        ),
        actions: <Widget>[
          IconButton(
            tooltip: 'Tandai Favorit',
            icon: Icon(
              _isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
              color: _isFavorite ? const Color(0xFFD99B26) : null,
            ),
            onPressed: () => setState(() => _isFavorite = !_isFavorite),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: FilledButton(
              onPressed: _save,
              child: const Text('Simpan'),
            ),
          ),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 48),
            children: <Widget>[
              // 1. Preset Kind Selector
              SegmentedButton<AccountKind>(
                showSelectedIcon: false,
                segments: AccountKind.values
                    .map(
                      (k) => ButtonSegment<AccountKind>(
                        value: k,
                        label: Text(k.label),
                      ),
                    )
                    .toList(),
                selected: <AccountKind>{_kind},
                onSelectionChanged: (s) {
                  setState(() {
                    _kind = s.first;
                    if (_kind == AccountKind.apiKey) {
                      _category = AccountCategory.developer;
                    } else if (_kind == AccountKind.finance) {
                      _category = AccountCategory.finance;
                    }
                  });
                },
              ),

              const SizedBox(height: 20),

              // 2. Brand Logo Header + Service Name
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outline),
                ),
                child: Row(
                  children: <Widget>[
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: _openBrandCatalogPicker,
                      child: Column(
                        children: <Widget>[
                          BrandAvatar(
                            serviceName: _serviceCtrl.text.isEmpty
                                ? 'Brand'
                                : _serviceCtrl.text,
                            brandKey: _brandKey,
                            customLogoBase64: _customLogoBase64,
                            size: 54,
                          ),
                          const SizedBox(height: 5),
                          Text(
                            'Ubah Logo',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        children: <Widget>[
                          TextField(
                            controller: _serviceCtrl,
                            onChanged: (_) => _onServiceOrUrlChanged(),
                            decoration: InputDecoration(
                              labelText: _kind == AccountKind.apiKey
                                  ? 'Provider / Layanan (misal OpenAI, AWS, GitHub)'
                                  : 'Nama Layanan / Akun (misal Google, Facebook, BCA)',
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: TextField(
                                  controller: _labelCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Label / Alias (misal Utama, Kerja)',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonFormField<AccountCategory>(
                                  initialValue: _category,
                                  decoration: const InputDecoration(
                                    labelText: 'Kategori',
                                  ),
                                  items: AccountCategory.values
                                      .map(
                                        (c) => DropdownMenuItem<AccountCategory>(
                                          value: c,
                                          child: Text(c.label),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (v) {
                                    if (v != null) setState(() => _category = v);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // 3. Mode-Specific Fields
              if (_kind == AccountKind.apiKey) ..._buildApiKeyFields(theme),
              if (_kind == AccountKind.finance) ..._buildFinanceFields(theme),
              if (_kind == AccountKind.general) ..._buildGeneralFields(theme),

              const SizedBox(height: 20),

              // 4. SSO / Linked Account Relation
              _SectionTitle(title: 'Metode Masuk & Relasi Akun'),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _loginMethod,
                      decoration: const InputDecoration(
                        labelText: 'Metode Login',
                      ),
                      items: const <String>[
                        'Password Sendiri',
                        'Login via Google',
                        'Login via Facebook',
                        'Login via Apple',
                        'Login via GitHub',
                        'Nomor HP / OTP',
                        'API Token',
                      ]
                          .map(
                            (m) => DropdownMenuItem<String>(
                              value: m,
                              child: Text(m),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _loginMethod = v);
                      },
                    ),
                  ),
                  if (otherAccounts.isNotEmpty) ...<Widget>[
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        initialValue: otherAccounts.any((a) => a.id == _linkedAccountId)
                            ? _linkedAccountId
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Terhubung ke Akun Induk',
                        ),
                        items: <DropdownMenuItem<String?>>[
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Tidak ditautkan'),
                          ),
                          ...otherAccounts.map(
                            (a) => DropdownMenuItem<String?>(
                              value: a.id,
                              child: Text(
                                '${a.displayTitle} (${a.primaryIdentifier})',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) => setState(() => _linkedAccountId = v),
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 20),

              // 5. 2FA TOTP & Recovery Codes
              _SectionTitle(title: '2FA Authenticator (TOTP) & Recovery Codes'),
              const SizedBox(height: 8),
              TextField(
                controller: _totpCtrl,
                style: const TextStyle(fontFamily: ChenJianTheme.monoFontFamily),
                decoration: const InputDecoration(
                  labelText: 'Secret Key 2FA (Base32 atau otpauth://...)',
                  hintText: 'Contoh: JBSWY3DPEHPK3PXP',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _recoveryCtrl,
                maxLines: 4,
                minLines: 2,
                style: const TextStyle(
                  fontFamily: ChenJianTheme.monoFontFamily,
                  fontSize: 13.5,
                ),
                decoration: const InputDecoration(
                  labelText: 'Backup / Recovery Codes (1 kode per baris)',
                  hintText: 'xxxx-xxxx\nyyyy-yyyy',
                ),
              ),

              const SizedBox(height: 20),

              // 6. Custom Fields
              Row(
                children: <Widget>[
                  const Expanded(
                    child: _SectionTitle(title: 'Kolom Tambahan (Custom Fields)'),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _customFields.add(
                          CustomFieldEntry(
                            id: IdGenerator.newId(),
                            label: '',
                            value: '',
                          ),
                        );
                      });
                    },
                    icon: const Icon(Icons.add_rounded, size: 17),
                    label: const Text('Tambah Kolom'),
                  ),
                ],
              ),
              ..._customFields.asMap().entries.map((entry) {
                final i = entry.key;
                final f = entry.value;
                return Padding(
                  key: ValueKey<String>(f.id),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          initialValue: f.label,
                          decoration: const InputDecoration(
                            labelText: 'Nama Kolom',
                          ),
                          onChanged: (v) =>
                              _customFields[i] = _customFields[i].copyWith(label: v),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 3,
                        child: TextFormField(
                          initialValue: f.value,
                          obscureText: f.isHidden,
                          decoration: const InputDecoration(labelText: 'Isi'),
                          onChanged: (v) =>
                              _customFields[i] = _customFields[i].copyWith(value: v),
                        ),
                      ),
                      IconButton(
                        tooltip: f.isHidden ? 'Tampilkan Teks' : 'Jadikan Rahasia',
                        icon: Icon(
                          f.isHidden
                              ? Icons.lock_rounded
                              : Icons.lock_open_rounded,
                          size: 18,
                        ),
                        onPressed: () {
                          setState(() {
                            _customFields[i] =
                                _customFields[i].copyWith(isHidden: !f.isHidden);
                          });
                        },
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline_rounded, size: 18),
                        onPressed: () {
                          setState(() => _customFields.removeAt(i));
                        },
                      ),
                    ],
                  ),
                );
              }),

              const SizedBox(height: 16),

              // 7. Notes
              const _SectionTitle(title: 'Catatan Khusus Akun'),
              const SizedBox(height: 8),
              TextField(
                controller: _notesCtrl,
                maxLines: 4,
                minLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Pertanyaan keamanan, cabang bank, atau info pemulihan...',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildGeneralFields(ThemeData theme) {
    return <Widget>[
      const _SectionTitle(title: 'Kredensial Login'),
      const SizedBox(height: 8),
      Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: _usernameCtrl,
              decoration: const InputDecoration(labelText: 'Username / ID'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Nomor HP Terdaftar'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _urlCtrl,
              onChanged: (_) => _onServiceOrUrlChanged(),
              decoration: const InputDecoration(labelText: 'Website / URL'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      _buildPasswordInput(),
      const SizedBox(height: 10),
      _buildPinInput(label: 'PIN Keamanan (Opsional)'),
    ];
  }

  List<Widget> _buildFinanceFields(ThemeData theme) {
    return <Widget>[
      const _SectionTitle(title: 'Data Rekening / E-Wallet & PIN Transaksi'),
      const SizedBox(height: 8),
      Row(
        children: <Widget>[
          Expanded(
            flex: 2,
            child: TextField(
              controller: _accountNumCtrl,
              style: const TextStyle(fontFamily: ChenJianTheme.monoFontFamily),
              decoration: const InputDecoration(
                labelText: 'Nomor Rekening / Kartu / No. E-Wallet',
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _cardExpCtrl,
              decoration: const InputDecoration(
                labelText: 'Masa Berlaku (MM/YY)',
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: _usernameCtrl,
              decoration: const InputDecoration(labelText: 'User ID / Nama Nasabah'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _phoneCtrl,
              decoration: const InputDecoration(labelText: 'No. HP M-Banking'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      _buildPasswordInput(label: 'Password Login Aplikasi'),
      const SizedBox(height: 10),
      _buildPinInput(label: 'PIN Transaksi / M-PIN (6 Digit)'),
    ];
  }

  List<Widget> _buildApiKeyFields(ThemeData theme) {
    final expLabel = _expiresAtMs == null
        ? 'Tidak ada batas waktu'
        : DateFormat('dd MMM yyyy')
            .format(DateTime.fromMillisecondsSinceEpoch(_expiresAtMs!));

    return <Widget>[
      const _SectionTitle(title: 'Kredensial Developer — API Key & Secret Key'),
      const SizedBox(height: 8),
      Row(
        children: <Widget>[
          Expanded(
            flex: 2,
            child: TextField(
              controller: _projectCtrl,
              decoration: const InputDecoration(
                labelText: 'Nama Project / Aplikasi',
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: _environment,
              decoration: const InputDecoration(labelText: 'Environment'),
              items: const <String>['Production', 'Staging', 'Development']
                  .map((e) => DropdownMenuItem<String>(value: e, child: Text(e)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _environment = v);
              },
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _apiKeyCtrl,
        style: const TextStyle(fontFamily: ChenJianTheme.monoFontFamily),
        decoration: const InputDecoration(
          labelText: 'API Key / Public Key / Client ID',
        ),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _secretKeyCtrl,
        obscureText: !_showSecretKey,
        style: const TextStyle(fontFamily: ChenJianTheme.monoFontFamily),
        decoration: InputDecoration(
          labelText: 'Secret Key / Private Token',
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              IconButton(
                tooltip: 'Generate Token Acak',
                icon: const Icon(Icons.casino_outlined, size: 19),
                onPressed: () => _openPasswordGenerator(_secretKeyCtrl),
              ),
              IconButton(
                icon: Icon(
                  _showSecretKey
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 19,
                ),
                onPressed: () =>
                    setState(() => _showSecretKey = !_showSecretKey),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: _urlCtrl,
              onChanged: (_) => _onServiceOrUrlChanged(),
              decoration: const InputDecoration(
                labelText: 'Base URL / Endpoint / Console URL',
              ),
            ),
          ),
          const SizedBox(width: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final now = DateTime.now();
              final picked = await showDatePicker(
                context: context,
                initialDate: _expiresAtMs != null
                    ? DateTime.fromMillisecondsSinceEpoch(_expiresAtMs!)
                    : now.add(const Duration(days: 90)),
                firstDate: now.subtract(const Duration(days: 365)),
                lastDate: now.add(const Duration(days: 3650)),
              );
              if (picked != null) {
                setState(() => _expiresAtMs = picked.millisecondsSinceEpoch);
              }
            },
            icon: const Icon(Icons.event_outlined, size: 17),
            label: Text('Exp: $expLabel'),
          ),
          if (_expiresAtMs != null)
            IconButton(
              tooltip: 'Hapus tanggal expired',
              icon: const Icon(Icons.clear_rounded, size: 17),
              onPressed: () => setState(() => _expiresAtMs = null),
            ),
        ],
      ),
    ];
  }

  Widget _buildPasswordInput({String label = 'Password'}) {
    return TextField(
      controller: _passwordCtrl,
      obscureText: !_showPassword,
      style: const TextStyle(fontFamily: ChenJianTheme.monoFontFamily),
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            IconButton(
              tooltip: 'Buat Password Kuat',
              icon: const Icon(Icons.casino_outlined, size: 19),
              onPressed: () => _openPasswordGenerator(_passwordCtrl),
            ),
            IconButton(
              icon: Icon(
                _showPassword
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 19,
              ),
              onPressed: () => setState(() => _showPassword = !_showPassword),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPinInput({required String label}) {
    return TextField(
      controller: _pinCtrl,
      obscureText: !_showPin,
      keyboardType: TextInputType.number,
      style: const TextStyle(fontFamily: ChenJianTheme.monoFontFamily),
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: IconButton(
          icon: Icon(
            _showPin
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined,
            size: 19,
          ),
          onPressed: () => setState(() => _showPin = !_showPin),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
  }
}
