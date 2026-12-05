import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/app_controller.dart';
import '../notes/notes_workspace.dart';
import '../settings/settings_workspace.dart';
import '../theme/chenjian_theme.dart';
import '../vault/accounts_workspace.dart';

class AdaptiveShell extends StatefulWidget {
  const AdaptiveShell({super.key, required this.controller});

  final AppController controller;

  @override
  State<AdaptiveShell> createState() => _AdaptiveShellState();
}

class _AdaptiveShellState extends State<AdaptiveShell>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    widget.controller.handleAppLifecycle(state);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.keyN, control: true): () {
          c.setActiveTab(0);
          c.createNote(checklistMode: false);
        },
        const SingleActivator(
          LogicalKeyboardKey.keyN,
          control: true,
          shift: true,
        ): () {
          c.setActiveTab(0);
          c.createNote(checklistMode: true);
        },
        const SingleActivator(LogicalKeyboardKey.keyL, control: true): () {
          c.lockVault();
        },
        const SingleActivator(LogicalKeyboardKey.digit1, control: true): () {
          c.setActiveTab(0);
        },
        const SingleActivator(LogicalKeyboardKey.digit2, control: true): () {
          c.setActiveTab(1);
        },
        const SingleActivator(LogicalKeyboardKey.digit3, control: true): () {
          c.setActiveTab(2);
        },
      },
      child: Focus(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 820;
            final activeBody = switch (c.activeTabIndex) {
              0 => NotesWorkspace(controller: c, isDesktopSplit: isDesktop),
              1 => AccountsWorkspace(controller: c, isDesktopSplit: isDesktop),
              _ => SettingsWorkspace(controller: c),
            };

            if (!isDesktop) {
              return Scaffold(
                body: activeBody,
                bottomNavigationBar: Container(
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                  ),
                  child: NavigationBar(
                    selectedIndex: c.activeTabIndex,
                    onDestinationSelected: c.setActiveTab,
                    destinations: <Widget>[
                      const NavigationDestination(
                        icon: Icon(Icons.description_outlined),
                        selectedIcon: Icon(Icons.description_rounded),
                        label: 'Catatan',
                      ),
                      NavigationDestination(
                        icon: Icon(
                          c.isVaultUnlocked
                              ? Icons.lock_open_rounded
                              : Icons.shield_outlined,
                        ),
                        selectedIcon: Icon(
                          c.isVaultUnlocked
                              ? Icons.lock_open_rounded
                              : Icons.shield_rounded,
                        ),
                        label: 'Akun',
                      ),
                      const NavigationDestination(
                        icon: Icon(Icons.tune_rounded),
                        selectedIcon: Icon(Icons.tune_rounded),
                        label: 'Setelan',
                      ),
                    ],
                  ),
                ),
              );
            }

            // Windows Desktop Sidebar + Main Split Workspace
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final sidebarBg = isDark
                ? ChenJianColors.darkSidebar
                : ChenJianColors.lightSidebar;

            return Scaffold(
              body: Row(
                children: <Widget>[
                  Container(
                    width: 215,
                    decoration: BoxDecoration(
                      color: sidebarBg,
                      border: Border(
                        right: BorderSide(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                      ),
                    ),
                    padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        // Brand mark
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: Row(
                            children: <Widget>[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.tertiary,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                                child: const Text(
                                  '陈笺',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 9),
                              const Expanded(
                                child: Text(
                                  'ChenJian',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),

                        _SidebarNavTile(
                          icon: Icons.description_outlined,
                          label: 'Catatan',
                          selected: c.activeTabIndex == 0,
                          onTap: () => c.setActiveTab(0),
                        ),
                        const SizedBox(height: 4),
                        _SidebarNavTile(
                          icon: c.isVaultUnlocked
                              ? Icons.lock_open_rounded
                              : Icons.shield_outlined,
                          label: 'Ruang Akun',
                          trailingText: c.totalVaultCount > 0
                              ? '${c.totalVaultCount}'
                              : null,
                          selected: c.activeTabIndex == 1,
                          onTap: () => c.setActiveTab(1),
                        ),
                        const SizedBox(height: 4),
                        _SidebarNavTile(
                          icon: Icons.tune_rounded,
                          label: 'Setelan & Sync',
                          selected: c.activeTabIndex == 2,
                          onTap: () => c.setActiveTab(2),
                        ),

                        const Spacer(),

                        // Live Sync Status Pill at Sidebar Footer
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            if (c.isGoogleConnected && !c.isSyncing) {
                              c.syncNow(silent: false);
                            } else {
                              c.setActiveTab(2);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Theme.of(context).colorScheme.outline,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  c.isSyncing
                                      ? Icons.sync_rounded
                                      : (c.isGoogleConnected
                                          ? Icons.cloud_done_outlined
                                          : Icons.cloud_outlined),
                                  size: 16,
                                  color: c.isGoogleConnected
                                      ? Theme.of(context).colorScheme.primary
                                      : Theme.of(
                                          context,
                                        ).colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    c.isSyncing
                                        ? 'Menyinkronkan...'
                                        : (c.isGoogleConnected
                                            ? 'Drive Sync Aktif'
                                            : 'Offline Lokal'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: activeBody),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SidebarNavTile extends StatelessWidget {
  const _SidebarNavTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.trailingText,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? trailingText;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? scheme.primaryContainer : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: <Widget>[
            Icon(
              icon,
              size: 18,
              color: selected ? scheme.primary : scheme.onSurfaceVariant,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
                ),
              ),
            ),
            if (trailingText != null)
              Text(
                trailingText!,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
