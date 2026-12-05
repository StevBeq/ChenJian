import 'package:material_ui/material_ui.dart';

import '../../core/app_strings.dart';
import '../../core/platform_security.dart';
import '../../models/account_model.dart';
import '../../state/app_controller.dart';
import '../theme/chenjian_theme.dart';
import '../widgets/brand_avatar.dart';
import '../widgets/chenjian_logo.dart';
import 'account_detail_pane.dart';
import 'account_form_dialog.dart';
import 'vault_gate_view.dart';

class AccountsWorkspace extends StatefulWidget {
  const AccountsWorkspace({
    super.key,
    required this.controller,
    required this.isDesktopSplit,
  });

  final AppController controller;
  final bool isDesktopSplit;

  @override
  State<AccountsWorkspace> createState() => _AccountsWorkspaceState();
}

class _AccountsWorkspaceState extends State<AccountsWorkspace> {
  final TextEditingController _searchCtrl = TextEditingController();
  final Set<String> _revealedAccountIds = <String>{};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openAccount(AccountItem item) {
    widget.controller.selectAccount(item.id);
    if (!widget.isDesktopSplit) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ListenableBuilder(
            listenable: widget.controller,
            builder: (ctx, _) {
              final fresh = widget.controller.getAccountById(item.id);
              if (fresh == null) {
                return const Scaffold(body: SizedBox.shrink());
              }
              return AccountDetailPane(
                controller: widget.controller,
                account: fresh,
                isMobileFullScreen: true,
              );
            },
          ),
        ),
      );
    }
  }

  Future<void> _quickCopySecret(String value, String label) async {
    if (value.isEmpty) return;
    await PlatformSecurity.copySensitive(value, label: label);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(widget.controller.s.copiedSecretToast(label)),
      ),
    );
  }

  void _toggleInlineReveal(String id) {
    setState(() {
      if (_revealedAccountIds.contains(id)) {
        _revealedAccountIds.remove(id);
      } else {
        _revealedAccountIds.add(id);
      }
    });
  }

  bool get _hasActiveFilters {
    final c = widget.controller;
    return c.onlyFavoriteAccounts ||
        c.selectedAccountKind != null ||
        c.selectedAccountCategory != null;
  }

  void _openFilterSheet() {
    final c = widget.controller;

    Widget buildBody(BuildContext ctx, StateSetter setModal) {
      final s = c.s;
      final theme = Theme.of(ctx);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Text(
                  s.filterAccountsTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                if (_hasActiveFilters)
                  TextButton(
                    onPressed: () {
                      c.setAccountFilters(
                        clearCategory: true,
                        clearKind: true,
                        onlyFavorites: false,
                      );
                      setModal(() {});
                    },
                    child: Text(s.reset),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: Text(
                s.favoritesOnly,
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
              value: c.onlyFavoriteAccounts,
              onChanged: (v) {
                c.setAccountFilters(onlyFavorites: v);
                setModal(() {});
              },
            ),
            const SizedBox(height: 10),
            Text(
              s.accountTypeSection,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AccountKind.values.map((kind) {
                final selected = c.selectedAccountKind == kind;
                return ChoiceChip(
                  showCheckmark: false,
                  label: Text(s.kindLabel(kind)),
                  selected: selected,
                  onSelected: (_) {
                    c.setAccountFilters(
                      kind: selected ? null : kind,
                      clearKind: selected,
                    );
                    setModal(() {});
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Text(
              s.categorySection,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: AccountCategory.values.map((cat) {
                final selected = c.selectedAccountCategory == cat;
                return ChoiceChip(
                  showCheckmark: false,
                  label: Text(s.categoryLabel(cat)),
                  selected: selected,
                  onSelected: (_) {
                    c.setAccountFilters(
                      category: selected ? null : cat,
                      clearCategory: selected,
                    );
                    setModal(() {});
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(s.done),
              ),
            ),
          ],
        ),
      );
    }

    if (widget.isDesktopSplit) {
      showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: StatefulBuilder(builder: buildBody),
          ),
        ),
      );
    } else {
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (ctx) => SafeArea(child: StatefulBuilder(builder: buildBody)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final s = c.s;

    if (!c.isVaultInitialized || !c.isVaultUnlocked) {
      _revealedAccountIds.clear();
      return Scaffold(
        body: SafeArea(child: VaultGateView(controller: c)),
      );
    }

    final selected = c.getAccountById(c.selectedAccountId);

    if (!widget.isDesktopSplit) {
      return Scaffold(
        body: SafeArea(child: _buildAccountsListColumn(context)),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: 'fab_add_account',
          elevation: 0,
          backgroundColor: Theme.of(context).colorScheme.primary,
          foregroundColor: Theme.of(context).colorScheme.onPrimary,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          onPressed: () => showAccountFormDialog(context, controller: c),
          icon: const Icon(Icons.add_rounded, size: 20),
          label: Text(s.addAccount),
        ),
      );
    }

    return Row(
      children: <Widget>[
        SizedBox(
          width: 390,
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: Theme.of(context).colorScheme.outline),
              ),
            ),
            child: _buildAccountsListColumn(context),
          ),
        ),
        Expanded(
          child: selected != null
              ? AccountDetailPane(
                  controller: c,
                  account: selected,
                  isMobileFullScreen: false,
                )
              : _buildEmptyAccountPlaceholder(context),
        ),
      ],
    );
  }

  Widget _buildEmptyAccountPlaceholder(BuildContext context) {
    final theme = Theme.of(context);
    final c = widget.controller;
    final s = c.s;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.verified_user_outlined,
              size: 38,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            Text(
              s.selectAccountPrompt,
              style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: <Widget>[
                FilledButton.icon(
                  onPressed: () => showAccountFormDialog(
                    context,
                    controller: c,
                    initialKind: AccountKind.general,
                  ),
                  icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                  label: Text(s.kindLabel(AccountKind.general)),
                ),
                OutlinedButton.icon(
                  onPressed: () => showAccountFormDialog(
                    context,
                    controller: c,
                    initialKind: AccountKind.finance,
                  ),
                  icon: const Icon(Icons.account_balance_outlined, size: 18),
                  label: Text(s.kindLabel(AccountKind.finance)),
                ),
                OutlinedButton.icon(
                  onPressed: () => showAccountFormDialog(
                    context,
                    controller: c,
                    initialKind: AccountKind.apiKey,
                  ),
                  icon: const Icon(Icons.vpn_key_outlined, size: 18),
                  label: Text(s.kindLabel(AccountKind.apiKey)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccountsListColumn(BuildContext context) {
    final theme = Theme.of(context);
    final c = widget.controller;
    final s = c.s;
    final list = c.filteredAccounts;
    final audit = c.computeSecuritySummary();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 10, 8),
          child: Row(
            children: <Widget>[
              if (!widget.isDesktopSplit) ...<Widget>[
                const ChenJianLogo(size: 28, showWordmark: false),
                const SizedBox(width: 10),
              ],
              Text(
                s.navAccountsFull,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  '${list.length}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const Spacer(),
              if (widget.isDesktopSplit)
                IconButton(
                  tooltip: s.addAccount,
                  icon: const Icon(Icons.add_box_outlined, size: 20),
                  onPressed: () => showAccountFormDialog(context, controller: c),
                ),
              Stack(
                children: <Widget>[
                  IconButton(
                    tooltip: s.filter,
                    icon: Icon(
                      _hasActiveFilters
                          ? Icons.filter_alt_rounded
                          : Icons.filter_alt_outlined,
                      size: 20,
                      color:
                          _hasActiveFilters ? theme.colorScheme.primary : null,
                    ),
                    onPressed: _openFilterSheet,
                  ),
                  if (_hasActiveFilters)
                    Positioned(
                      right: 9,
                      top: 9,
                      child: Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.tertiary,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              IconButton(
                tooltip: c.groupAccountsByBrand ? s.flatList : s.groupByBrand,
                icon: Icon(
                  c.groupAccountsByBrand
                      ? Icons.layers_rounded
                      : Icons.layers_outlined,
                  size: 20,
                  color: c.groupAccountsByBrand
                      ? theme.colorScheme.primary
                      : null,
                ),
                onPressed: () =>
                    c.setGroupAccountsByBrand(!c.groupAccountsByBrand),
              ),
              IconButton(
                tooltip: s.lockNow,
                icon: const Icon(Icons.lock_outline_rounded, size: 20),
                onPressed: () {
                  _revealedAccountIds.clear();
                  c.lockVault();
                },
              ),
            ],
          ),
        ),

        // Search
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _searchCtrl,
            onChanged: c.setAccountSearchQuery,
            decoration: InputDecoration(
              hintText: s.searchAccountsHint,
              prefixIcon: const Icon(Icons.search_rounded, size: 19),
              suffixIcon: c.accountSearchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.close_rounded, size: 17),
                      onPressed: () {
                        _searchCtrl.clear();
                        c.setAccountSearchQuery('');
                      },
                    )
                  : null,
            ),
          ),
        ),

        // Active filter pills (only shown when filtered)
        if (_hasActiveFilters)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                if (c.onlyFavoriteAccounts)
                  InputChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(s.favoritesOnly),
                    onDeleted: () => c.setAccountFilters(onlyFavorites: false),
                  ),
                if (c.selectedAccountKind != null)
                  InputChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(s.kindLabel(c.selectedAccountKind!)),
                    onDeleted: () => c.setAccountFilters(clearKind: true),
                  ),
                if (c.selectedAccountCategory != null)
                  InputChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(s.categoryLabel(c.selectedAccountCategory!)),
                    onDeleted: () => c.setAccountFilters(clearCategory: true),
                  ),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => c.setAccountFilters(
                    clearCategory: true,
                    clearKind: true,
                    onlyFavorites: false,
                  ),
                  child: Text(s.reset, style: const TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),

        // Subtle health banner if weak/reused/expiring items exist
        if (audit.weakCount > 0 ||
            audit.reusedCount > 0 ||
            audit.expiringCount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: theme.colorScheme.tertiary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.weakNotice(
                        audit.weakCount,
                        audit.reusedCount,
                        audit.expiringCount,
                      ),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),

        const SizedBox(height: 10),

        // Main List (Flat OR Grouped by Brand)
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      c.accountSearchQuery.isNotEmpty || _hasActiveFilters
                          ? s.noMatchingAccounts
                          : s.emptyAccounts,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                )
              : c.groupAccountsByBrand
                  ? _buildGroupedByBrandList(
                      context,
                      c.groupedAccountsByService,
                      s,
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) {
                        final acct = list[i];
                        return _AccountCardRow(
                          item: acct,
                          isSelected: widget.isDesktopSplit &&
                              c.selectedAccountId == acct.id,
                          isSecretRevealed:
                              _revealedAccountIds.contains(acct.id),
                          onToggleReveal: () => _toggleInlineReveal(acct.id),
                          onTap: () => _openAccount(acct),
                          onQuickCopySecret: () => _quickCopySecret(
                            _primarySecretOf(acct),
                            acct.kind == AccountKind.apiKey
                                ? 'Secret Key'
                                : (acct.password.isNotEmpty
                                    ? 'Password'
                                    : 'PIN'),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }

  static String _primarySecretOf(AccountItem item) {
    if (item.kind == AccountKind.apiKey) {
      return item.secretKey.isNotEmpty ? item.secretKey : item.apiKey;
    }
    return item.password.isNotEmpty ? item.password : item.pin;
  }

  Widget _buildGroupedByBrandList(
    BuildContext context,
    Map<String, List<AccountItem>> grouped,
    AppStrings s,
  ) {
    final theme = Theme.of(context);
    final entries = grouped.entries.toList();

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (ctx, i) {
        final service = entries[i].key;
        final items = entries[i].value;
        final lead = items.first;

        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: theme.colorScheme.outline),
          ),
          child: ExpansionTile(
            initiallyExpanded: items.length <= 3,
            shape: const Border(),
            collapsedShape: const Border(),
            leading: BrandAvatar(
              serviceName: lead.serviceName,
              brandKey: lead.brandKey,
              customLogoBase64: lead.customLogoBase64,
              size: 36,
            ),
            title: Text(
              service,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            subtitle: Text(
              s.entriesCount(items.length),
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            children: items.map((acct) {
              final secret = _primarySecretOf(acct);
              final revealed = _revealedAccountIds.contains(acct.id);
              return ListTile(
                dense: true,
                selected:
                    widget.isDesktopSplit &&
                    widget.controller.selectedAccountId == acct.id,
                title: Text(
                  acct.accountLabel.isNotEmpty
                      ? acct.accountLabel
                      : acct.primaryIdentifier,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  revealed && secret.isNotEmpty
                      ? secret
                      : (acct.accountLabel.isNotEmpty
                          ? acct.primaryIdentifier
                          : ''),
                  style: TextStyle(
                    fontFamily: revealed && secret.isNotEmpty
                        ? ChenJianTheme.monoFontFamily
                        : null,
                  ),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (secret.isNotEmpty)
                      IconButton(
                        icon: Icon(
                          revealed
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                          size: 17,
                        ),
                        onPressed: () => _toggleInlineReveal(acct.id),
                      ),
                    if (secret.isNotEmpty)
                      IconButton(
                        icon: const Icon(Icons.copy_rounded, size: 17),
                        onPressed: () => _quickCopySecret(
                          secret,
                          acct.kind == AccountKind.apiKey
                              ? 'Secret Key'
                              : 'Password',
                        ),
                      ),
                  ],
                ),
                onTap: () => _openAccount(acct),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

class _AccountCardRow extends StatelessWidget {
  const _AccountCardRow({
    required this.item,
    required this.isSelected,
    required this.isSecretRevealed,
    required this.onToggleReveal,
    required this.onTap,
    required this.onQuickCopySecret,
  });

  final AccountItem item;
  final bool isSelected;
  final bool isSecretRevealed;
  final VoidCallback onToggleReveal;
  final VoidCallback onTap;
  final VoidCallback onQuickCopySecret;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secretValue = item.kind == AccountKind.apiKey
        ? (item.secretKey.isNotEmpty ? item.secretKey : item.apiKey)
        : (item.password.isNotEmpty ? item.password : item.pin);
    final hasSecret = secretValue.isNotEmpty;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.outline,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            BrandAvatar(
              serviceName: item.serviceName,
              brandKey: item.brandKey,
              customLogoBase64: item.customLogoBase64,
              size: 42,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          item.displayTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                      if (item.isFavorite) ...<Widget>[
                        const SizedBox(width: 5),
                        const Icon(
                          Icons.star_rounded,
                          size: 15,
                          color: Color(0xFFD99B26),
                        ),
                      ],
                      if (item.totpSecret.isNotEmpty) ...<Widget>[
                        const SizedBox(width: 5),
                        Icon(
                          Icons.timer_outlined,
                          size: 14,
                          color: theme.colorScheme.primary,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.primaryIdentifier,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (isSecretRevealed && hasSecret) ...<Widget>[
                    const SizedBox(height: 4),
                    SelectableText(
                      secretValue,
                      style: TextStyle(
                        fontFamily: ChenJianTheme.monoFontFamily,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (hasSecret) ...<Widget>[
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  isSecretRevealed
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 18,
                ),
                onPressed: onToggleReveal,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.copy_rounded,
                  size: 17,
                  color: theme.colorScheme.primary,
                ),
                onPressed: onQuickCopySecret,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
