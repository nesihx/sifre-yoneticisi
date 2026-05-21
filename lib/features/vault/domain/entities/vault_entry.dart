import 'package:equatable/equatable.dart';

/// Kasa girişi türleri.
enum EntryType {
  login,
  card,
  secureNote,
  identity,
}

/// Dosya eki modeli — base64 encoded, AES-GCM ile şifreli saklanır.
class AttachedFile extends Equatable {
  final String id;
  final String fileName;
  final String mimeType;
  final int sizeBytes;
  final String base64Data; // Şifreli dosya içeriği

  const AttachedFile({
    required this.id,
    required this.fileName,
    required this.mimeType,
    required this.sizeBytes,
    required this.base64Data,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'fileName': fileName,
    'mimeType': mimeType,
    'sizeBytes': sizeBytes,
    'base64Data': base64Data,
  };

  factory AttachedFile.fromJson(Map<String, dynamic> json) => AttachedFile(
    id: json['id'] as String,
    fileName: json['fileName'] as String,
    mimeType: json['mimeType'] as String? ?? 'application/octet-stream',
    sizeBytes: json['sizeBytes'] as int? ?? 0,
    base64Data: json['base64Data'] as String,
  );

  /// Okunabilir dosya boyutu.
  String get readableSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    if (sizeBytes < 1048576) return '${(sizeBytes / 1024).toStringAsFixed(1)} KB';
    return '${(sizeBytes / 1048576).toStringAsFixed(1)} MB';
  }

  @override
  List<Object?> get props => [id, fileName, mimeType, sizeBytes];
}

/// Bir kasa girişinin temel alanları.
class VaultEntry extends Equatable {
  final String id;
  final String title;
  final EntryType type;
  final String? username;
  final String? password;
  final String? url;
  final String? notes;
  
  // Kart bilgileri
  final String? cardNumber;
  final String? cardHolder;
  final String? cardExpiry;
  final String? cardCvv;
  
  // Kimlik bilgileri
  final String? firstName;
  final String? lastName;
  final String? idNumber;

  // Dosya ekleri
  final List<AttachedFile> attachments;
  
  final bool isFavorite;
  final DateTime createdAt;
  final DateTime updatedAt;

  const VaultEntry({
    required this.id,
    required this.title,
    required this.type,
    this.username,
    this.password,
    this.url,
    this.notes,
    this.cardNumber,
    this.cardHolder,
    this.cardExpiry,
    this.cardCvv,
    this.firstName,
    this.lastName,
    this.idNumber,
    this.attachments = const [],
    this.isFavorite = false,
    required this.createdAt,
    required this.updatedAt,
  });

  VaultEntry copyWith({
    String? id,
    String? title,
    EntryType? type,
    String? username,
    String? password,
    String? url,
    String? notes,
    String? cardNumber,
    String? cardHolder,
    String? cardExpiry,
    String? cardCvv,
    String? firstName,
    String? lastName,
    String? idNumber,
    List<AttachedFile>? attachments,
    bool? isFavorite,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return VaultEntry(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      username: username ?? this.username,
      password: password ?? this.password,
      url: url ?? this.url,
      notes: notes ?? this.notes,
      cardNumber: cardNumber ?? this.cardNumber,
      cardHolder: cardHolder ?? this.cardHolder,
      cardExpiry: cardExpiry ?? this.cardExpiry,
      cardCvv: cardCvv ?? this.cardCvv,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      idNumber: idNumber ?? this.idNumber,
      attachments: attachments ?? this.attachments,
      isFavorite: isFavorite ?? this.isFavorite,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// JSON serileştirme.
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'type': type.index,
    'username': username,
    'password': password,
    'url': url,
    'notes': notes,
    'cardNumber': cardNumber,
    'cardHolder': cardHolder,
    'cardExpiry': cardExpiry,
    'cardCvv': cardCvv,
    'firstName': firstName,
    'lastName': lastName,
    'idNumber': idNumber,
    'attachments': attachments.map((a) => a.toJson()).toList(),
    'isFavorite': isFavorite,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory VaultEntry.fromJson(Map<String, dynamic> json) => VaultEntry(
    id: json['id'] as String,
    title: json['title'] as String,
    type: EntryType.values[json['type'] as int],
    username: json['username'] as String?,
    password: json['password'] as String?,
    url: json['url'] as String?,
    notes: json['notes'] as String?,
    cardNumber: json['cardNumber'] as String?,
    cardHolder: json['cardHolder'] as String?,
    cardExpiry: json['cardExpiry'] as String?,
    cardCvv: json['cardCvv'] as String?,
    firstName: json['firstName'] as String?,
    lastName: json['lastName'] as String?,
    idNumber: json['idNumber'] as String?,
    attachments: (json['attachments'] as List<dynamic>?)
        ?.map((a) => AttachedFile.fromJson(a as Map<String, dynamic>))
        .toList() ?? [],
    isFavorite: json['isFavorite'] as bool? ?? false,
    createdAt: DateTime.parse(json['createdAt'] as String),
    updatedAt: DateTime.parse(json['updatedAt'] as String),
  );

  /// Giriş tipine göre ikon adı.
  String get iconName {
    switch (type) {
      case EntryType.login: return 'login';
      case EntryType.card: return 'card';
      case EntryType.secureNote: return 'note';
      case EntryType.identity: return 'identity';
    }
  }

  /// Giriş tipine göre Türkçe isim.
  String get typeName {
    switch (type) {
      case EntryType.login: return 'Giriş';
      case EntryType.card: return 'Kart';
      case EntryType.secureNote: return 'Güvenli Not';
      case EntryType.identity: return 'Kimlik';
    }
  }

  @override
  List<Object?> get props => [id, title, type, username, password, url, notes, 
    cardNumber, cardHolder, cardExpiry, cardCvv, firstName, lastName, idNumber,
    attachments, isFavorite, createdAt, updatedAt];
}
