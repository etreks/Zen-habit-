import 'dart:convert';

import 'package:habit_chats/data/models/bottleneck.dart';

class SharedChatMember {
  final String userId;
  final String email;
  final String role; // 'admin' | 'member'
  final int joinedAtMs;
  final int bottleneckCount;
  final List<String> allowedBottleneckIds;

  const SharedChatMember({
    required this.userId,
    required this.email,
    required this.role,
    required this.joinedAtMs,
    this.bottleneckCount = 0,
    this.allowedBottleneckIds = const [],
  });

  bool get isAdmin => role == 'admin';

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'email': email,
        'role': role,
        'joinedAtMs': joinedAtMs,
        'bottleneckCount': bottleneckCount,
        if (allowedBottleneckIds.isNotEmpty)
          'allowedBottleneckIds': allowedBottleneckIds,
      };

  factory SharedChatMember.fromJson(Map<String, dynamic> json) {
    final rawAllowed = json['allowedBottleneckIds'];
    final allowed = rawAllowed is List
        ? rawAllowed.map((e) => e.toString()).where((s) => s.isNotEmpty).toList()
        : const <String>[];
    return SharedChatMember(
      userId: (json['userId'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      role: (json['role'] as String?) ?? 'member',
      joinedAtMs: (json['joinedAtMs'] as num?)?.toInt() ?? 0,
      bottleneckCount: (json['bottleneckCount'] as num?)?.toInt() ?? allowed.length,
      allowedBottleneckIds: allowed,
    );
  }
}

class SharedChatSpace {
  final String id;
  final String ownerUserId;
  final String ownerEmail;
  final String ownerHabitId;
  final String chatName;
  final String chatPurpose;
  final String calendarColorId;
  final String role; // 'admin' | 'member'
  final List<String> allowedBottleneckIds;
  final List<SharedChatMember> members;
  final List<BottleneckItem> bottlenecks;
  final int updatedAtMs;

  const SharedChatSpace({
    required this.id,
    required this.ownerUserId,
    required this.ownerEmail,
    required this.ownerHabitId,
    required this.chatName,
    this.chatPurpose = '',
    this.calendarColorId = '9',
    required this.role,
    this.allowedBottleneckIds = const [],
    this.members = const [],
    this.bottlenecks = const [],
    this.updatedAtMs = 0,
  });

  bool get isAdmin => role == 'admin';

  factory SharedChatSpace.fromJson(Map<String, dynamic> json) {
    final rawMembers = json['members'] as List<dynamic>? ?? const [];
    final rawBns = json['bottlenecks'] as List<dynamic>? ?? const [];
    final rawAllowed = json['allowedBottleneckIds'] as List<dynamic>? ?? const [];
    final bns = <BottleneckItem>[];
    for (final raw in rawBns) {
      if (raw is Map<String, dynamic>) {
        final item = BottleneckItem.fromJson(raw);
        if (item.id.isNotEmpty) bns.add(item);
      }
    }
    return SharedChatSpace(
      id: (json['id'] as String?) ?? '',
      ownerUserId: (json['ownerUserId'] as String?) ?? '',
      ownerEmail: (json['ownerEmail'] as String?) ?? '',
      ownerHabitId: (json['ownerHabitId'] as String?) ?? '',
      chatName: (json['chatName'] as String?) ?? 'Shared Chat',
      chatPurpose: (json['chatPurpose'] as String?) ?? '',
      calendarColorId: (json['calendarColorId'] as String?) ?? '9',
      role: (json['role'] as String?) ?? 'member',
      allowedBottleneckIds:
          rawAllowed.map((e) => e.toString()).where((s) => s.isNotEmpty).toList(),
      members: rawMembers
          .whereType<Map<String, dynamic>>()
          .map(SharedChatMember.fromJson)
          .where((m) => m.userId.isNotEmpty)
          .toList(),
      bottlenecks: bns,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Persisted metadata binding a local Habit chat to a remote SharedChatSpace.
class SharedChatLink {
  final String spaceId;
  final String role; // 'admin' | 'member'
  final String ownerUserId;
  final String ownerEmail;
  final String chatName;
  final List<String> allowedBottleneckIds;
  final List<SharedChatMember> members;
  final int updatedAtMs;

  const SharedChatLink({
    required this.spaceId,
    required this.role,
    required this.ownerUserId,
    required this.ownerEmail,
    required this.chatName,
    this.allowedBottleneckIds = const [],
    this.members = const [],
    this.updatedAtMs = 0,
  });

  bool get isAdmin => role == 'admin';
  bool get isMember => role != 'admin';

  factory SharedChatLink.fromSpace(SharedChatSpace space) {
    return SharedChatLink(
      spaceId: space.id,
      role: space.role,
      ownerUserId: space.ownerUserId,
      ownerEmail: space.ownerEmail,
      chatName: space.chatName,
      allowedBottleneckIds: space.allowedBottleneckIds,
      members: space.members,
      updatedAtMs: space.updatedAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'spaceId': spaceId,
        'role': role,
        'ownerUserId': ownerUserId,
        'ownerEmail': ownerEmail,
        'chatName': chatName,
        'allowedBottleneckIds': allowedBottleneckIds,
        'members': members.map((m) => m.toJson()).toList(),
        'updatedAtMs': updatedAtMs,
      };

  String toJsonString() => jsonEncode(toJson());

  factory SharedChatLink.fromJson(Map<String, dynamic> json) {
    final rawAllowed = json['allowedBottleneckIds'] as List<dynamic>? ?? const [];
    final rawMembers = json['members'] as List<dynamic>? ?? const [];
    return SharedChatLink(
      spaceId: (json['spaceId'] as String?) ?? '',
      role: (json['role'] as String?) ?? 'member',
      ownerUserId: (json['ownerUserId'] as String?) ?? '',
      ownerEmail: (json['ownerEmail'] as String?) ?? '',
      chatName: (json['chatName'] as String?) ?? '',
      allowedBottleneckIds:
          rawAllowed.map((e) => e.toString()).where((s) => s.isNotEmpty).toList(),
      members: rawMembers
          .whereType<Map<String, dynamic>>()
          .map(SharedChatMember.fromJson)
          .where((m) => m.userId.isNotEmpty)
          .toList(),
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? 0,
    );
  }

  static SharedChatLink? tryParse(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final link = SharedChatLink.fromJson(decoded);
        if (link.spaceId.isNotEmpty) return link;
      }
    } catch (_) {}
    return null;
  }
}

class SharedInvitePreview {
  final bool ok;
  final bool used;
  final String token;
  final String spaceId;
  final String chatName;
  final String ownerEmail;
  final int bottleneckCount;
  final String? error;

  const SharedInvitePreview({
    required this.ok,
    this.used = false,
    this.token = '',
    this.spaceId = '',
    this.chatName = '',
    this.ownerEmail = '',
    this.bottleneckCount = 0,
    this.error,
  });
}

class SharedInviteCreated {
  final String spaceId;
  final String token;
  final String inviteUrl;
  final int bottleneckCount;
  final SharedChatSpace? space;

  const SharedInviteCreated({
    required this.spaceId,
    required this.token,
    required this.inviteUrl,
    required this.bottleneckCount,
    this.space,
  });
}
