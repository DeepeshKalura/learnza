enum UserRole { admin, teacher, student, bot }

enum GroupPrivacy { public, private, restricted }

enum MessageType { text, image, video, audio, document, location, unknown }

enum MessageStatus { sending, sent, delivered, read }

enum MeetingStatus { scheduled, inProgress, completed, cancelled }

enum NotificationType {
  groupInvite,
  newMessage,
  meetingInvite,
  groupJoin,
  groupLeave,
  adminPromotion,
}

enum AttachmentType { image, video, audio, document, other }

enum Environment { development, production }

/// Maps the compile-time APP_ENV define. Fail-closed: anything other
/// than exactly 'development' (including absent/empty/misspelled)
/// stays production, so a shipped build can never silently go local.
Environment environmentFromDefine(String value) =>
    value == 'development' ? Environment.development : Environment.production;

enum PostVisibility { public, private, restricted, draft }

enum CommentStatus { active, hidden, deleted, reported }

enum GroupRole { admin, member, guest }

enum SearchType { people, groups }
