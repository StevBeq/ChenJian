import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_strings.dart';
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
    final s = widget.controller.s;
    final picked = await FilePicker.pickFile(
      dialogTitle: s.changeLogo,
      type: FileType.image,
    );
    if (picked == null) return;
    final bytes = await picked.readAsBytes();
    if (bytes.length > 512 * 1024) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(s.isEn ? 'Max image size 500 KB.' : 'Maksimal ukuran gambar 500 KB.'),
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
    final s = widget.controller.s;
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
                        s.pickLogoTitle,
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
                        label: Text(s.uploadImage),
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

  Future<void> _save() async {
    final s = widget.controller.s;
    final service = _serviceCtrl.text.trim();
    if (service.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.serviceRequired)),
      );
      return;
    }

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
    final s = widget.controller.s;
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
          widget.existing == null ? s.addEntryTitle : s.editEntryTitle,
        ),
        actions: <Widget>[
          IconButton(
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
              child: Text(s.save),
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
                        label: Text(s.kindLabel(k)),
                      ),
                    )
                    .toList(),
                selected: <AccountKind>{_kind},
                onSelectionChanged: (sel) {
                  setState(() {
                    _kind = sel.first;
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
                            s.changeLogo,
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
                                  ? s.providerNameLabel
                                  : s.serviceNameLabel,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: TextField(
                                  controller: _labelCtrl,
                                  decoration: InputDecoration(
                                    labelText: s.aliasLabel,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonFormField<AccountCategory>(
                                  initialValue: _category,
                                  decoration: InputDecoration(
                                    labelText: s.categorySection,
                                  ),
                                  items: AccountCategory.values
                                      .map(
                                        (c) => DropdownMenuItem<AccountCategory>(
                                          value: c,
                                          child: Text(s.categoryLabel(c)),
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
              if (_kind == AccountKind.apiKey) ..._buildApiKeyFields(s),
              if (_kind == AccountKind.finance) ..._buildFinanceFields(s),
              if (_kind == AccountKind.general) ..._buildGeneralFields(s),

              const SizedBox(height: 20),

              // 4. SSO / Linked Account Relation
              _SectionTitle(title: s.ssoHeader),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: _loginMethod,
                      decoration: InputDecoration(
                        labelText: s.loginMethodLabel,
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
                        decoration: InputDecoration(
                          labelText: s.linkedAccountLabel,
                        ),
                        items: <DropdownMenuItem<String?>>[
                          DropdownMenuItem<String?>(
                            value: null,
                            child: Text(s.notLinked),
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
              _SectionTitle(title: s.totpSection),
              const SizedBox(height: 8),
              TextField(
                controller: _totpCtrl,
                style: const TextStyle(fontFamily: ChenJianTheme.monoFontFamily),
                decoration: InputDecoration(
                  labelText: s.totpFieldLabel,
                  hintText: 'JBSWY3DPEHPK3PXP',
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
                decoration: InputDecoration(
                  labelText: s.recoveryFieldLabel,
                  hintText: 'xxxx-xxxx\nyyyy-yyyy',
                ),
              ),

              const SizedBox(height: 20),

              // 6. Custom Fields
              Row(
                children: <Widget>[
                  Expanded(
                    child: _SectionTitle(title: s.customFieldsSection),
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
                    label: Text(s.addField),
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
                          decoration: InputDecoration(labelText: s.fieldName),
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
                          decoration: InputDecoration(labelText: s.fieldValue),
                          onChanged: (v) =>
                              _customFields[i] = _customFields[i].copyWith(value: v),
                        ),
                      ),
                      IconButton(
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
              _SectionTitle(title: s.accountNotesSection),
              const SizedBox(height: 8),
              TextField(
                controller: _notesCtrl,
                maxLines: 3,
                minLines: 2,
                decoration: InputDecoration(
                  hintText: s.accountNotesSection,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildGeneralFields(AppStrings s) {
    return <Widget>[
      _SectionTitle(title: s.credentialsHeader),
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
              decoration: InputDecoration(
                labelText: s.isEn ? 'Phone' : 'Nomor HP',
              ),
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
      _buildPinInput(label: 'PIN'),
    ];
  }

  List<Widget> _buildFinanceFields(AppStrings s) {
    return <Widget>[
      _SectionTitle(title: s.financeHeader),
      const SizedBox(height: 8),
      Row(
        children: <Widget>[
          Expanded(
            flex: 2,
            child: TextField(
              controller: _accountNumCtrl,
              style: const TextStyle(fontFamily: ChenJianTheme.monoFontFamily),
              decoration: InputDecoration(
                labelText: s.isEn ? 'Account / Card No.' : 'Nomor Rekening / E-Wallet',
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _cardExpCtrl,
              decoration: const InputDecoration(labelText: 'MM/YY'),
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
              decoration: const InputDecoration(labelText: 'User ID'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _phoneCtrl,
              decoration: InputDecoration(
                labelText: s.isEn ? 'Phone' : 'No. HP',
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      _buildPasswordInput(label: 'Password'),
      const SizedBox(height: 10),
      _buildPinInput(label: 'PIN (6 Digit)'),
    ];
  }

  List<Widget> _buildApiKeyFields(AppStrings s) {
    final expLabel = _expiresAtMs == null
        ? (s.isEn ? 'No expiry' : 'Tanpa batas')
        : DateFormat('dd MMM yyyy')
            .format(DateTime.fromMillisecondsSinceEpoch(_expiresAtMs!));

    return <Widget>[
      _SectionTitle(title: s.apiHeader),
      const SizedBox(height: 8),
      Row(
        children: <Widget>[
          Expanded(
            flex: 2,
            child: TextField(
              controller: _projectCtrl,
              decoration: const InputDecoration(labelText: 'Project'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: DropdownButtonFormField<String>(
              initialValue: _environment,
              decoration: const InputDecoration(labelText: 'Env'),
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
        decoration: const InputDecoration(labelText: 'API Key / Public Key'),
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
                tooltip: s.isEn ? 'Auto-generate' : 'Buat Otomatis',
                icon: const Icon(Icons.auto_awesome_rounded, size: 19),
                onPressed: () {
                  setState(() {
                    _secretKeyCtrl.text = CryptoService.generatePassword(
                      length: 24,
                      symbols: false,
                    );
                    _showSecretKey = true;
                  });
                },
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
              decoration: const InputDecoration(labelText: 'URL / Endpoint'),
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
              icon: const Icon(Icons.auto_awesome_rounded, size: 19),
              onPressed: () {
                setState(() {
                  _passwordCtrl.text = CryptoService.generatePassword(
                    length: 20,
                    symbols: true,
                  );
                  _showPassword = true;
                });
              },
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
