import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_strings.dart';
import '../../models/note_model.dart';
import '../../state/app_controller.dart';
import '../theme/chenjian_theme.dart';
import '../widgets/chenjian_logo.dart';
import 'note_editor_pane.dart';

class NotesWorkspace extends StatefulWidget {
  const NotesWorkspace({
    super.key,
    required this.controller,
    required this.isDesktopSplit,
  });

  final AppController controller;
  final bool isDesktopSplit;

  @override
  State<NotesWorkspace> createState() => _NotesWorkspaceState();
}

class _NotesWorkspaceState extends State<NotesWorkspace> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _selectionMode = false;
  final Set<String> _selectedIds = <String>{};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openNote(NoteItem note) {
    if (_selectionMode) {
      _toggleSelectId(note.id);
      return;
    }
    widget.controller.selectNote(note.id);
    if (!widget.isDesktopSplit) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ListenableBuilder(
            listenable: widget.controller,
            builder: (ctx, _) {
              final fresh = widget.controller.getNoteById(note.id) ?? note;
              return NoteEditorPane(
                controller: widget.controller,
                note: fresh,
                isMobileFullScreen: true,
              );
            },
          ),
        ),
      );
    }
  }

  void _enterSelectionWith(String id) {
    setState(() {
      _selectionMode = true;
      _selectedIds.add(id);
    });
  }

  void _toggleSelectionMode() {
    setState(() {
      _selectionMode = !_selectionMode;
      if (!_selectionMode) _selectedIds.clear();
    });
  }

  void _toggleSelectId(String id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectedIds.add(id);
      }
    });
  }

  void _exitSelection() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _createNewNote({required bool checklistMode}) {
    _exitSelection();
    final created = widget.controller.createNote(checklistMode: checklistMode);
    if (!widget.isDesktopSplit) {
      _openNote(created);
    }
  }

  Future<void> _promptNewFolder() async {
    final s = widget.controller.s;
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.newFolder),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(hintText: s.folderHint),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: Text(s.save),
          ),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      widget.controller.addFolder(name);
    }
  }

  Future<void> _batchMoveFolder() async {
    final c = widget.controller;
    final s = c.s;
    final target = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(s.moveFolder),
        children: c.folders
            .map(
              (f) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, f),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.folder_outlined, size: 18),
                    const SizedBox(width: 10),
                    Text(f),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
    if (target == null) return;
    await c.batchMoveToFolder(_selectedIds, target);
    _exitSelection();
  }

  Future<void> _batchDelete() async {
    final c = widget.controller;
    final s = c.s;
    final inTrash = c.noteScope == NoteFilterScope.trash;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(inTrash ? s.deletePermanent : s.delete),
        content: Text(s.confirmDeleteBatch(_selectedIds.length, inTrash)),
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
    if (inTrash) {
      await c.batchDeletePermanently(_selectedIds);
    } else {
      await c.batchMoveToTrash(_selectedIds);
    }
    _exitSelection();
  }

  String _scopeLabel(NoteFilterScope scope, AppStrings s) {
    return switch (scope) {
      NoteFilterScope.all => s.scopeAll,
      NoteFilterScope.pinned => s.scopePinned,
      NoteFilterScope.checklists => s.scopeChecklists,
      NoteFilterScope.archived => s.scopeArchived,
      NoteFilterScope.trash => s.scopeTrash,
    };
  }

  bool get _hasActiveFilters {
    final c = widget.controller;
    return c.noteScope != NoteFilterScope.all ||
        c.selectedFolder != null ||
        c.selectedTag != null;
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
                  s.filterTitle,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                if (_hasActiveFilters)
                  TextButton(
                    onPressed: () {
                      c.setNoteFilter(
                        scope: NoteFilterScope.all,
                        clearFolder: true,
                        clearTag: true,
                      );
                      setModal(() {});
                    },
                    child: Text(s.reset),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              s.viewSection,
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
              children: NoteFilterScope.values.map((scope) {
                return ChoiceChip(
                  showCheckmark: false,
                  label: Text(_scopeLabel(scope, s)),
                  selected: c.noteScope == scope,
                  onSelected: (_) {
                    c.setNoteFilter(scope: scope);
                    setModal(() {});
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Text(
                  s.folderSection,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () async {
                    await _promptNewFolder();
                    setModal(() {});
                  },
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: Text(s.newFolder),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: c.folders.map((folder) {
                final selected = c.selectedFolder == folder;
                return InputChip(
                  avatar: const Icon(Icons.folder_outlined, size: 15),
                  label: Text(folder),
                  selected: selected,
                  onSelected: (_) {
                    c.setNoteFilter(
                      folder: selected ? null : folder,
                      clearFolder: selected,
                    );
                    setModal(() {});
                  },
                  onDeleted: folder == 'Umum'
                      ? null
                      : () {
                          c.removeFolder(folder);
                          setModal(() {});
                        },
                );
              }).toList(),
            ),
            if (c.allTags.isNotEmpty) ...<Widget>[
              const SizedBox(height: 16),
              Text(
                s.tagSection,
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
                children: c.allTags.map((tag) {
                  final selected = c.selectedTag == tag;
                  return ChoiceChip(
                    showCheckmark: false,
                    label: Text('#$tag'),
                    selected: selected,
                    onSelected: (_) {
                      c.setNoteFilter(
                        tag: selected ? null : tag,
                        clearTag: selected,
                      );
                      setModal(() {});
                    },
                  );
                }).toList(),
              ),
            ],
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
        builder: (ctx) => SafeArea(
          child: StatefulBuilder(builder: buildBody),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final notes = c.filteredNotes;
    final selected = c.getNoteById(c.selectedNoteId);
    final s = c.s;

    if (!widget.isDesktopSplit) {
      return Scaffold(
        body: SafeArea(child: _buildListColumn(context, notes)),
        floatingActionButton: _selectionMode
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  FloatingActionButton.small(
                    heroTag: 'fab_checklist',
                    tooltip: s.newChecklist,
                    backgroundColor: Theme.of(context).colorScheme.surface,
                    foregroundColor: Theme.of(context).colorScheme.onSurface,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                    ),
                    onPressed: () => _createNewNote(checklistMode: true),
                    child: const Icon(Icons.checklist_rounded, size: 20),
                  ),
                  const SizedBox(height: 10),
                  FloatingActionButton.extended(
                    heroTag: 'fab_note',
                    elevation: 0,
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    onPressed: () => _createNewNote(checklistMode: false),
                    icon: const Icon(Icons.add_rounded, size: 20),
                    label: Text(s.newNote),
                  ),
                ],
              ),
      );
    }

    return Row(
      children: <Widget>[
        SizedBox(
          width: 370,
          child: Container(
            decoration: BoxDecoration(
              border: Border(
                right: BorderSide(color: Theme.of(context).colorScheme.outline),
              ),
            ),
            child: _buildListColumn(context, notes),
          ),
        ),
        Expanded(
          child: selected != null
              ? NoteEditorPane(
                  controller: c,
                  note: selected,
                  isMobileFullScreen: false,
                )
              : _buildEmptyEditorPlaceholder(context),
        ),
      ],
    );
  }

  Widget _buildEmptyEditorPlaceholder(BuildContext context) {
    final theme = Theme.of(context);
    final s = widget.controller.s;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const ChenJianLogo(size: 84, showWordmark: true),
          const SizedBox(height: 14),
          Text(
            s.selectPrompt,
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            children: <Widget>[
              FilledButton.icon(
                onPressed: () => _createNewNote(checklistMode: false),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(s.newNote),
              ),
              OutlinedButton.icon(
                onPressed: () => _createNewNote(checklistMode: true),
                icon: const Icon(Icons.checklist_rounded, size: 18),
                label: Text(s.newChecklist),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildListColumn(BuildContext context, List<NoteItem> notes) {
    final theme = Theme.of(context);
    final c = widget.controller;
    final s = c.s;
    final inTrash = c.noteScope == NoteFilterScope.trash;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Header or Contextual Batch Selection Bar
        if (_selectionMode)
          Container(
            padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
              border: Border(
                bottom: BorderSide(color: theme.colorScheme.outline),
              ),
            ),
            child: Column(
              children: <Widget>[
                Row(
                  children: <Widget>[
                    IconButton(
                      tooltip: s.close,
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: _exitSelection,
                    ),
                    Expanded(
                      child: Text(
                        s.selectedCount(_selectedIds.length),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        setState(() {
                          if (_selectedIds.length == notes.length) {
                            _selectedIds.clear();
                            _selectionMode = false;
                          } else {
                            _selectedIds
                              ..clear()
                              ..addAll(notes.map((n) => n.id));
                          }
                        });
                      },
                      child: Text(s.selectAll),
                    ),
                  ],
                ),
                if (_selectedIds.isNotEmpty)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        if (!inTrash) ...<Widget>[
                          _BatchBtn(
                            icon: Icons.push_pin_outlined,
                            label: s.pin,
                            onTap: () async {
                              await c.batchTogglePin(_selectedIds);
                              _exitSelection();
                            },
                          ),
                          _BatchBtn(
                            icon: Icons.drive_file_move_outlined,
                            label: s.moveFolder,
                            onTap: _batchMoveFolder,
                          ),
                          _BatchBtn(
                            icon: c.noteScope == NoteFilterScope.archived
                                ? Icons.unarchive_outlined
                                : Icons.archive_outlined,
                            label: c.noteScope == NoteFilterScope.archived
                                ? s.unarchive
                                : s.archive,
                            onTap: () async {
                              await c.batchArchive(
                                _selectedIds,
                                archive: c.noteScope != NoteFilterScope.archived,
                              );
                              _exitSelection();
                            },
                          ),
                        ] else
                          _BatchBtn(
                            icon: Icons.restore_rounded,
                            label: s.restore,
                            onTap: () async {
                              for (final id in _selectedIds.toList()) {
                                final note = c.getNoteById(id);
                                if (note != null) {
                                  await c.restoreFromTrash(note);
                                }
                              }
                              _exitSelection();
                            },
                          ),
                        _BatchBtn(
                          icon: Icons.delete_outline_rounded,
                          label: s.delete,
                          isDanger: true,
                          onTap: _batchDelete,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 10, 8),
            child: Row(
              children: <Widget>[
                if (!widget.isDesktopSplit) ...<Widget>[
                  const ChenJianLogo(size: 28, showWordmark: false),
                  const SizedBox(width: 10),
                ],
                Text(
                  s.navNotes,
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
                    '${notes.length}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const Spacer(),
                if (widget.isDesktopSplit) ...<Widget>[
                  IconButton(
                    tooltip: s.newChecklist,
                    icon: const Icon(Icons.checklist_rounded, size: 20),
                    onPressed: () => _createNewNote(checklistMode: true),
                  ),
                  IconButton(
                    tooltip: s.newNote,
                    icon: const Icon(Icons.add_box_outlined, size: 20),
                    onPressed: () => _createNewNote(checklistMode: false),
                  ),
                ],
                Stack(
                  children: <Widget>[
                    IconButton(
                      tooltip: s.filter,
                      icon: Icon(
                        _hasActiveFilters
                            ? Icons.filter_alt_rounded
                            : Icons.filter_alt_outlined,
                        size: 20,
                        color: _hasActiveFilters
                            ? theme.colorScheme.primary
                            : null,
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
                  tooltip: c.isGridMode ? s.viewList : s.viewGrid,
                  icon: Icon(
                    c.isGridMode
                        ? Icons.view_agenda_outlined
                        : Icons.grid_view_rounded,
                    size: 19,
                  ),
                  onPressed: c.toggleGridMode,
                ),
                IconButton(
                  tooltip: s.edit,
                  icon: const Icon(Icons.checklist_rtl_rounded, size: 20),
                  onPressed: notes.isEmpty ? null : _toggleSelectionMode,
                ),
              ],
            ),
          ),

        // Search input
        if (!_selectionMode)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _searchCtrl,
              onChanged: c.setNoteSearchQuery,
              decoration: InputDecoration(
                hintText: s.searchNotesHint,
                prefixIcon: const Icon(Icons.search_rounded, size: 19),
                suffixIcon: c.noteSearchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 17),
                        onPressed: () {
                          _searchCtrl.clear();
                          c.setNoteSearchQuery('');
                        },
                      )
                    : null,
              ),
            ),
          ),

        // Active filter summary pills (shown ONLY when filtered)
        if (_hasActiveFilters && !_selectionMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                if (c.noteScope != NoteFilterScope.all)
                  InputChip(
                    visualDensity: VisualDensity.compact,
                    label: Text(_scopeLabel(c.noteScope, s)),
                    onDeleted: () => c.setNoteFilter(scope: NoteFilterScope.all),
                  ),
                if (c.selectedFolder != null)
                  InputChip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.folder_outlined, size: 14),
                    label: Text(c.selectedFolder!),
                    onDeleted: () => c.setNoteFilter(clearFolder: true),
                  ),
                if (c.selectedTag != null)
                  InputChip(
                    visualDensity: VisualDensity.compact,
                    label: Text('#${c.selectedTag!}'),
                    onDeleted: () => c.setNoteFilter(clearTag: true),
                  ),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () => c.setNoteFilter(
                    scope: NoteFilterScope.all,
                    clearFolder: true,
                    clearTag: true,
                  ),
                  child: Text(s.reset, style: const TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),

        if (inTrash && notes.isNotEmpty && !_selectionMode)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    s.trashAutoNote,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: c.emptyTrash,
                  child: Text(s.emptyTrash),
                ),
              ],
            ),
          ),

        const SizedBox(height: 10),

        // Notes List or Grid
        Expanded(
          child: notes.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      c.noteSearchQuery.isNotEmpty || _hasActiveFilters
                          ? s.noMatchingNotes
                          : s.emptyNotes,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                )
              : c.isGridMode
                  ? GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                      gridDelegate:
                          const SliverGridDelegateWithMaxCrossAxisExtent(
                            maxCrossAxisExtent: 225,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.86,
                          ),
                      itemCount: notes.length,
                      itemBuilder: (ctx, i) => _NoteCard(
                        note: notes[i],
                        strings: s,
                        selectionMode: _selectionMode,
                        isChecked: _selectedIds.contains(notes[i].id),
                        isSelected:
                            widget.isDesktopSplit &&
                            !_selectionMode &&
                            c.selectedNoteId == notes[i].id,
                        isUnlocked: c.isNoteUnlockedInSession(notes[i].id),
                        onTap: () => _openNote(notes[i]),
                        onLongPress: () => _enterSelectionWith(notes[i].id),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                      itemCount: notes.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) => _NoteCard(
                        note: notes[i],
                        strings: s,
                        selectionMode: _selectionMode,
                        isChecked: _selectedIds.contains(notes[i].id),
                        isSelected:
                            widget.isDesktopSplit &&
                            !_selectionMode &&
                            c.selectedNoteId == notes[i].id,
                        isUnlocked: c.isNoteUnlockedInSession(notes[i].id),
                        onTap: () => _openNote(notes[i]),
                        onLongPress: () => _enterSelectionWith(notes[i].id),
                      ),
                    ),
        ),
      ],
    );
  }
}

