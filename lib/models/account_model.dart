import 'dart:convert';

enum AccountKind {
  general('Akun Umum'),
  finance('Bank & E-Wallet'),
  apiKey('API & Secret Key');

  const AccountKind(this.label);
  final String label;

  static AccountKind fromName(String? raw) {
    return AccountKind.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AccountKind.general,
    );
  }
}

enum AccountCategory {
  email('Email'),
  social('Sosmed'),
  finance('Finansial'),
  developer('Developer & API'),
  shopping('Belanja'),
  gaming('Game'),
  work('Kerja'),
  entertainment('Hiburan'),
  government('Layanan Publik'),
  other('Lainnya');

  const AccountCategory(this.label);
  final String label;

  static AccountCategory fromName(String? raw) {
    return AccountCategory.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => AccountCategory.other,
    );
  }
}

class CustomFieldEntry {
  const CustomFieldEntry({
    required this.id,
    required this.label,
    required this.value,
    this.isHidden = false,
  });

  final String id;
  final String label;
  final String value;
  final bool isHidden;

  CustomFieldEntry copyWith({
    String? id,
    String? label,
    String? value,
    bool? isHidden,
  }) {
    return CustomFieldEntry(
      id: id ?? this.id,
      label: label ?? this.label,
      value: value ?? this.value,
      isHidden: isHidden ?? this.isHidden,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'label': label,
    'value': value,
    'isHidden': isHidden,
  };

  factory CustomFieldEntry.fromJson(Map<String, dynamic> json) {
    return CustomFieldEntry(
      id: json['id'] as String? ?? '',
      label: json['label'] as String? ?? '',
      value: json['value'] as String? ?? '',
      isHidden: json['isHidden'] as bool? ?? false,
    );
  }
}

class RecoveryCodeEntry {
  const RecoveryCodeEntry({
    required this.code,
    this.used = false,
  });

  final String code;
  final bool used;

  RecoveryCodeEntry copyWith({String? code, bool? used}) {
    return RecoveryCodeEntry(
      code: code ?? this.code,
      used: used ?? this.used,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'code': code,
    'used': used,
  };

  factory RecoveryCodeEntry.fromJson(Map<String, dynamic> json) {
    return RecoveryCodeEntry(
      code: json['code'] as String? ?? '',
      used: json['used'] as bool? ?? false,
    );
  }
}

/// Encrypted vault record stored as zero-knowledge ciphertext in SQLite & Drive sync.
class EncryptedVaultRecord {
  const EncryptedVaultRecord({
    required this.id,
    required this.ciphertext,
    required this.updatedAtMs,
    required this.hlc,
    this.isDeleted = false,
  });

  final String id;
  final String ciphertext;
  final int updatedAtMs;
  final String hlc;
  final bool isDeleted;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'ciphertext': ciphertext,
    'updatedAtMs': updatedAtMs,
    'hlc': hlc,
    'isDeleted': isDeleted,
  };

  factory EncryptedVaultRecord.fromJson(Map<String, dynamic> json) {
    return EncryptedVaultRecord(
      id: json['id'] as String? ?? '',
      ciphertext: json['ciphertext'] as String? ?? '',
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
      hlc: json['hlc'] as String? ?? '',
      isDeleted: json['isDeleted'] as bool? ?? false,
    );
  }
}

class AccountItem {
  const AccountItem({
    required this.id,
    required this.serviceName,
    required this.brandKey,
    this.customLogoBase64,
    this.accountLabel = '',
    this.kind = AccountKind.general,
    this.category = AccountCategory.other,
    this.username = '',
    this.email = '',
    this.phone = '',
    this.password = '',
    this.pin = '',
    this.url = '',
    this.accountNumber = '',
    this.cardExpiry = '',
    this.apiKey = '',
    this.secretKey = '',
    this.environment = 'Production',
    this.projectName = '',
    this.expiresAtMs,
    this.linkedAccountId,
    this.loginMethod = 'Password Sendiri',
    this.totpSecret = '',
    this.recoveryCodes = const <RecoveryCodeEntry>[],
    this.customFields = const <CustomFieldEntry>[],
    this.notes = '',
    this.isFavorite = false,
    required this.createdAtMs,
    required this.updatedAtMs,
    required this.hlc,
    this.isDeleted = false,
  });

