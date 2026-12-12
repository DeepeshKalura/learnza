import 'package:freezed_annotation/freezed_annotation.dart';

import '../app_enums.dart';

part 'groups_model.freezed.dart';
part 'groups_model.g.dart';

@freezed
sealed class GroupsModel with _$GroupsModel {
  const factory GroupsModel({
    required String id,
    required String name,
    String? description,
    String? imageUrl,
    String? coverImageUrl,
    required List<GroupMember> members,
    required DateTime createdAt,
    required DateTime updatedAt,
    @Default(GroupPrivacy.private) GroupPrivacy privacy,
    @Default([]) List<String> pendingInvites,
  }) = _GroupModel;

  factory GroupsModel.fromJson(Map<String, dynamic> json) =>
      _$GroupsModelFromJson(json);
}

@freezed
sealed class GroupMember with _$GroupMember {
  const factory GroupMember({
    required String id,
    required GroupRole role,
  }) = _GroupMember;

  factory GroupMember.fromJson(Map<String, dynamic> json) =>
      _$GroupMemberFromJson(json);
}

/// Lowercased, trimmed group name used for prefix search queries
/// (`orderBy('nameLower').startAt(...).endAt(...)`). Dual-written
/// alongside `name` by every group writer; kept as a hand-written
/// extension (not a freezed field) so no codegen is needed and old
/// documents without the key still parse (generated fromJson ignores
/// unknown keys, and this getter derives from `name` alone).
extension GroupsModelNameLower on GroupsModel {
  String get nameLower => name.trim().toLowerCase();
}

// 703b4ed3-04da-4fb8-9304-6ed4381307db