class _BatchBtn extends StatelessWidget {
  const _BatchBtn({
    required this.icon,
    required this.label,
    required this.onTap,
    this.isDanger = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    final color = isDanger
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: TextButton.icon(
        style: TextButton.styleFrom(
          foregroundColor: color,
          visualDensity: VisualDensity.compact,
        ),
        onPressed: onTap,
        icon: Icon(icon, size: 17),
        label: Text(label, style: const TextStyle(fontSize: 12.5)),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.strings,
    required this.selectionMode,
    required this.isChecked,
    required this.isSelected,
    required this.isUnlocked,
    required this.onTap,
    required this.onLongPress,
  });

  final NoteItem note;
  final AppStrings strings;
  final bool selectionMode;
  final bool isChecked;
  final bool isSelected;
  final bool isUnlocked;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = ChenJianColors.resolveNoteCardBg(note.tintKey, isDark);
    final dateStr = DateFormat('dd MMM').format(
      DateTime.fromMillisecondsSinceEpoch(note.updatedAtMs),
    );

    final masked = note.isLocked && !isUnlocked;
    final highlighted = isChecked || isSelected;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: highlighted
                ? theme.colorScheme.primary
                : theme.colorScheme.outline,
            width: highlighted ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                if (selectionMode)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Icon(
                      isChecked
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      size: 18,
                      color: isChecked
                          ? theme.colorScheme.primary
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                Expanded(
                  child: Text(
                    note.title.trim().isEmpty ? strings.untitled : note.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                if (note.isLocked)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Icon(
                      Icons.lock_outline_rounded,
                      size: 15,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                if (note.isPinned)
                  Padding(
                    padding: const EdgeInsets.only(left: 6),
                    child: Icon(
                      Icons.push_pin_rounded,
                      size: 15,
                      color: theme.colorScheme.tertiary,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              masked
                  ? strings.lockedPreview
                  : (note.previewText.isEmpty
                      ? strings.emptyPreview
                      : note.previewText),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                fontStyle: masked ? FontStyle.italic : FontStyle.normal,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            // Dedicated tag pill strip (always clearly visible in BOTH List and Grid mode!)
            if (note.tags.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: note.tags.take(3).map((tag) {
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer.withValues(
                        alpha: 0.65,
                      ),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(
                      '#$tag',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Text(
                  dateStr,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    '• ${note.folder}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                if (note.checklist.isNotEmpty && !masked) ...<Widget>[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.check_box_outlined,
                    size: 13,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${note.completedChecklistCount}/${note.checklist.length}',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