  final String id;
  final String serviceName;
  final String brandKey;
  final String? customLogoBase64;
  final String accountLabel;
  final AccountKind kind;
  final AccountCategory category;

  // General & Auth credentials
  final String username;
  final String email;
  final String phone;
  final String password;
  final String pin;
  final String url;

  // Finance / Bank fields
  final String accountNumber;
  final String cardExpiry;

  // Developer API & Secret Key fields
  final String apiKey;
  final String secretKey;
  final String environment;
  final String projectName;
  final int? expiresAtMs;

  // SSO / Linked Account Relation (e.g., "Login via Google -> budi@gmail.com")
  final String? linkedAccountId;
  final String loginMethod;

  // 2FA TOTP & Recovery Codes
  final String totpSecret;
  final List<RecoveryCodeEntry> recoveryCodes;
  final List<CustomFieldEntry> customFields;
  final String notes;
  final bool isFavorite;

  final int createdAtMs;
  final int updatedAtMs;
  final String hlc;
  final bool isDeleted;

  /// Primary subtitle shown in compact account cards.
  String get primaryIdentifier {
    if (kind == AccountKind.apiKey) {
      final parts = <String>[
        if (projectName.isNotEmpty) projectName,
        if (environment.isNotEmpty) environment,
        if (apiKey.isNotEmpty) _maskMiddle(apiKey),
      ];
      return parts.isNotEmpty ? parts.join(' • ') : 'API Credential';
    }
    if (kind == AccountKind.finance) {
      if (accountNumber.isNotEmpty) return accountNumber;
      if (username.isNotEmpty) return username;
      if (phone.isNotEmpty) return phone;
    }
    if (email.isNotEmpty) return email;
    if (username.isNotEmpty) return username;
    if (phone.isNotEmpty) return phone;
    if (accountLabel.isNotEmpty) return accountLabel;
    return kind.label;
  }

  String get displayTitle {
    if (accountLabel.trim().isEmpty) return serviceName;
    return '$serviceName — ${accountLabel.trim()}';
  }

  bool get isExpired =>
      expiresAtMs != null && DateTime.now().millisecondsSinceEpoch > expiresAtMs!;

  bool get isExpiringSoon {
    if (expiresAtMs == null) return false;
    final diff = expiresAtMs! - DateTime.now().millisecondsSinceEpoch;
    return diff > 0 && diff <= const Duration(days: 14).inMilliseconds;
  }

  static String _maskMiddle(String v) {
    if (v.length <= 8) return '••••••••';
    return '${v.substring(0, 4)}••••${v.substring(v.length - 4)}';
  }

