import 'package:cloud_firestore/cloud_firestore.dart';

class AppNotification {
  String? id;
  String userId;
  String title;
  String body;
  DateTime createdAt;
  DateTime scheduledFor;
  bool isRead;
  int? relatedScore;

  AppNotification({
    this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.scheduledFor,
    this.isRead = false,
    this.relatedScore,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  Map<String, dynamic> toMap() {
    return {
      'user_id': userId,
      'title': title,
      'body': body,
      'created_at': Timestamp.fromDate(createdAt),
      'scheduled_for': Timestamp.fromDate(scheduledFor),
      'is_read': isRead,
      'related_score': relatedScore,
    };
  }

  factory AppNotification.fromDocument(DocumentSnapshot doc) {
    final map = doc.data() as Map<String, dynamic>;
    return AppNotification(
      id: doc.id,
      userId: map['user_id'] as String,
      title: map['title'] as String,
      body: map['body'] as String,
      createdAt: (map['created_at'] as Timestamp).toDate(),
      scheduledFor: (map['scheduled_for'] as Timestamp).toDate(),
      isRead: map['is_read'] as bool? ?? false,
      relatedScore: map['related_score'] as int?,
    );
  }
}
