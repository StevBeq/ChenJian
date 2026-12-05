import 'dart:convert';

class ChecklistEntry {
  const ChecklistEntry({
    required this.id,
    required this.text,
    this.done = false,
    this.indent = 0,
  });

  final String id;
  final String text;
  final bool done;
  final int indent;

  ChecklistEntry copyWith({
    String? id,
    String? text,
    bool? done,
    int? indent,
  }) {
    return ChecklistEntry(
      id: id ?? this.id,
      text: text ?? this.text,
      done: done ?? this.done,
      indent: indent ?? this.indent,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'text': text,
    'done': done,
    'indent': indent,
  };

  factory ChecklistEntry.fromJson(Map<String, dynamic> json) {
    return ChecklistEntry(
      id: json['id'] as String? ?? '',
      text: json['text'] as String? ?? '',
      done: json['done'] as bool? ?? false,
      indent: (json['indent'] as num?)?.toInt() ?? 0,
    );
  }
}

class NoteRevision {
  const NoteRevision({
    required this.savedAtMs,
    required this.title,
    required this.body,
  });

  final int savedAtMs;
  final String title;
  final String body;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'savedAtMs': savedAtMs,
    'title': title,
    'body': body,
  };

  factory NoteRevision.fromJson(Map<String, dynamic> json) {
    return NoteRevision(
      savedAtMs: (json['savedAtMs'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
    );
  }
}

class NoteItem {
  const NoteItem({
    required this.id,
    required this.title,
    required this.body,
    this.checklist = const <ChecklistEntry>[],
    this.isChecklistMode = false,
    this.folder = 'Umum',
    this.tags = const <String>[],
    this.tintKey = 'none',
    this.isPinned = false,
    this.isArchived = false,
    this.isTrashed = false,
    this.trashedAtMs,
    this.isLocked = false,
    this.encryptedPayload,
    this.revisions = const <NoteRevision>[],
    required this.createdAtMs,
    required this.updatedAtMs,
    required this.hlc,
    this.isDeleted = false,
  });

  final String id;
  final String title;
  final String body;
  final List<ChecklistEntry> checklist;
  final bool isChecklistMode;
  final String folder;
  final List<String> tags;
  final String tintKey;
  final bool isPinned;
  final bool isArchived;
  final bool isTrashed;
  final int? trashedAtMs;
  final bool isLocked;
  final String? encryptedPayload;
  final List<NoteRevision> revisions;
  final int createdAtMs;
  final int updatedAtMs;
  final String hlc;
  final bool isDeleted;

  int get completedChecklistCount => checklist.where((e) => e.done).length;

  String get previewText {
    if (isLocked && encryptedPayload != null && body.isEmpty && checklist.isEmpty) {
      return 'Catatan terkunci';
    }
    if (isChecklistMode && checklist.isNotEmpty) {
      final items = checklist.take(3).map((e) => '${e.done ? "[x]" : "[ ]"} ${e.text}');
      return items.join('\n');
    }
    return body.trim();
  }

  NoteItem copyWith({
    String? id,
    String? title,
    String? body,
    List<ChecklistEntry>? checklist,
    bool? isChecklistMode,
    String? folder,
    List<String>? tags,
    String? tintKey,
    bool? isPinned,
    bool? isArchived,
    bool? isTrashed,
    int? trashedAtMs,
    bool clearTrashedAt = false,
    bool? isLocked,
    String? encryptedPayload,
    bool clearEncryptedPayload = false,
    List<NoteRevision>? revisions,
    int? createdAtMs,
    int? updatedAtMs,
    String? hlc,
    bool? isDeleted,
  }) {
    return NoteItem(
      id: id ?? this.id,
      title: title ?? this.title,
      body: body ?? this.body,
      checklist: checklist ?? this.checklist,
      isChecklistMode: isChecklistMode ?? this.isChecklistMode,
      folder: folder ?? this.folder,
      tags: tags ?? this.tags,
      tintKey: tintKey ?? this.tintKey,
      isPinned: isPinned ?? this.isPinned,
      isArchived: isArchived ?? this.isArchived,
      isTrashed: isTrashed ?? this.isTrashed,
      trashedAtMs: clearTrashedAt ? null : (trashedAtMs ?? this.trashedAtMs),
      isLocked: isLocked ?? this.isLocked,
      encryptedPayload: clearEncryptedPayload
          ? null
          : (encryptedPayload ?? this.encryptedPayload),
      revisions: revisions ?? this.revisions,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      hlc: hlc ?? this.hlc,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'body': body,
    'checklist': checklist.map((e) => e.toJson()).toList(),
    'isChecklistMode': isChecklistMode,
    'folder': folder,
    'tags': tags,
    'tintKey': tintKey,
    'isPinned': isPinned,
    'isArchived': isArchived,
    'isTrashed': isTrashed,
    'trashedAtMs': trashedAtMs,
    'isLocked': isLocked,
    'encryptedPayload': encryptedPayload,
    'revisions': revisions.map((e) => e.toJson()).toList(),
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
    'hlc': hlc,
    'isDeleted': isDeleted,
  };

  factory NoteItem.fromJson(Map<String, dynamic> json) {
    final rawChecklist = json['checklist'] as List<dynamic>? ?? const <dynamic>[];
    final rawTags = json['tags'] as List<dynamic>? ?? const <dynamic>[];
    final rawRevs = json['revisions'] as List<dynamic>? ?? const <dynamic>[];
    return NoteItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      body: json['body'] as String? ?? '',
      checklist: rawChecklist
          .map((e) => ChecklistEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      isChecklistMode: json['isChecklistMode'] as bool? ?? false,
      folder: json['folder'] as String? ?? 'Umum',
      tags: rawTags.map((e) => e.toString()).toList(),
      tintKey: json['tintKey'] as String? ?? 'none',
      isPinned: json['isPinned'] as bool? ?? false,
      isArchived: json['isArchived'] as bool? ?? false,
      isTrashed: json['isTrashed'] as bool? ?? false,
      trashedAtMs: (json['trashedAtMs'] as num?)?.toInt(),
      isLocked: json['isLocked'] as bool? ?? false,
      encryptedPayload: json['encryptedPayload'] as String?,
      revisions: rawRevs
          .map((e) => NoteRevision.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
      hlc: json['hlc'] as String? ?? '',
      isDeleted: json['isDeleted'] as bool? ?? false,
    );
  }

  String toJsonString() => jsonEncode(toJson());
}
