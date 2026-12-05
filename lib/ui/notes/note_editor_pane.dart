import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_strings.dart';
import '../../core/hlc.dart';
import '../../core/platform_security.dart';
import '../../models/note_model.dart';
import '../../state/app_controller.dart';
import '../theme/chenjian_theme.dart';
import '../vault/vault_gate_view.dart';

class NoteEditorPane extends StatefulWidget {
  const NoteEditorPane({
    super.key,
    required this.controller,
    required this.note,
    this.isMobileFullScreen = false,
  });

  final AppController controller;
  final NoteItem note;
  final bool isMobileFullScreen;

  @override
  State<NoteEditorPane> createState() => _NoteEditorPaneState();
}

class _NoteEditorPaneState extends State<NoteEditorPane> {
  late TextEditingController _titleCtrl;
  late TextEditingController _bodyCtrl;
  final TextEditingController _newCheckCtrl = TextEditingController();
  final FocusNode _newCheckFocus = FocusNode();

  late List<ChecklistEntry> _checklist;
  late bool _isChecklistMode;
  late String _folder;
  late List<String> _tags;
  late String _tintKey;
  late bool _isPinned;
  late bool _isArchived;
  bool _previewFormatted = false;

  Timer? _autosaveTimer;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _syncFromWidget(widget.note);
  }

  @override
  void didUpdateWidget(covariant NoteEditorPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.note.id != widget.note.id ||
        (oldWidget.note.isLocked != widget.note.isLocked) ||
        (oldWidget.note.body.isEmpty && widget.note.body.isNotEmpty)) {
      _flushSaveNow();
      _syncFromWidget(widget.note);
    }
  }

  void _syncFromWidget(NoteItem n) {
    _titleCtrl = TextEditingController(text: n.title);
    _bodyCtrl = TextEditingController(text: n.body);
    _checklist = List<ChecklistEntry>.from(n.checklist);
    _isChecklistMode = n.isChecklistMode;
    _folder = n.folder;
    _tags = List<String>.from(n.tags);
    _tintKey = n.tintKey;
    _isPinned = n.isPinned;
    _isArchived = n.isArchived;
    _dirty = false;
  }

  @override
  void dispose() {
    _autosaveTimer?.cancel();
    if (_dirty) {
      _persist(recordRevision: true);
    }
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    _newCheckCtrl.dispose();
    _newCheckFocus.dispose();
    super.dispose();
  }

  void _scheduleAutosave() {
    _dirty = true;
    _autosaveTimer?.cancel();
    _autosaveTimer = Timer(const Duration(milliseconds: 550), () {
      _persist(recordRevision: false);
    });
  }

  void _flushSaveNow() {
    _autosaveTimer?.cancel();
    if (_dirty) {
      _persist(recordRevision: true);
    }
  }

  Future<void> _persist({required bool recordRevision}) async {
    _dirty = false;
    final current = widget.controller.getNoteById(widget.note.id) ?? widget.note;
    final updated = current.copyWith(
      title: _titleCtrl.text,
      body: _bodyCtrl.text,
      checklist: _checklist,
      isChecklistMode: _isChecklistMode,
      folder: _folder,
      tags: _tags,
      tintKey: _tintKey,
      isPinned: _isPinned,
      isArchived: _isArchived,
    );
    await widget.controller.saveNote(updated, recordRevision: recordRevision);
  }

  void _applyInlineWrap(String left, [String? right]) {
    final sel = _bodyCtrl.selection;
    final text = _bodyCtrl.text;
    final closing = right ?? left;
    if (!sel.isValid) {
      _bodyCtrl.text = '$text$left$closing';
      _scheduleAutosave();
      return;
    }
    final selected = sel.textInside(text);
    final replacement = '$left$selected$closing';
    _bodyCtrl.value = TextEditingValue(
      text: text.replaceRange(sel.start, sel.end, replacement),
      selection: TextSelection.collapsed(
        offset: sel.start + left.length + selected.length,
      ),
    );
    _scheduleAutosave();
  }

  void _insertBlockPrefix(String prefix) {
    final sel = _bodyCtrl.selection;
    final text = _bodyCtrl.text;
    final pos = sel.isValid ? sel.start : text.length;
    final lineStart = pos == 0 ? 0 : text.lastIndexOf('\n', pos - 1) + 1;
    final newText = text.replaceRange(lineStart, lineStart, prefix);
    _bodyCtrl.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: pos + prefix.length),
    );
    _scheduleAutosave();
  }

  void _insertTextAtCursor(String snippet, {int cursorShift = 0}) {
    final sel = _bodyCtrl.selection;
    final text = _bodyCtrl.text;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final newText = text.replaceRange(start, end, snippet);
    final cursor = (start + snippet.length + cursorShift).clamp(0, newText.length);
    _bodyCtrl.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor),
    );
    _scheduleAutosave();
  }

  void _insertCodeBlock() {
    final sel = _bodyCtrl.selection;
    final text = _bodyCtrl.text;
    final selected = sel.isValid ? sel.textInside(text) : '';
    final content = selected.isEmpty ? '' : selected;
    final block = '\n```\n$content\n```\n';
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    _bodyCtrl.value = TextEditingValue(
      text: text.replaceRange(start, end, block),
      selection: TextSelection.collapsed(offset: start + 5),
    );
    _scheduleAutosave();
  }

  void _insertChecklistBlock() {
    if (!_isChecklistMode && _checklist.isEmpty) {
      setState(() {
        _isChecklistMode = true;
        _checklist.add(ChecklistEntry(id: IdGenerator.newId(), text: ''));
      });
      _scheduleAutosave();
      _newCheckFocus.requestFocus();
    } else {
      _insertBlockPrefix('- [ ] ');
    }
  }

  Future<void> _showInsertTableDialog() async {
    final s = widget.controller.s;
    int rows = 3;
    int cols = 3;

    final result = await showDialog<({int rows, int cols})>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModal) => AlertDialog(
          title: Text(s.tableSizeTitle),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <(int, int)>[
                    (2, 2),
                    (3, 3),
                    (4, 3),
                    (4, 4),
                  ].map((preset) {
                    final active = rows == preset.$1 && cols == preset.$2;
                    return ChoiceChip(
                      showCheckmark: false,
                      label: Text('${preset.$1} × ${preset.$2}'),
                      selected: active,
                      onSelected: (_) => setModal(() {
                        rows = preset.$1;
                        cols = preset.$2;
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: rows,
                        decoration: InputDecoration(labelText: s.rowsLabel),
                        items: <int>[2, 3, 4, 5, 6, 8]
                            .map((v) => DropdownMenuItem<int>(
                                  value: v,
                                  child: Text('$v'),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModal(() => rows = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: cols,
                        decoration: InputDecoration(labelText: s.colsLabel),
                        items: <int>[2, 3, 4, 5, 6]
                            .map((v) => DropdownMenuItem<int>(
                                  value: v,
                                  child: Text('$v'),
                                ))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setModal(() => cols = v);
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, (rows: rows, cols: cols)),
              child: Text(s.insert),
            ),
          ],
        ),
      ),
    );

    if (result == null) return;
    final header = '| ${List<String>.generate(result.cols, (i) => 'Col ${i + 1}').join(' | ')} |';
    final sep = '| ${List<String>.filled(result.cols, '---').join(' | ')} |';
    final bodyRows = List<String>.generate(
      (result.rows - 1).clamp(1, 12),
      (_) => '| ${List<String>.filled(result.cols, '   ').join(' | ')} |',
    ).join('\n');
    final tableMd = '\n$header\n$sep\n$bodyRows\n';
    _insertTextAtCursor(tableMd);
  }

  void _toggleInlineChecklistLine(int lineIndex) {
    final lines = _bodyCtrl.text.split('\n');
    if (lineIndex < 0 || lineIndex >= lines.length) return;
    final line = lines[lineIndex];
    if (line.startsWith('- [ ] ')) {
      lines[lineIndex] = '- [x] ${line.substring(6)}';
    } else if (line.startsWith('- [x] ') || line.startsWith('- [X] ')) {
      lines[lineIndex] = '- [ ] ${line.substring(6)}';
    } else {
      return;
    }
    setState(() {
      _bodyCtrl.text = lines.join('\n');
    });
    _scheduleAutosave();
  }

  void _addChecklistItem([String? raw]) {
    final val = (raw ?? _newCheckCtrl.text).trim();
    if (val.isEmpty) return;
    setState(() {
      _checklist.add(ChecklistEntry(id: IdGenerator.newId(), text: val));
      _newCheckCtrl.clear();
    });
    _scheduleAutosave();
    _newCheckFocus.requestFocus();
  }

  List<ChecklistEntry> get _displayChecklist {
    if (!widget.controller.autoSortChecklist) return _checklist;
    final pending = _checklist.where((e) => !e.done).toList();
    final completed = _checklist.where((e) => e.done).toList();
    return <ChecklistEntry>[...pending, ...completed];
  }

  Future<void> _handleToggleLock() async {
    final s = widget.controller.s;
    if (!widget.controller.isVaultUnlocked) {
      final unlocked = await showVaultUnlockDialog(context, widget.controller);
      if (!unlocked || !mounted) return;
    }
    await _persist(recordRevision: false);
    final fresh = widget.controller.getNoteById(widget.note.id);
    if (fresh == null) return;
    final ok = await widget.controller.toggleNoteLock(fresh);
    if (!mounted) return;
    if (ok) {
      final reloaded = widget.controller.getNoteById(widget.note.id);
      if (reloaded != null) {
        setState(() => _syncFromWidget(reloaded));
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            reloaded?.isLocked == true ? s.noteLockedSnack : s.noteUnlockedSnack,
          ),
        ),
      );
    }
  }

  Future<void> _promptAddTag() async {
    final s = widget.controller.s;
    final tagCtrl = TextEditingController();
    final added = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.addTag),
        content: TextField(
          controller: tagCtrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: s.tagHint,
            prefixText: '#',
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, tagCtrl.text),
            child: Text(s.add),
          ),
        ],
      ),
    );
    if (added == null) return;
    final clean = added.trim().replaceAll('#', '').toLowerCase();
    if (clean.isEmpty || _tags.contains(clean)) return;
    setState(() => _tags.add(clean));
    _scheduleAutosave();
  }

  Future<void> _pickFolderDialog() async {
    final s = widget.controller.s;
    final chosen = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(s.folderSection),
        children: widget.controller.folders
            .map(
              (f) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, f),
                child: Row(
                  children: <Widget>[
                    Icon(
                      f == _folder ? Icons.folder_rounded : Icons.folder_outlined,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      f,
                      style: TextStyle(
                        fontWeight:
                            f == _folder ? FontWeight.w700 : FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
    if (chosen != null) {
      setState(() => _folder = chosen);
      _scheduleAutosave();
    }
  }

  void _pickPaperTintSheet() {
    final s = widget.controller.s;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                s.paperColor,
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: ChenJianColors.noteTints.entries.map((entry) {
                  final selected = _tintKey == entry.key;
                  return ChoiceChip(
                    showCheckmark: false,
                    selected: selected,
                    avatar: CircleAvatar(
                      backgroundColor: entry.value.dot.withValues(alpha: 0.55),
                      radius: 8,
                    ),
                    label: Text(entry.value.label),
                    onSelected: (_) {
                      setState(() => _tintKey = entry.key);
                      _scheduleAutosave();
                      Navigator.pop(ctx);
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRevisionsSheet() {
    final revs = widget.note.revisions;
    final s = widget.controller.s;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final fmt = DateFormat('dd MMM yyyy, HH:mm');
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${s.revisions} (${revs.length})',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                if (revs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(s.noRevisions),
                  )
                else
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: revs.length,
                      separatorBuilder: (_, _) => const Divider(height: 16),
                      itemBuilder: (_, i) {
                        final r = revs[i];
                        final dt = DateTime.fromMillisecondsSinceEpoch(r.savedAtMs);
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            r.title.isEmpty ? s.untitled : r.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${fmt.format(dt)}\n${r.body}',
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: OutlinedButton(
                            onPressed: () {
                              setState(() {
                                _titleCtrl.text = r.title;
                                _bodyCtrl.text = r.body;
                              });
                              _scheduleAutosave();
                              Navigator.pop(ctx);
                            },
                            child: Text(s.restore),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = widget.controller.s;
    final isDark = theme.brightness == Brightness.dark;
    final bg = ChenJianColors.resolveNoteCardBg(_tintKey, isDark);
    final lockedAndSealed =
        widget.note.isLocked &&
        !widget.controller.isNoteUnlockedInSession(widget.note.id);

    if (lockedAndSealed) {
      return Scaffold(
        backgroundColor: bg,
        appBar: widget.isMobileFullScreen
            ? AppBar(backgroundColor: bg, title: Text(widget.note.title))
            : null,
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 40,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    widget.note.title.isEmpty
                        ? s.lockedNoteTitle
                        : widget.note.title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: () async {
                      final ok = await showVaultUnlockDialog(
                        context,
                        widget.controller,
                      );
                      if (ok && mounted) {
                        final fresh =
                            widget.controller.getNoteById(widget.note.id);
                        if (fresh != null) {
                          setState(() => _syncFromWidget(fresh));
                        }
                      }
                    },
                    icon: const Icon(Icons.key_rounded, size: 18),
                    label: Text(s.openLockBtn),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final fmtDate = DateFormat('dd MMM yyyy • HH:mm')
        .format(DateTime.fromMillisecondsSinceEpoch(widget.note.updatedAtMs));

    return Scaffold(
      backgroundColor: bg,
      // Clean uncluttered AppBar: ONLY Back (mobile), Read/Edit toggle, and More Menu
      appBar: AppBar(
        backgroundColor: bg,
        leading: widget.isMobileFullScreen
            ? IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: () {
                  _flushSaveNow();
                  Navigator.of(context).pop();
                },
              )
            : null,
        automaticallyImplyLeading: false,
        actions: <Widget>[
          if (!widget.note.isTrashed)
            TextButton.icon(
              onPressed: () {
                _flushSaveNow();
                setState(() => _previewFormatted = !_previewFormatted);
              },
              icon: Icon(
                _previewFormatted
                    ? Icons.edit_outlined
                    : Icons.chrome_reader_mode_outlined,
                size: 18,
              ),
              label: Text(
                _previewFormatted ? s.editMode : s.readMode,
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              ),
            ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (action) async {
              switch (action) {
                case 'pin':
                  setState(() => _isPinned = !_isPinned);
                  _scheduleAutosave();
                case 'folder':
                  await _pickFolderDialog();
                case 'tint':
                  _pickPaperTintSheet();
                case 'lock':
                  await _handleToggleLock();
                case 'archive':
                  setState(() => _isArchived = !_isArchived);
                  await _persist(recordRevision: false);
                case 'revisions':
                  _showRevisionsSheet();
                case 'copy':
                  await PlatformSecurity.copyPlain(
                    '${_titleCtrl.text}\n\n${_bodyCtrl.text}'.trim(),
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(s.copiedNote)),
                    );
                  }
                case 'trash':
                  await widget.controller.moveToTrash(widget.note);
                  if (widget.isMobileFullScreen && context.mounted) {
                    Navigator.of(context).pop();
                  }
                case 'restore':
                  await widget.controller.restoreFromTrash(widget.note);
                case 'delete_forever':
                  await widget.controller.deleteNotePermanently(widget.note.id);
                  if (widget.isMobileFullScreen && context.mounted) {
                    Navigator.of(context).pop();
                  }
              }
            },
            itemBuilder: (_) {
              if (widget.note.isTrashed) {
                return <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(value: 'restore', child: Text(s.restore)),
                  PopupMenuItem<String>(
                    value: 'delete_forever',
                    child: Text(s.deletePermanent),
                  ),
                ];
              }
              return <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  value: 'pin',
                  child: Text(_isPinned ? s.unpin : s.pin),
                ),
                PopupMenuItem<String>(
                  value: 'folder',
                  child: Text('${s.folderSection}: $_folder'),
                ),
                PopupMenuItem<String>(
                  value: 'tint',
                  child: Text(s.paperColor),
                ),
                PopupMenuItem<String>(
                  value: 'lock',
                  child: Text(
                    widget.note.isLocked ? s.unlockNote : s.lockNote,
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'archive',
                  child: Text(_isArchived ? s.unarchive : s.archive),
                ),
                PopupMenuItem<String>(
                  value: 'revisions',
                  child: Text(s.revisions),
                ),
                PopupMenuItem<String>(
                  value: 'copy',
                  child: Text(s.copy),
                ),
                const PopupMenuDivider(),
                PopupMenuItem<String>(
                  value: 'trash',
                  child: Text(s.moveToTrash),
                ),
              ];
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: <Widget>[
          // Clean Single-Row Insert & Format Toolbar
          if (!_previewFormatted && !widget.note.isTrashed)
            Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: theme.colorScheme.outline),
                  bottom: BorderSide(color: theme.colorScheme.outline),
                ),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: <Widget>[
                    // + Insert Menu (Checklist, Table, Code, Quote, Divider, Date)
                    PopupMenuButton<String>(
                      tooltip: s.insert,
                      onSelected: (what) {
                        switch (what) {
                          case 'checklist':
                            _insertChecklistBlock();
                          case 'table':
                            _showInsertTableDialog();
                          case 'code':
                            _insertCodeBlock();
                          case 'quote':
                            _insertBlockPrefix('> ');
                          case 'divider':
                            _insertTextAtCursor('\n---\n');
                          case 'timestamp':
                            final stamp = DateFormat('dd MMM yyyy HH:mm')
                                .format(DateTime.now());
                            _insertTextAtCursor(stamp);
                        }
                      },
                      itemBuilder: (_) => <PopupMenuEntry<String>>[
                        PopupMenuItem<String>(
                          value: 'checklist',
                          child: Row(
                            children: <Widget>[
                              const Icon(Icons.check_box_outlined, size: 18),
                              const SizedBox(width: 10),
                              Text(s.insertChecklist),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'table',
                          child: Row(
                            children: <Widget>[
                              const Icon(Icons.table_chart_outlined, size: 18),
                              const SizedBox(width: 10),
                              Text(s.insertTable),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'code',
                          child: Row(
                            children: <Widget>[
                              const Icon(Icons.code_rounded, size: 18),
                              const SizedBox(width: 10),
                              Text(s.insertCode),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'quote',
                          child: Row(
                            children: <Widget>[
                              const Icon(Icons.format_quote_rounded, size: 18),
                              const SizedBox(width: 10),
                              Text(s.insertQuote),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'divider',
                          child: Row(
                            children: <Widget>[
                              const Icon(Icons.horizontal_rule_rounded, size: 18),
                              const SizedBox(width: 10),
                              Text(s.insertDivider),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'timestamp',
                          child: Row(
                            children: <Widget>[
                              const Icon(Icons.schedule_rounded, size: 18),
                              const SizedBox(width: 10),
                              Text(s.insertTimestamp),
                            ],
                          ),
                        ),
                      ],
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        margin: const EdgeInsets.only(right: 8),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.add_rounded,
                              size: 16,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              s.insert,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _FormatBtn(
                      icon: Icons.check_box_outlined,
                      tooltip: s.insertChecklist,
                      onTap: _insertChecklistBlock,
                    ),
                    _FormatBtn(
                      icon: Icons.table_chart_outlined,
                      tooltip: s.insertTable,
                      onTap: _showInsertTableDialog,
                    ),
                    _FormatBtn(
                      label: 'H',
                      bold: true,
                      tooltip: 'Heading',
                      onTap: () => _insertBlockPrefix('## '),
                    ),
                    _FormatBtn(
                      label: 'B',
                      bold: true,
                      tooltip: 'Bold',
                      onTap: () => _applyInlineWrap('**'),
                    ),
                    _FormatBtn(
                      label: 'I',
                      italic: true,
                      tooltip: 'Italic',
                      onTap: () => _applyInlineWrap('*'),
                    ),
                    _FormatBtn(
                      label: '==',
                      tooltip: 'Highlight',
                      onTap: () => _applyInlineWrap('=='),
                    ),
                    _FormatBtn(
                      icon: Icons.format_list_bulleted_rounded,
                      tooltip: 'Bullet',
                      onTap: () => _insertBlockPrefix('- '),
                    ),
                    _FormatBtn(
                      icon: Icons.format_list_numbered_rounded,
                      tooltip: 'Numbered',
                      onTap: () => _insertBlockPrefix('1. '),
                    ),
                    _FormatBtn(
                      icon: Icons.code_rounded,
                      tooltip: s.insertCode,
                      onTap: _insertCodeBlock,
                    ),
                  ],
                ),
              ),
            ),

          // Main scrollable writing sheet
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 780),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(22, 16, 22, 48),
                  children: <Widget>[
                    // Title field
                    if (_previewFormatted)
                      Text(
                        _titleCtrl.text.isEmpty ? s.untitled : _titleCtrl.text,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                        ),
                      )
                    else
                      TextField(
                        controller: _titleCtrl,
                        onChanged: (_) => _scheduleAutosave(),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.5,
                        ),
                        decoration: InputDecoration(
                          hintText: s.titleHint,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),

                    const SizedBox(height: 8),

                    // Quiet inline metadata (full date + folder + pin badge)
                    Wrap(
                      spacing: 10,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        Text(
                          fmtDate,
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: _previewFormatted ? null : _pickFolderDialog,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: theme.colorScheme.outline,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.folder_outlined,
                                  size: 13,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _folder,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_isPinned)
                          Icon(
                            Icons.push_pin_rounded,
                            size: 14,
                            color: theme.colorScheme.tertiary,
                          ),
                        if (widget.note.isLocked)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.lock_rounded,
                                  size: 12,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  s.encryptedBadge,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),

                    const SizedBox(height: 10),

                    // Tags row
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
                        ..._tags.map(
                          (t) => InputChip(
                            label: Text('#$t'),
                            visualDensity: VisualDensity.compact,
                            onDeleted: _previewFormatted
                                ? null
                                : () {
                                    setState(() => _tags.remove(t));
                                    _scheduleAutosave();
                                  },
                          ),
                        ),
                        if (!_previewFormatted && !widget.note.isTrashed)
                          ActionChip(
                            visualDensity: VisualDensity.compact,
                            avatar: const Icon(Icons.add_rounded, size: 15),
                            label: Text(s.addTag),
                            onPressed: _promptAddTag,
                          ),
                      ],
                    ),

                    const SizedBox(height: 14),

                    // Interactive Checklist Section
                    if (_isChecklistMode || _checklist.isNotEmpty) ...<Widget>[
                      _buildChecklistSection(theme, s),
                      const SizedBox(height: 16),
                    ],

                    // Clean Rich Reader OR Distraction-Free Editor
                    if (_previewFormatted)
                      _CleanFormattedNoteView(
                        rawBody: _bodyCtrl.text,
                        strings: s,
                        onToggleInlineCheck: _toggleInlineChecklistLine,
                      )
                    else
                      TextField(
                        controller: _bodyCtrl,
                        onChanged: (_) => _scheduleAutosave(),
                        maxLines: null,
                        minLines: _isChecklistMode ? 4 : 14,
                        keyboardType: TextInputType.multiline,
                        style: TextStyle(
                          fontSize: 15.5,
                          height: 1.65,
                          color: theme.colorScheme.onSurface,
                        ),
                        decoration: InputDecoration(
                          hintText: _isChecklistMode ? s.extraBodyHint : s.bodyHint,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChecklistSection(ThemeData theme, AppStrings s) {
    final items = _displayChecklist;
    final doneCount = _checklist.where((e) => e.done).length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                '${s.insertChecklist} ($doneCount/${_checklist.length})',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              if (doneCount > 0 && !_previewFormatted)
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  onPressed: () {
                    setState(() {
                      _checklist.removeWhere((e) => e.done);
                    });
                    _scheduleAutosave();
                  },
                  child: Text(
                    s.clearCompleted,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              if (!_previewFormatted && _checklist.isEmpty)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close_rounded, size: 17),
                  onPressed: () {
                    setState(() => _isChecklistMode = false);
                    _scheduleAutosave();
                  },
                ),
            ],
          ),
          const SizedBox(height: 6),
          ...items.map((ChecklistEntry item) {
            return Padding(
              key: ValueKey<String>(item.id),
              padding: EdgeInsets.only(
                left: item.indent > 0 ? 24 : 0,
                bottom: 4,
              ),
              child: Row(
                children: <Widget>[
                  Checkbox(
                    value: item.done,
                    visualDensity: VisualDensity.compact,
                    onChanged: (val) {
                      final idx = _checklist.indexWhere((e) => e.id == item.id);
                      if (idx < 0) return;
                      setState(() {
                        _checklist[idx] = _checklist[idx].copyWith(
                          done: val ?? false,
                        );
                      });
                      _scheduleAutosave();
                    },
                  ),
                  Expanded(
                    child: _previewFormatted
                        ? Text(
                            item.text,
                            style: TextStyle(
                              fontSize: 14.5,
                              decoration: item.done
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: item.done
                                  ? theme.colorScheme.onSurfaceVariant
                                  : theme.colorScheme.onSurface,
                            ),
                          )
                        : TextFormField(
                            initialValue: item.text,
                            onChanged: (v) {
                              final idx =
                                  _checklist.indexWhere((e) => e.id == item.id);
                              if (idx < 0) return;
                              _checklist[idx] = _checklist[idx].copyWith(text: v);
                              _scheduleAutosave();
                            },
                            style: TextStyle(
                              fontSize: 14.5,
                              decoration: item.done
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: item.done
                                  ? theme.colorScheme.onSurfaceVariant
                                  : theme.colorScheme.onSurface,
                            ),
                            decoration: const InputDecoration(
                              hintText: 'Item...',
                              filled: false,
                              isDense: true,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(vertical: 6),
                            ),
                          ),
                  ),
                  if (!_previewFormatted) ...<Widget>[
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        item.indent == 0
                            ? Icons.subdirectory_arrow_right_rounded
                            : Icons.keyboard_double_arrow_left_rounded,
                        size: 16,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      onPressed: () {
                        final idx = _checklist.indexWhere((e) => e.id == item.id);
                        if (idx < 0) return;
                        setState(() {
                          _checklist[idx] = _checklist[idx].copyWith(
                            indent: item.indent == 0 ? 1 : 0,
                          );
                        });
                        _scheduleAutosave();
                      },
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        Icons.close_rounded,
                        size: 16,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      onPressed: () {
                        setState(() {
                          _checklist.removeWhere((e) => e.id == item.id);
                        });
                        _scheduleAutosave();
                      },
                    ),
                  ],
                ],
              ),
            );
          }),
          if (!_previewFormatted)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: <Widget>[
                  const SizedBox(width: 8),
                  Icon(
                    Icons.add_rounded,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _newCheckCtrl,
                      focusNode: _newCheckFocus,
                      onSubmitted: _addChecklistItem,
                      decoration: InputDecoration(
                        hintText: s.checklistAddHint,
                        filled: false,
                        isDense: true,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 6),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _addChecklistItem,
                    child: Text(s.add),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _FormatBtn extends StatelessWidget {
  const _FormatBtn({
    this.label,
    this.icon,
    required this.tooltip,
    required this.onTap,
    this.bold = false,
    this.italic = false,
  });

  final String? label;
  final IconData? icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool bold;
  final bool italic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: theme.colorScheme.outline),
            ),
            child: icon != null
                ? Icon(icon, size: 16, color: theme.colorScheme.onSurface)
                : Text(
                    label ?? '',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                      fontStyle: italic ? FontStyle.italic : FontStyle.normal,
                      fontFamily: label == '==' ? ChenJianTheme.monoFontFamily : null,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Clean Reader/Block Renderer supporting headings (H1-H3), quotes, bullet & numbered lists,
/// interactive inline checklists (`- [ ]` / `- [x]`), pipe tables, inline bold/italic/highlight/code,
/// and copyable code blocks.
class _CleanFormattedNoteView extends StatelessWidget {
  const _CleanFormattedNoteView({
    required this.rawBody,
    required this.strings,
    required this.onToggleInlineCheck,
  });

  final String rawBody;
  final AppStrings strings;
  final void Function(int lineIndex) onToggleInlineCheck;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (rawBody.trim().isEmpty) {
      return Text(
        strings.emptyPreview,
        style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
      );
    }

    final widgets = <Widget>[];
    final lines = rawBody.split('\n');
    int i = 0;

    while (i < lines.length) {
      final line = lines[i];

      // 1. Code block ```
      if (line.trim().startsWith('```')) {
        final codeBuf = <String>[];
        i++;
        while (i < lines.length && !lines[i].trim().startsWith('```')) {
          codeBuf.add(lines[i]);
          i++;
        }
        i++; // skip closing ```
        widgets.add(_buildCodeCard(context, codeBuf.join('\n')));
        continue;
      }

      // 2. Markdown pipe table
      if (line.trim().startsWith('|') &&
          i + 1 < lines.length &&
          _isTableSeparator(lines[i + 1])) {
        final tableRows = <List<String>>[_splitTableRow(line)];
        i += 2; // skip header + separator
        while (i < lines.length && lines[i].trim().startsWith('|')) {
          tableRows.add(_splitTableRow(lines[i]));
          i++;
        }
        widgets.add(_buildTableCard(context, tableRows));
        continue;
      }

      // 3. Inline interactive checklist (- [ ] / - [x])
      if (line.startsWith('- [ ] ') ||
          line.startsWith('- [x] ') ||
          line.startsWith('- [X] ')) {
        final checked = !line.startsWith('- [ ] ');
        final text = line.substring(6);
        final capturedIndex = i;
        widgets.add(
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: () => onToggleInlineCheck(capturedIndex),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Checkbox(
                    value: checked,
                    visualDensity: VisualDensity.compact,
                    onChanged: (_) => onToggleInlineCheck(capturedIndex),
                  ),
                  Expanded(
                    child: _buildInlineRichText(
                      context,
                      text,
                      strike: checked,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        i++;
        continue;
      }

      if (line.trim() == '---') {
        widgets.add(const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Divider(),
        ));
      } else if (line.startsWith('# ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 14, bottom: 6),
          child: Text(
            line.substring(2),
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
        ));
      } else if (line.startsWith('## ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 4),
          child: Text(
            line.substring(3),
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
        ));
      } else if (line.startsWith('### ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 3),
          child: Text(
            line.substring(4),
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ));
      } else if (line.startsWith('> ')) {
        widgets.add(Container(
          margin: const EdgeInsets.symmetric(vertical: 6),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
            border: Border(
              left: BorderSide(color: theme.colorScheme.primary, width: 1),
            ),
          ),
          child: _buildInlineRichText(context, line.substring(2)),
        ));
      } else if (line.startsWith('- ') || line.startsWith('* ')) {
        widgets.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.only(top: 8, right: 8),
                child: Icon(Icons.circle, size: 6),
              ),
              Expanded(child: _buildInlineRichText(context, line.substring(2))),
            ],
          ),
        ));
      } else if (RegExp(r'^\d+\.\s+').hasMatch(line)) {
        final match = RegExp(r'^(\d+\.)\s+(.*)$').firstMatch(line);
        if (match != null) {
          widgets.add(Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 2, right: 8),
                  child: Text(
                    match.group(1)!,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Expanded(child: _buildInlineRichText(context, match.group(2)!)),
              ],
            ),
          ));
        }
      } else if (line.trim().isEmpty) {
        widgets.add(const SizedBox(height: 10));
      } else {
        widgets.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: _buildInlineRichText(context, line),
        ));
      }
      i++;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
    );
  }

  static bool _isTableSeparator(String line) {
    final t = line.trim();
    return t.startsWith('|') && RegExp(r'^[\|\s:\-]+$').hasMatch(t);
  }

  static List<String> _splitTableRow(String line) {
    var trimmed = line.trim();
    if (trimmed.startsWith('|')) trimmed = trimmed.substring(1);
    if (trimmed.endsWith('|')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    return trimmed.split('|').map((c) => c.trim()).toList();
  }

  Widget _buildTableCard(BuildContext context, List<List<String>> rows) {
    final theme = Theme.of(context);
    final colCount = rows.fold<int>(0, (m, r) => r.length > m ? r.length : m);
    if (colCount == 0) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Table(
          defaultColumnWidth: const IntrinsicColumnWidth(),
          border: TableBorder.symmetric(
            inside: BorderSide(color: theme.colorScheme.outline),
          ),
          children: rows.asMap().entries.map((entry) {
            final isHeader = entry.key == 0;
            final cells = List<String>.generate(
              colCount,
              (c) => c < entry.value.length ? entry.value[c] : '',
            );
            return TableRow(
              decoration: isHeader
                  ? BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest,
                    )
                  : null,
              children: cells
                  .map(
                    (cell) => Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 72),
                        child: Text(
                          cell,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight:
                                isHeader ? FontWeight.w700 : FontWeight.w400,
                          ),
                        ),
                      ),
                    ),
                  )
                  .toList(),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildCodeCard(BuildContext context, String code) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'CODE',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.6,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () async {
                  await PlatformSecurity.copyPlain(code);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(strings.copiedCode)),
                    );
                  }
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.copy_rounded,
                      size: 14,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      strings.copy,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(
            code,
            style: TextStyle(
              fontFamily: ChenJianTheme.monoFontFamily,
              fontSize: 13.5,
              height: 1.5,
              color: theme.colorScheme.onSurface,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInlineRichText(
    BuildContext context,
    String text, {
    bool strike = false,
  }) {
    final theme = Theme.of(context);
    final spans = <InlineSpan>[];
    final pattern = RegExp(
      r'(\*\*(.+?)\*\*)|(==(.+?)==)|(\*(.+?)\*)|(`(.+?)`)',
    );
    int cursor = 0;

    for (final m in pattern.allMatches(text)) {
      if (m.start > cursor) {
        spans.add(TextSpan(text: text.substring(cursor, m.start)));
      }
      if (m.group(2) != null) {
        spans.add(TextSpan(
          text: m.group(2),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ));
      } else if (m.group(4) != null) {
        spans.add(TextSpan(
          text: ' ${m.group(4)} ',
          style: TextStyle(
            backgroundColor: const Color(0xFFF3DFA2).withValues(
              alpha: theme.brightness == Brightness.dark ? 0.3 : 0.75,
            ),
            fontWeight: FontWeight.w600,
          ),
        ));
      } else if (m.group(6) != null) {
        spans.add(TextSpan(
          text: m.group(6),
          style: const TextStyle(fontStyle: FontStyle.italic),
        ));
      } else if (m.group(8) != null) {
        spans.add(TextSpan(
          text: ' ${m.group(8)} ',
          style: TextStyle(
            fontFamily: ChenJianTheme.monoFontFamily,
            fontSize: 13.5,
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
        ));
      }
      cursor = m.end;
    }
    if (cursor < text.length) {
      spans.add(TextSpan(text: text.substring(cursor)));
    }

    return SelectableText.rich(
      TextSpan(
        style: TextStyle(
          fontSize: 15.5,
          height: 1.65,
          decoration: strike ? TextDecoration.lineThrough : null,
          color: strike
              ? theme.colorScheme.onSurfaceVariant
              : theme.colorScheme.onSurface,
        ),
        children: spans,
      ),
    );
  }
}
