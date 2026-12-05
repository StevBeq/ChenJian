import 'package:material_ui/material_ui.dart';

import '../../core/platform_security.dart';
import '../../models/account_model.dart';
import '../../state/app_controller.dart';
import '../widgets/brand_avatar.dart';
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
        content: Text('$label disalin (otomatis bersih 30 detik).'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;

    if (!c.isVaultInitialized || !c.isVaultUnlocked) {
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
          label: const Text('Tambah Akun'),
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
              'Pilih akun di sebelah kiri atau tambah entri baru',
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
                  label: const Text('Akun Umum'),
                ),
                OutlinedButton.icon(
                  onPressed: () => showAccountFormDialog(
                    context,
                    controller: c,
                    initialKind: AccountKind.finance,
                  ),
                  icon: const Icon(Icons.account_balance_outlined, size: 18),
                  label: const Text('Bank / E-Wallet'),
                ),
                OutlinedButton.icon(
                  onPressed: () => showAccountFormDialog(
                    context,
                    controller: c,
                    initialKind: AccountKind.apiKey,
                  ),
                  icon: const Icon(Icons.vpn_key_outlined, size: 18),
                  label: const Text('API & Secret Key'),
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
    final list = c.filteredAccounts;
    final audit = c.computeSecuritySummary();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Header
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
          child: Row(
            children: <Widget>[
              Text(
                'Ruang Akun',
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
                  tooltip: 'Tambah Akun / API Key',
                  icon: const Icon(Icons.add_box_outlined, size: 20),
                  onPressed: () => showAccountFormDialog(context, controller: c),
                ),
              IconButton(
                tooltip: c.groupAccountsByBrand
                    ? 'Tampilkan Daftar Rata'
                    : 'Kelompokkan per Logo / Layanan',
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
                tooltip: 'Kunci Ruang Akun Sekarang',
                icon: const Icon(Icons.lock_outline_rounded, size: 20),
                onPressed: c.lockVault,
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
              hintText: 'Cari Google, BCA, OpenAI, email, username...',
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

        const SizedBox(height: 10),

        // Filter Chips (Kind + Categories)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: <Widget>[
              _FilterChipItem(
                label: 'Semua',
                selected: !c.onlyFavoriteAccounts &&
                    c.selectedAccountKind == null &&
                    c.selectedAccountCategory == null,
                onTap: () => c.setAccountFilters(
                  clearCategory: true,
                  clearKind: true,
                  onlyFavorites: false,
                ),
              ),
              _FilterChipItem(
                label: 'Favorit',
                selected: c.onlyFavoriteAccounts,
                onTap: () =>
                    c.setAccountFilters(onlyFavorites: !c.onlyFavoriteAccounts),
              ),
              _FilterChipItem(
                label: 'API & Secret Key',
                selected: c.selectedAccountKind == AccountKind.apiKey,
                onTap: () => c.setAccountFilters(
                  kind: c.selectedAccountKind == AccountKind.apiKey
                      ? null
                      : AccountKind.apiKey,
                  clearKind: c.selectedAccountKind == AccountKind.apiKey,
                ),
              ),
              _FilterChipItem(
                label: 'Bank & E-Wallet',
                selected: c.selectedAccountKind == AccountKind.finance,
                onTap: () => c.setAccountFilters(
                  kind: c.selectedAccountKind == AccountKind.finance
                      ? null
                      : AccountKind.finance,
                  clearKind: c.selectedAccountKind == AccountKind.finance,
                ),
              ),
              Container(
                width: 1,
                height: 18,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                color: theme.colorScheme.outline,
              ),
              ...AccountCategory.values.map(
                (cat) => _FilterChipItem(
                  label: cat.label,
                  selected: c.selectedAccountCategory == cat,
                  onTap: () => c.setAccountFilters(
                    category: c.selectedAccountCategory == cat ? null : cat,
                    clearCategory: c.selectedAccountCategory == cat,
                  ),
                ),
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
                      <String>[
                        if (audit.weakCount > 0) '${audit.weakCount} sandi lemah',
                        if (audit.reusedCount > 0)
                          '${audit.reusedCount} sandi kembar',
                        if (audit.expiringCount > 0)
                          '${audit.expiringCount} key segera/sudah expired',
                      ].join(' • '),
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),

        const SizedBox(height: 8),

        // Main List (Flat OR Grouped by Brand)
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      c.accountSearchQuery.isNotEmpty
                          ? 'Tidak ada akun atau API key yang cocok.'
                          : 'Belum ada entri di Ruang Akun.\nTambahkan Google, Sosmed, Bank, atau API Key pertamamu.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                )
              : c.groupAccountsByBrand
                  ? _buildGroupedByBrandList(context, c.groupedAccountsByService)
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) => _AccountCardRow(
                        item: list[i],
                        isSelected:
                            widget.isDesktopSplit &&
                            c.selectedAccountId == list[i].id,
                        onTap: () => _openAccount(list[i]),
                        onQuickCopyPrimary: () => _quickCopySecret(
                          list[i].kind == AccountKind.apiKey
                              ? list[i].apiKey
                              : (list[i].email.isNotEmpty
                                  ? list[i].email
                                  : list[i].username),
                          list[i].kind == AccountKind.apiKey
                              ? 'API Key'
                              : 'Username/Email',
                        ),
                        onQuickCopySecret: () => _quickCopySecret(
                          list[i].kind == AccountKind.apiKey
                              ? list[i].secretKey
                              : (list[i].password.isNotEmpty
                                  ? list[i].password
                                  : list[i].pin),
                          list[i].kind == AccountKind.apiKey
                              ? 'Secret Key'
                              : 'Password/PIN',
                        ),
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildGroupedByBrandList(
    BuildContext context,
    Map<String, List<AccountItem>> grouped,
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
              '${items.length} entri tersimpan',
              style: TextStyle(
                fontSize: 12,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            children: items.map((acct) {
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
                subtitle: acct.accountLabel.isNotEmpty
                    ? Text(acct.primaryIdentifier)
                    : null,
                trailing: IconButton(
                  tooltip: 'Salin Sandi / Secret',
                  icon: const Icon(Icons.key_rounded, size: 17),
                  onPressed: () => _quickCopySecret(
                    acct.kind == AccountKind.apiKey
                        ? acct.secretKey
                        : (acct.password.isNotEmpty ? acct.password : acct.pin),
                    acct.kind == AccountKind.apiKey ? 'Secret Key' : 'Password',
                  ),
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

class _FilterChipItem extends StatelessWidget {
  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        visualDensity: VisualDensity.compact,
        showCheckmark: false,
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _AccountCardRow extends StatelessWidget {
  const _AccountCardRow({
    required this.item,
    required this.isSelected,
    required this.onTap,
    required this.onQuickCopyPrimary,
    required this.onQuickCopySecret,
  });

  final AccountItem item;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onQuickCopyPrimary;
  final VoidCallback onQuickCopySecret;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasSecret = item.password.isNotEmpty ||
        item.secretKey.isNotEmpty ||
        item.pin.isNotEmpty;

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
                ],
              ),
            ),
            IconButton(
              tooltip: item.kind == AccountKind.apiKey
                  ? 'Salin API Key'
                  : 'Salin Email / Username',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.copy_rounded, size: 17),
              onPressed: onQuickCopyPrimary,
            ),
            if (hasSecret)
              IconButton(
                tooltip: item.kind == AccountKind.apiKey
                    ? 'Salin Secret Key'
                    : 'Salin Password / PIN',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.key_rounded,
                  size: 18,
                  color: theme.colorScheme.primary,
                ),
                onPressed: onQuickCopySecret,
              ),
          ],
        ),
      ),
    );
  }
}
