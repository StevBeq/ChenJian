import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/crypto_service.dart';
import '../../core/platform_security.dart';
import '../../models/account_model.dart';
import '../../state/app_controller.dart';
import '../theme/chenjian_theme.dart';
import '../widgets/brand_avatar.dart';
import 'account_form_dialog.dart';

class AccountDetailPane extends StatefulWidget {
  const AccountDetailPane({
    super.key,
    required this.controller,
    required this.account,
    this.isMobileFullScreen = false,
  });

  final AppController controller;
  final AccountItem account;
  final bool isMobileFullScreen;

  @override
  State<AccountDetailPane> createState() => _AccountDetailPaneState();
}

class _AccountDetailPaneState extends State<AccountDetailPane> {
  bool _revealPassword = false;
  bool _revealPin = false;
  bool _revealSecretKey = false;
  final Set<String> _revealedCustomIds = <String>{};
  Timer? _totpTicker;

  @override
  void initState() {
    super.initState();
    _syncTotpTimer();
  }

  @override
  void didUpdateWidget(covariant AccountDetailPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.account.id != widget.account.id) {
      _revealPassword = false;
      _revealPin = false;
      _revealSecretKey = false;
      _revealedCustomIds.clear();
    }
    _syncTotpTimer();
  }

  void _syncTotpTimer() {
    _totpTicker?.cancel();
    if (widget.account.totpSecret.trim().isNotEmpty) {
      _totpTicker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _totpTicker?.cancel();
    super.dispose();
  }

  Future<void> _copySecret(String value, String label) async {
    await PlatformSecurity.copySensitive(value, label: label);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(widget.controller.s.copiedSecretToast(label)),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    final s = widget.controller.s;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteConfirmTitle),
        content: Text(s.deleteConfirmBody(widget.account.displayTitle)),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(s.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(s.delete),
          ),
        ],
      ),
    );
    if (yes != true) return;
    await widget.controller.deleteAccount(widget.account.id);
    if (widget.isMobileFullScreen && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = widget.account;
    final c = widget.controller;
    final s = c.s;
    final parentAccount = c.getAccountById(a.linkedAccountId);
    final childAccounts = c.getLinkedChildAccounts(a.id);
    final totp = TotpService.generate(a.totpSecret);

    return Scaffold(
      appBar: AppBar(
        leading: widget.isMobileFullScreen
            ? IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () => Navigator.of(context).pop(),
              )
            : null,
        automaticallyImplyLeading: false,
        titleSpacing: widget.isMobileFullScreen ? 0 : 20,
        title: Text(s.kindLabel(a.kind)),
        actions: <Widget>[
          IconButton(
            icon: Icon(
              a.isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
              color: a.isFavorite ? const Color(0xFFD99B26) : null,
            ),
            onPressed: () => c.saveAccount(a.copyWith(isFavorite: !a.isFavorite)),
          ),
          IconButton(
            tooltip: s.edit,
            icon: const Icon(Icons.edit_outlined, size: 20),
            onPressed: () => showAccountFormDialog(
              context,
              controller: c,
              existing: a,
            ),
          ),
          IconButton(
            tooltip: s.delete,
            icon: Icon(
              Icons.delete_outline_rounded,
              size: 20,
              color: theme.colorScheme.error,
            ),
            onPressed: _confirmDelete,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 48),
            children: <Widget>[
              // Identity Header Card
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outline),
                ),
                child: Row(
                  children: <Widget>[
                    BrandAvatar(
                      serviceName: a.serviceName,
                      brandKey: a.brandKey,
                      customLogoBase64: a.customLogoBase64,
                      size: 56,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            a.serviceName,
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: <Widget>[
                              if (a.accountLabel.isNotEmpty)
                                _SmallBadge(
                                  text: a.accountLabel,
                                  highlight: true,
                                ),
                              _SmallBadge(text: s.categoryLabel(a.category)),
                              if (a.kind == AccountKind.apiKey)
                                _SmallBadge(text: a.environment),
                              if (a.isExpired)
                                _SmallBadge(
                                  text: 'EXPIRED',
                                  isError: true,
                                )
                              else if (a.isExpiringSoon)
                                _SmallBadge(
                                  text: s.isEn ? 'Expiring' : 'Segera Expired',
                                  isError: true,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (a.url.trim().isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.open_in_new_rounded, size: 20),
                        onPressed: () {
                          final raw = a.url.trim();
                          final uri = Uri.tryParse(
                            raw.startsWith('http') ? raw : 'https://$raw',
                          );
                          if (uri != null) {
                            launchUrl(uri, mode: LaunchMode.externalApplication);
                          }
                        },
                      ),
                  ],
                ),
              ),

              // Live 2FA Authenticator Card
              if (totp != null) ...<Widget>[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: 34,
                        height: 34,
                        child: Stack(
                          alignment: Alignment.center,
                          children: <Widget>[
                            CircularProgressIndicator(
                              value: totp.remainingSeconds / totp.periodSeconds,
                              strokeWidth: 3,
                            ),
                            Text(
                              '${totp.remainingSeconds}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                fontFamily: ChenJianTheme.monoFontFamily,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              s.totpLiveTitle,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              totp.formattedCode,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.5,
                                fontFamily: ChenJianTheme.monoFontFamily,
                              ),
                            ),
                          ],
                        ),
                      ),
                      FilledButton.icon(
                        onPressed: () => _copySecret(totp.rawCode, '2FA OTP'),
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: Text(s.copyOtp),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // Credentials Card
              Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outline),
                ),
                child: Column(
                  children: <Widget>[
                    if (a.projectName.isNotEmpty)
                      _DetailFieldRow(
                        label: 'Project',
                        value: a.projectName,
                        onCopy: () => _copySecret(a.projectName, 'Project'),
                      ),
                    if (a.accountNumber.isNotEmpty)
                      _DetailFieldRow(
                        label: s.isEn ? 'Account / Card No.' : 'Nomor Rekening',
                        value: a.accountNumber,
                        monospace: true,
                        onCopy: () => _copySecret(a.accountNumber, 'Account No'),
                      ),
                    if (a.cardExpiry.isNotEmpty)
                      _DetailFieldRow(
                        label: s.isEn ? 'Expiry' : 'Masa Berlaku',
                        value: a.cardExpiry,
                        monospace: true,
                      ),
                    if (a.username.isNotEmpty)
                      _DetailFieldRow(
                        label: 'Username / ID',
                        value: a.username,
                        onCopy: () => _copySecret(a.username, 'Username'),
                      ),
                    if (a.email.isNotEmpty)
                      _DetailFieldRow(
                        label: 'Email',
                        value: a.email,
                        onCopy: () => _copySecret(a.email, 'Email'),
                      ),
                    if (a.phone.isNotEmpty)
                      _DetailFieldRow(
                        label: s.isEn ? 'Phone' : 'Nomor HP',
                        value: a.phone,
                        monospace: true,
                        onCopy: () => _copySecret(a.phone, 'Phone'),
                      ),
                    if (a.apiKey.isNotEmpty)
                      _DetailFieldRow(
                        label: 'API Key',
                        value: a.apiKey,
                        monospace: true,
                        onCopy: () => _copySecret(a.apiKey, 'API Key'),
                      ),
                    if (a.secretKey.isNotEmpty)
                      _DetailFieldRow(
                        label: 'Secret Key',
                        value: a.secretKey,
                        monospace: true,
                        masked: !_revealSecretKey,
                        onToggleMask: () => setState(
                          () => _revealSecretKey = !_revealSecretKey,
                        ),
                        onCopy: () => _copySecret(a.secretKey, 'Secret Key'),
                      ),
                    if (a.password.isNotEmpty)
                      _DetailFieldRow(
                        label: 'Password',
                        value: a.password,
                        monospace: true,
                        masked: !_revealPassword,
                        strengthScore: CryptoService.scorePassword(a.password),
                        isEn: s.isEn,
                        onToggleMask: () =>
                            setState(() => _revealPassword = !_revealPassword),
                        onCopy: () => _copySecret(a.password, 'Password'),
                      ),
                    if (a.pin.isNotEmpty)
                      _DetailFieldRow(
                        label: 'PIN',
                        value: a.pin,
                        monospace: true,
                        masked: !_revealPin,
                        onToggleMask: () =>
                            setState(() => _revealPin = !_revealPin),
                        onCopy: () => _copySecret(a.pin, 'PIN'),
                      ),
                    if (a.url.isNotEmpty)
                      _DetailFieldRow(
                        label: 'URL',
                        value: a.url,
                        onCopy: () => _copySecret(a.url, 'URL'),
                      ),
                    if (a.expiresAtMs != null)
                      _DetailFieldRow(
                        label: s.isEn ? 'Expires' : 'Kedaluwarsa',
                        value: DateFormat('dd MMMM yyyy').format(
                          DateTime.fromMillisecondsSinceEpoch(a.expiresAtMs!),
                        ),
                      ),
                    ...a.customFields.map((cf) {
                      final revealed = _revealedCustomIds.contains(cf.id);
                      return _DetailFieldRow(
                        label: cf.label.isEmpty ? 'Field' : cf.label,
                        value: cf.value,
                        monospace: cf.isHidden,
                        masked: cf.isHidden && !revealed,
                        onToggleMask: cf.isHidden
                            ? () {
                                setState(() {
                                  if (revealed) {
                                    _revealedCustomIds.remove(cf.id);
                                  } else {
                                    _revealedCustomIds.add(cf.id);
                                  }
                                });
                              }
                            : null,
                        onCopy: () => _copySecret(cf.value, cf.label),
                      );
                    }),
                  ],
                ),
              ),

              // SSO / Linked Account Relation Section
              if (parentAccount != null ||
                  a.loginMethod != 'Password Sendiri' ||
                  childAccounts.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                Container(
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
                        s.relationSection,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        a.loginMethod,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if (parentAccount != null) ...<Widget>[
                        const SizedBox(height: 10),
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => c.selectAccount(parentAccount.id),
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              children: <Widget>[
                                BrandAvatar(
                                  serviceName: parentAccount.serviceName,
                                  brandKey: parentAccount.brandKey,
                                  customLogoBase64:
                                      parentAccount.customLogoBase64,
                                  size: 32,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        parentAccount.displayTitle,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        parentAccount.primaryIdentifier,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: theme
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  size: 18,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (childAccounts.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 12),
                        Text(
                          s.usedByAccounts(childAccounts.length),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: childAccounts.map((child) {
                            return ActionChip(
                              avatar: BrandAvatar(
                                serviceName: child.serviceName,
                                brandKey: child.brandKey,
                                customLogoBase64: child.customLogoBase64,
                                size: 20,
                              ),
                              label: Text(child.displayTitle),
                              onPressed: () => c.selectAccount(child.id),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              // Recovery / Backup Codes Card
              if (a.recoveryCodes.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: theme.colorScheme.outline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(
                            s.recoveryTitle,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => _copySecret(
                              a.recoveryCodes
                                  .where((r) => !r.used)
                                  .map((r) => r.code)
                                  .join('\n'),
                              'Recovery Codes',
                            ),
                            child: Text(s.copyActiveRecovery),
                          ),
                        ],
                      ),
                      ...a.recoveryCodes.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final rc = entry.value;
                        return CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          value: rc.used,
                          title: Text(
                            rc.code,
                            style: TextStyle(
                              fontFamily: ChenJianTheme.monoFontFamily,
                              decoration: rc.used
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: rc.used
                                  ? theme.colorScheme.onSurfaceVariant
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                          subtitle: rc.used ? Text(s.recoveryUsed) : null,
                          onChanged: (val) {
                            final updatedCodes =
                                List<RecoveryCodeEntry>.from(a.recoveryCodes);
                            updatedCodes[idx] = rc.copyWith(used: val ?? false);
                            c.saveAccount(
                              a.copyWith(recoveryCodes: updatedCodes),
                            );
                          },
                        );
                      }),
                    ],
                  ),
                ),
              ],

              // Notes Card
              if (a.notes.trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                Container(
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
                        s.accountNotesSection,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        a.notes,
                        style: const TextStyle(fontSize: 14.5, height: 1.55),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SmallBadge extends StatelessWidget {
  const _SmallBadge({
    required this.text,
    this.highlight = false,
    this.isError = false,
  });

  final String text;
  final bool highlight;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = isError
        ? scheme.error.withValues(alpha: 0.14)
        : (highlight
            ? scheme.primaryContainer
            : scheme.surfaceContainerHighest);
    final fg = isError
        ? scheme.error
        : (highlight ? scheme.primary : scheme.onSurfaceVariant);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

class _DetailFieldRow extends StatelessWidget {
  const _DetailFieldRow({
    required this.label,
    required this.value,
    this.monospace = false,
    this.masked = false,
    this.strengthScore,
    this.isEn = false,
    this.onToggleMask,
    this.onCopy,
  });

  final String label;
  final String value;
  final bool monospace;
  final bool masked;
  final int? strengthScore;
  final bool isEn;
  final VoidCallback? onToggleMask;
  final VoidCallback? onCopy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = masked ? '••••••••••••' : value;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outline),
        ),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (strengthScore != null) ...<Widget>[
                      const SizedBox(width: 8),
                      _StrengthPill(score: strengthScore!, isEn: isEn),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                if (masked && onToggleMask != null)
                  GestureDetector(
                    onTap: onToggleMask,
                    child: Text(
                      shown,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        fontFamily: ChenJianTheme.monoFontFamily,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  )
                else
                  SelectableText(
                    shown,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      fontFamily:
                          monospace ? ChenJianTheme.monoFontFamily : null,
                    ),
                  ),
              ],
            ),
          ),
          if (onToggleMask != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(
                masked
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                size: 19,
              ),
              onPressed: onToggleMask,
            ),
          if (onCopy != null)
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.copy_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
              onPressed: onCopy,
            ),
        ],
      ),
    );
  }
}

class _StrengthPill extends StatelessWidget {
  const _StrengthPill({required this.score, required this.isEn});
  final int score;
  final bool isEn;

  @override
  Widget build(BuildContext context) {
    final (String text, Color color) = switch (score) {
      <= 1 => (isEn ? 'Weak' : 'Lemah', const Color(0xFFB8432E)),
      2 => (isEn ? 'Fair' : 'Sedang', const Color(0xFFB7811E)),
      _ => (isEn ? 'Strong' : 'Kuat', const Color(0xFF2E7D52)),
    };
    return Text(
      text,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: color,
      ),
    );
  }
}
