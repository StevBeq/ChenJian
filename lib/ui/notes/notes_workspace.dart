import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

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

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openNote(NoteItem note) {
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

  void _createNewNote({required bool checklistMode}) {
    final created = widget.controller.createNote(checklistMode: checklistMode);
    if (!widget.isDesktopSplit) {
      _openNote(created);
    }
  }

  Future<void> _promptNewFolder() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Buat Folder Baru'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Contoh: Kuliah, Proyek, Resep',
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (name != null && name.trim().isNotEmpty) {
      widget.controller.addFolder(name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final notes = c.filteredNotes;
    final selected = c.getNoteById(c.selectedNoteId);

    if (!widget.isDesktopSplit) {
      return Scaffold(
        body: SafeArea(child: _buildListColumn(context, notes)),
        floatingActionButton: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            FloatingActionButton.small(
              heroTag: 'fab_checklist',
              tooltip: 'Buat Checklist',
              backgroundColor: Theme.of(context).colorScheme.surface,
              foregroundColor: Theme.of(context).colorScheme.onSurface,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: BorderSide(color: Theme.of(context).colorScheme.outline),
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
              label: const Text('Catatan'),
            ),
          ],
        ),
      );
    }

    // Desktop Split-Pane (List column + Editor column)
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
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          const ChenJianLogo(size: 84, showWordmark: true),
          const SizedBox(height: 14),
          Text(
            'Pilih catatan di kiri atau buat catatan baru',
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            children: <Widget>[
              FilledButton.icon(
                onPressed: () => _createNewNote(checklistMode: false),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Catatan Baru'),
              ),
              OutlinedButton.icon(
                onPressed: () => _createNewNote(checklistMode: true),
                icon: const Icon(Icons.checklist_rounded, size: 18),
                label: const Text('Checklist Baru'),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Header bar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
          child: Row(
            children: <Widget>[
              if (!widget.isDesktopSplit) ...<Widget>[
                const ChenJianLogo(size: 28, showWordmark: false),
                const SizedBox(width: 10),
              ],
              Text(
                'Catatan',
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
                  tooltip: 'Checklist Baru',
                  icon: const Icon(Icons.checklist_rounded, size: 20),
                  onPressed: () => _createNewNote(checklistMode: true),
                ),
                IconButton(
                  tooltip: 'Catatan Baru',
                  icon: const Icon(Icons.add_box_outlined, size: 20),
                  onPressed: () => _createNewNote(checklistMode: false),
                ),
              ],
              IconButton(
                tooltip: c.isGridMode ? 'Tampilan Daftar' : 'Tampilan Grid',
                icon: Icon(
                  c.isGridMode
                      ? Icons.view_agenda_outlined
                      : Icons.grid_view_rounded,
                  size: 19,
                ),
                onPressed: c.toggleGridMode,
              ),
            ],
          ),
        ),

        // Search input
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            controller: _searchCtrl,
            onChanged: c.setNoteSearchQuery,
            decoration: InputDecoration(
              hintText: 'Cari catatan, isi, atau #tag...',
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

        const SizedBox(height: 10),

        // Scope + Folder + Tag chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: <Widget>[
              _ScopeChip(
                label: 'Semua',
                selected: c.noteScope == NoteFilterScope.all &&
                    c.selectedFolder == null &&
                    c.selectedTag == null,
                onTap: () => c.setNoteFilter(
                  scope: NoteFilterScope.all,
                  clearFolder: true,
                  clearTag: true,
                ),
              ),
              _ScopeChip(
                label: 'Dipin',
                selected: c.noteScope == NoteFilterScope.pinned,
                onTap: () => c.setNoteFilter(scope: NoteFilterScope.pinned),
              ),
              _ScopeChip(
                label: 'Checklist',
                selected: c.noteScope == NoteFilterScope.checklists,
                onTap: () => c.setNoteFilter(scope: NoteFilterScope.checklists),
              ),
              _ScopeChip(
                label: 'Arsip',
                selected: c.noteScope == NoteFilterScope.archived,
                onTap: () => c.setNoteFilter(scope: NoteFilterScope.archived),
              ),
              _ScopeChip(
                label: 'Sampah',
                selected: c.noteScope == NoteFilterScope.trash,
                onTap: () => c.setNoteFilter(scope: NoteFilterScope.trash),
              ),
              Container(
                width: 1,
                height: 18,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                color: theme.colorScheme.outline,
              ),
              ...c.folders.map(
                (folder) => _ScopeChip(
                  label: folder,
                  icon: Icons.folder_outlined,
                  selected: c.selectedFolder == folder,
                  onTap: () => c.setNoteFilter(
                    folder: c.selectedFolder == folder ? null : folder,
                    clearFolder: c.selectedFolder == folder,
                  ),
                ),
              ),
              ActionChip(
                visualDensity: VisualDensity.compact,
                avatar: const Icon(Icons.create_new_folder_outlined, size: 15),
                label: const Text('Folder'),
                onPressed: _promptNewFolder,
              ),
              if (c.allTags.isNotEmpty) ...<Widget>[
                Container(
                  width: 1,
                  height: 18,
                  margin: const EdgeInsets.symmetric(horizontal: 6),
                  color: theme.colorScheme.outline,
                ),
                ...c.allTags.map(
                  (tag) => _ScopeChip(
                    label: '#$tag',
                    selected: c.selectedTag == tag,
                    onTap: () => c.setNoteFilter(
                      tag: c.selectedTag == tag ? null : tag,
                      clearTag: c.selectedTag == tag,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        if (c.noteScope == NoteFilterScope.trash && notes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Otomatis dibersihkan setelah 30 hari.',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: c.emptyTrash,
                  child: const Text('Kosongkan Sampah'),
                ),
              ],
            ),
          ),

        const SizedBox(height: 8),

        // Notes List or Grid
        Expanded(
          child: notes.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      c.noteSearchQuery.isNotEmpty
                          ? 'Tidak ada catatan yang cocok dengan pencarian.'
                          : 'Belum ada catatan di tampilan ini.',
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
                            maxCrossAxisExtent: 220,
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            childAspectRatio: 0.92,
                          ),
                      itemCount: notes.length,
                      itemBuilder: (ctx, i) => _NoteCard(
                        note: notes[i],
                        isSelected:
                            widget.isDesktopSplit &&
                            c.selectedNoteId == notes[i].id,
                        isUnlocked: c.isNoteUnlockedInSession(notes[i].id),
                        onTap: () => _openNote(notes[i]),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 90),
                      itemCount: notes.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) => _NoteCard(
                        note: notes[i],
                        isSelected:
                            widget.isDesktopSplit &&
                            c.selectedNoteId == notes[i].id,
                        isUnlocked: c.isNoteUnlockedInSession(notes[i].id),
                        onTap: () => _openNote(notes[i]),
                      ),
                    ),
        ),
      ],
    );
  }
}

class _ScopeChip extends StatelessWidget {
  const _ScopeChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: ChoiceChip(
        visualDensity: VisualDensity.compact,
        showCheckmark: false,
        avatar: icon != null ? Icon(icon, size: 14) : null,
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.isSelected,
    required this.isUnlocked,
    required this.onTap,
  });

  final NoteItem note;
  final bool isSelected;
  final bool isUnlocked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = ChenJianColors.resolveNoteCardBg(note.tintKey, isDark);
    final dateStr = DateFormat('dd MMM').format(
      DateTime.fromMillisecondsSinceEpoch(note.updatedAtMs),
    );

    final masked = note.isLocked && !isUnlocked;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? theme.colorScheme.primary
                : theme.colorScheme.outline,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    note.title.trim().isEmpty ? 'Tanpa Judul' : note.title,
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
                  ? 'Isi terenkripsi — ketuk untuk membuka kunci'
                  : (note.previewText.isEmpty
                      ? 'Belum ada isi...'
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
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Text(
                  dateStr,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '• ${note.folder}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: theme.colorScheme.onSurfaceVariant,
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
                const Spacer(),
                if (note.tags.isNotEmpty)
                  Flexible(
                    child: Text(
                      note.tags.take(2).map((t) => '#$t').join(' '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
