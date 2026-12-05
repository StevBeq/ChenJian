import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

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

  void _insertCodeBlock() {
    final sel = _bodyCtrl.selection;
    final text = _bodyCtrl.text;
    final selected = sel.isValid ? sel.textInside(text) : '';
    final block = '\n```\n${selected.isEmpty ? 'kode di sini' : selected}\n```\n';
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    _bodyCtrl.value = TextEditingValue(
      text: text.replaceRange(start, end, block),
      selection: TextSelection.collapsed(offset: start + 5),
    );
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
            reloaded?.isLocked == true
                ? 'Catatan berhasil dikunci dengan enkripsi brankas.'
                : 'Kunci catatan dibuka.',
          ),
        ),
      );
    }
  }

  Future<void> _promptAddTag() async {
    final tagCtrl = TextEditingController();
    final added = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tambah Tag'),
        content: TextField(
          controller: tagCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Contoh: kerja, belanja, ide',
            prefixText: '#',
          ),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, tagCtrl.text),
            child: const Text('Tambah'),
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

  void _showRevisionsSheet() {
    final revs = widget.note.revisions;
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
                  'Riwayat Versi Catatan (${revs.length})',
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                if (revs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('Belum ada riwayat perubahan sebelumnya.'),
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
                            r.title.isEmpty ? '(Tanpa Judul)' : r.title,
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
                            child: const Text('Pulihkan'),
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
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 42,
                    color: theme.colorScheme.primary,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    widget.note.title.isEmpty
                        ? 'Catatan Terkunci'
                        : widget.note.title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Isi catatan ini dienkripsi dengan kunci Ruang Akun.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 20),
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
                    label: const Text('Buka Kunci Catatan'),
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
        titleSpacing: widget.isMobileFullScreen ? 0 : 20,
        title: Row(
          children: <Widget>[
            // Folder selector
            PopupMenuButton<String>(
              tooltip: 'Pilih Folder',
              onSelected: (f) {
                setState(() => _folder = f);
                _scheduleAutosave();
              },
              itemBuilder: (_) => widget.controller.folders
                  .map(
                    (f) => PopupMenuItem<String>(
                      value: f,
                      child: Row(
                        children: <Widget>[
                          Icon(
                            f == _folder
                                ? Icons.folder_rounded
                                : Icons.folder_outlined,
                            size: 17,
                          ),
                          const SizedBox(width: 8),
                          Text(f),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(7),
                  border: Border.all(color: theme.colorScheme.outline),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.folder_outlined,
                      size: 15,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _folder,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.arrow_drop_down_rounded,
                      size: 16,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                fmtDate,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          if (!widget.note.isTrashed) ...<Widget>[
            IconButton(
              tooltip: _isPinned ? 'Lepas Pin' : 'Pin di Atas',
              icon: Icon(
                _isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                size: 20,
                color: _isPinned ? theme.colorScheme.tertiary : null,
              ),
              onPressed: () {
                setState(() => _isPinned = !_isPinned);
                _scheduleAutosave();
              },
            ),
            IconButton(
              tooltip: _isChecklistMode
                  ? 'Fokus Mode Teks'
                  : 'Tampilkan Checklist',
              icon: Icon(
                _isChecklistMode
                    ? Icons.checklist_rtl_rounded
                    : Icons.check_box_outlined,
                size: 20,
                color: _isChecklistMode ? theme.colorScheme.primary : null,
              ),
              onPressed: () {
                setState(() {
                  _isChecklistMode = !_isChecklistMode;
                  if (_isChecklistMode && _checklist.isEmpty) {
                    _checklist.add(
                      ChecklistEntry(id: IdGenerator.newId(), text: ''),
                    );
                  }
                });
                _scheduleAutosave();
              },
            ),
            IconButton(
              tooltip: _previewFormatted ? 'Mode Edit' : 'Mode Baca Rapi',
              icon: Icon(
                _previewFormatted
                    ? Icons.edit_note_rounded
                    : Icons.chrome_reader_mode_outlined,
                size: 20,
                color: _previewFormatted ? theme.colorScheme.primary : null,
              ),
              onPressed: () {
                _flushSaveNow();
                setState(() => _previewFormatted = !_previewFormatted);
              },
            ),
          ],
          PopupMenuButton<String>(
            tooltip: 'Opsi Catatan',
            onSelected: (action) async {
              switch (action) {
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
                      const SnackBar(content: Text('Isi catatan disalin.')),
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
                return const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'restore',
                    child: Text('Pulihkan Catatan'),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete_forever',
                    child: Text('Hapus Permanen'),
                  ),
                ];
              }
              return <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  value: 'lock',
                  child: Text(
                    widget.note.isLocked
                        ? 'Lepas Kunci Enkripsi'
                        : 'Kunci Catatan Ini',
                  ),
                ),
                PopupMenuItem<String>(
                  value: 'archive',
                  child: Text(_isArchived ? 'Keluarkan dari Arsip' : 'Arsipkan'),
                ),
                const PopupMenuItem<String>(
                  value: 'revisions',
                  child: Text('Riwayat Revisi'),
                ),
                const PopupMenuItem<String>(
                  value: 'copy',
                  child: Text('Salin Teks'),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem<String>(
                  value: 'trash',
                  child: Text('Pindahkan ke Sampah'),
                ),
              ];
            },
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Column(
        children: <Widget>[
          // Formatting & Paper Tint Bar (only in edit mode)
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
                    _FormatBtn(
                      label: 'H1',
                      tooltip: 'Judul Bagian',
                      onTap: () => _insertBlockPrefix('## '),
                    ),
                    _FormatBtn(
                      label: 'B',
                      bold: true,
                      tooltip: 'Tebal',
                      onTap: () => _applyInlineWrap('**'),
                    ),
                    _FormatBtn(
                      label: 'I',
                      italic: true,
                      tooltip: 'Miring',
                      onTap: () => _applyInlineWrap('*'),
                    ),
                    _FormatBtn(
                      label: '==',
                      tooltip: 'Stabilo / Highlight',
                      onTap: () => _applyInlineWrap('=='),
                    ),
                    _FormatBtn(
                      icon: Icons.format_list_bulleted_rounded,
                      tooltip: 'Daftar Poin',
                      onTap: () => _insertBlockPrefix('- '),
                    ),
                    _FormatBtn(
                      icon: Icons.format_quote_rounded,
                      tooltip: 'Kutipan',
                      onTap: () => _insertBlockPrefix('> '),
                    ),
                    _FormatBtn(
                      icon: Icons.code_rounded,
                      tooltip: 'Blok Kode',
                      onTap: _insertCodeBlock,
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 1,
                      height: 18,
                      color: theme.colorScheme.outline,
                    ),
                    const SizedBox(width: 10),
                    // Subtle Paper Tints
                    ...ChenJianColors.noteTints.entries.map((entry) {
                      final selected = _tintKey == entry.key;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(99),
                          onTap: () {
                            setState(() => _tintKey = entry.key);
                            _scheduleAutosave();
                          },
                          child: Tooltip(
                            message: 'Warna: ${entry.value.label}',
                            child: Container(
                              width: 20,
                              height: 20,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: entry.value.dot.withValues(alpha: 0.35),
                                border: Border.all(
                                  color: selected
                                      ? theme.colorScheme.onSurface
                                      : theme.colorScheme.outline,
                                  width: selected ? 2 : 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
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
                  padding: const EdgeInsets.fromLTRB(22, 18, 22, 48),
                  children: <Widget>[
                    // Title field
                    if (_previewFormatted)
                      Text(
                        _titleCtrl.text.isEmpty ? 'Tanpa Judul' : _titleCtrl.text,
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
                        decoration: const InputDecoration(
                          hintText: 'Judul catatan...',
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),

                    const SizedBox(height: 10),

                    // Tags row
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: <Widget>[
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
                                  'Terenkripsi',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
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
                            label: const Text('Tag'),
                            onPressed: _promptAddTag,
                          ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Interactive Checklist Section
                    if (_isChecklistMode || _checklist.isNotEmpty) ...<Widget>[
                      _buildChecklistSection(theme),
                      const SizedBox(height: 18),
                    ],

                    // Clean Rich Preview OR Distraction-Free Editor
                    if (_previewFormatted)
                      _CleanFormattedNoteView(rawBody: _bodyCtrl.text)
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
                          hintText: _isChecklistMode
                              ? 'Catatan tambahan di bawah daftar (opsional)...'
                              : 'Tulis catatan, ide, atau potongan kode...',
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

  Widget _buildChecklistSection(ThemeData theme) {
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
                'Checklist ($doneCount/${_checklist.length})',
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
                  child: const Text(
                    'Hapus Selesai',
                    style: TextStyle(fontSize: 12),
                  ),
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
                              hintText: 'Item tugas...',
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
                      tooltip: item.indent == 0 ? 'Jadikan Sub-item' : 'Naikkan Level',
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
                      tooltip: 'Hapus baris',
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
                      decoration: const InputDecoration(
                        hintText: 'Tambah item baru lalu tekan Enter...',
                        filled: false,
                        isDense: true,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 6),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _addChecklistItem,
                    child: const Text('Tambah'),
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

/// Clean Reader/Block Renderer for headings, quotes, bullet lists, inline bold/highlight,
/// and copyable monospace code blocks without raw syntax noise.
class _CleanFormattedNoteView extends StatelessWidget {
  const _CleanFormattedNoteView({required this.rawBody});

  final String rawBody;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (rawBody.trim().isEmpty) {
      return Text(
        '(Catatan kosong)',
        style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
      );
    }

    final widgets = <Widget>[];
    final lines = rawBody.split('\n');
    bool inCode = false;
    final codeBuffer = <String>[];

    for (final line in lines) {
      if (line.trim().startsWith('```')) {
        if (inCode) {
          final codeText = codeBuffer.join('\n');
          codeBuffer.clear();
          inCode = false;
          widgets.add(_buildCodeCard(context, codeText));
        } else {
          inCode = true;
        }
        continue;
      }

      if (inCode) {
        codeBuffer.add(line);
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
                padding: EdgeInsets.only(top: 7, right: 8),
                child: Icon(Icons.circle, size: 6),
              ),
              Expanded(child: _buildInlineRichText(context, line.substring(2))),
            ],
          ),
        ));
      } else if (line.trim().isEmpty) {
        widgets.add(const SizedBox(height: 10));
      } else {
        widgets.add(Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: _buildInlineRichText(context, line),
        ));
      }
    }

    if (codeBuffer.isNotEmpty) {
      widgets.add(_buildCodeCard(context, codeBuffer.join('\n')));
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: widgets,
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
                'KODE',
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
                      const SnackBar(content: Text('Potongan kode disalin.')),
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
                      'Salin',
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

  Widget _buildInlineRichText(BuildContext context, String text) {
    final theme = Theme.of(context);
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'(\*\*(.+?)\*\*)|(==(.+?)==)|(\*(.+?)\*)');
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
          color: theme.colorScheme.onSurface,
        ),
        children: spans,
      ),
    );
  }
}