  AccountItem copyWith({
    String? id,
    String? serviceName,
    String? brandKey,
    String? customLogoBase64,
    bool clearCustomLogo = false,
    String? accountLabel,
    AccountKind? kind,
    AccountCategory? category,
    String? username,
    String? email,
    String? phone,
    String? password,
    String? pin,
    String? url,
    String? accountNumber,
    String? cardExpiry,
    String? apiKey,
    String? secretKey,
    String? environment,
    String? projectName,
    int? expiresAtMs,
    bool clearExpiresAt = false,
    String? linkedAccountId,
    bool clearLinkedAccount = false,
    String? loginMethod,
    String? totpSecret,
    List<RecoveryCodeEntry>? recoveryCodes,
    List<CustomFieldEntry>? customFields,
    String? notes,
    bool? isFavorite,
    int? createdAtMs,
    int? updatedAtMs,
    String? hlc,
    bool? isDeleted,
  }) {
    return AccountItem(
      id: id ?? this.id,
      serviceName: serviceName ?? this.serviceName,
      brandKey: brandKey ?? this.brandKey,
      customLogoBase64: clearCustomLogo
          ? null
          : (customLogoBase64 ?? this.customLogoBase64),
      accountLabel: accountLabel ?? this.accountLabel,
      kind: kind ?? this.kind,
      category: category ?? this.category,
      username: username ?? this.username,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      password: password ?? this.password,
      pin: pin ?? this.pin,
      url: url ?? this.url,
      accountNumber: accountNumber ?? this.accountNumber,
      cardExpiry: cardExpiry ?? this.cardExpiry,
      apiKey: apiKey ?? this.apiKey,
      secretKey: secretKey ?? this.secretKey,
      environment: environment ?? this.environment,
      projectName: projectName ?? this.projectName,
      expiresAtMs: clearExpiresAt ? null : (expiresAtMs ?? this.expiresAtMs),
      linkedAccountId: clearLinkedAccount
          ? null
          : (linkedAccountId ?? this.linkedAccountId),
      loginMethod: loginMethod ?? this.loginMethod,
      totpSecret: totpSecret ?? this.totpSecret,
      recoveryCodes: recoveryCodes ?? this.recoveryCodes,
      customFields: customFields ?? this.customFields,
      notes: notes ?? this.notes,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      hlc: hlc ?? this.hlc,
      isDeleted: isDeleted ?? this.isDeleted,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'serviceName': serviceName,
    'brandKey': brandKey,
    'customLogoBase64': customLogoBase64,
    'accountLabel': accountLabel,
    'kind': kind.name,
    'category': category.name,
    'username': username,
    'email': email,
    'phone': phone,
    'password': password,
    'pin': pin,
    'url': url,
    'accountNumber': accountNumber,
    'cardExpiry': cardExpiry,
    'apiKey': apiKey,
    'secretKey': secretKey,
    'environment': environment,
    'projectName': projectName,
    'expiresAtMs': expiresAtMs,
    'linkedAccountId': linkedAccountId,
    'loginMethod': loginMethod,
    'totpSecret': totpSecret,
    'recoveryCodes': recoveryCodes.map((e) => e.toJson()).toList(),
    'customFields': customFields.map((e) => e.toJson()).toList(),
    'notes': notes,
    'isFavorite': isFavorite,
    'createdAtMs': createdAtMs,
    'updatedAtMs': updatedAtMs,
    'hlc': hlc,
    'isDeleted': isDeleted,
  };

  factory AccountItem.fromJson(Map<String, dynamic> json) {
    final rawCodes =
        json['recoveryCodes'] as List<dynamic>? ?? const <dynamic>[];
    final rawCustom =
        json['customFields'] as List<dynamic>? ?? const <dynamic>[];
    return AccountItem(
      id: json['id'] as String? ?? '',
      serviceName: json['serviceName'] as String? ?? '',
      brandKey: json['brandKey'] as String? ?? 'custom',
      customLogoBase64: json['customLogoBase64'] as String?,
      accountLabel: json['accountLabel'] as String? ?? '',
      kind: AccountKind.fromName(json['kind'] as String?),
      category: AccountCategory.fromName(json['category'] as String?),
      username: json['username'] as String? ?? '',
      email: json['email'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      password: json['password'] as String? ?? '',
      pin: json['pin'] as String? ?? '',
      url: json['url'] as String? ?? '',
      accountNumber: json['accountNumber'] as String? ?? '',
      cardExpiry: json['cardExpiry'] as String? ?? '',
      apiKey: json['apiKey'] as String? ?? '',
      secretKey: json['secretKey'] as String? ?? '',
      environment: json['environment'] as String? ?? 'Production',
      projectName: json['projectName'] as String? ?? '',
      expiresAtMs: (json['expiresAtMs'] as num?)?.toInt(),
      linkedAccountId: json['linkedAccountId'] as String?,
      loginMethod: json['loginMethod'] as String? ?? 'Password Sendiri',
      totpSecret: json['totpSecret'] as String? ?? '',
      recoveryCodes: rawCodes
          .map((e) => RecoveryCodeEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      customFields: rawCustom
          .map((e) => CustomFieldEntry.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      notes: json['notes'] as String? ?? '',
      isFavorite: json['isFavorite'] as bool? ?? false,
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? 0,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
      hlc: json['hlc'] as String? ?? '',
      isDeleted: json['isDeleted'] as bool? ?? false,
    );
  }

  String toJsonString() => jsonEncode(toJson());
}
