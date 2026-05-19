import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../app_theme.dart';
import '../models/app_notification.dart';

class NotificationsSubScreen extends StatelessWidget {
  const NotificationsSubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return const Center(child: Text('Giriş yapılmamış.'));
    }

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .orderBy('scheduled_for', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Bir hata oluştu.'));
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data?.docs ?? [];
        final now = DateTime.now();

        // Sadece geçmişte kalan (veya şu anki) bildirimleri gösterelim.
        // Gelecek için planlanmış "scheduled" bildirimleri gizliyoruz, 
        // ancak kullanıcıya "bekleyen bildirimleri de" göstermek istersek filtreyi kaldırabiliriz.
        // Prompt "bildirimlere dair bilgiler görüntülenebilsin" diyor. Biz sadece geçmiştekileri gösterelim,
        // ya da hepsini farklı bir stille gösterebiliriz. Geçmiştekileri (gönderilmiş) gösterelim.
        final pastNotifications = docs.map((doc) => AppNotification.fromDocument(doc))
            .where((n) => n.scheduledFor.isBefore(now))
            .toList();

        // Okunmamış bildirimleri asenkron olarak okundu işaretle
        final unreadDocs = docs.where((doc) {
          final n = AppNotification.fromDocument(doc);
          return !n.isRead && n.scheduledFor.isBefore(now);
        }).toList();

        if (unreadDocs.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            final batch = FirebaseFirestore.instance.batch();
            for (var doc in unreadDocs) {
              batch.update(doc.reference, {'is_read': true});
            }
            batch.commit();
          });
        }

        if (pastNotifications.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('📭', style: TextStyle(fontSize: 56)),
                const SizedBox(height: 16),
                Text('Henüz bildirim yok', style: theme.textTheme.titleMedium),
              ],
            ),
          );
        }

        return ListView.separated(
          padding: const EdgeInsets.all(20),
          itemCount: pastNotifications.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final notification = pastNotifications[index];
            final dateStr = '${notification.scheduledFor.day}/${notification.scheduledFor.month}/${notification.scheduledFor.year} ${notification.scheduledFor.hour.toString().padLeft(2, '0')}:${notification.scheduledFor.minute.toString().padLeft(2, '0')}';

            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).brightness == Brightness.dark
                    ? AppTheme.darkCard
                    : Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryColor.withValues(alpha: 0.05),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          notification.title,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primaryColor,
                          ),
                        ),
                      ),
                      Text(
                        dateStr,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    notification.body,
                    style: theme.textTheme.bodyMedium,
                  ),
                  if (notification.relatedScore != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        'Baz alınan puan: ${notification.relatedScore}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }
}
