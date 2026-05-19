import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'dart:math';
import '../models/app_notification.dart';
import '../models/journal_entry.dart';

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  bool _isInitialized = false;

  Future<void> init() async {
    if (_isInitialized) return;

    tz.initializeTimeZones();

    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _notifications.initialize(
      initSettings,
      onDidReceiveNotificationResponse: _onNotificationTapped,
    );

    _isInitialized = true;
  }

  void _onNotificationTapped(NotificationResponse response) {
    debugPrint('Bildirime dokunuldu: ${response.payload}');
  }

  Future<void> cancelAllReminders() async {
    await _notifications.cancelAll();
    
    // Ayrıca Firestore'daki "scheduled" bildirimleri temizleyelim.
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final collection = FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .collection('notifications');
            
        final snapshot = await collection.where('scheduled_for', isGreaterThan: Timestamp.now()).get();
        for (var doc in snapshot.docs) {
          await doc.reference.delete();
        }
      }
    } catch (e) {
      debugPrint('Firestore temizlik hatası: $e');
    }
  }

  Future<bool> requestPermission() async {
    final android = _notifications.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      return granted ?? false;
    }

    return true;
  }

  Future<void> showTestNotification() async {
    const androidDetails = AndroidNotificationDetails(
      'mood_journal_test',
      'Test Bildirimi',
      channelDescription: 'Test bildirimi',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    const notificationDetails = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    await _notifications.show(
      999,
      'MoodJournal 💙',
      'Bildirimler başarıyla ayarlandı! Artık hatırlatıcılar alacaksınız.',
      notificationDetails,
    );
  }

  /// App ilk açıldığında veya yeni form kaydedildiğinde çağrılmalı.
  Future<void> updateSchedules() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('reminders_enabled') ?? false;
    
    await cancelAllReminders();
    if (!enabled) return;

    final hour = prefs.getInt('reminder_hour') ?? 20;
    final minute = prefs.getInt('reminder_minute') ?? 0;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // En son form puanını al
    int lastScore = 5; // varsayılan
    try {
      final entriesSnapshot = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('journal_entries')
          .orderBy('date', descending: true)
          .limit(1)
          .get();
          
      if (entriesSnapshot.docs.isNotEmpty) {
        final lastEntry = JournalEntry.fromDocument(entriesSnapshot.docs.first);
        lastScore = lastEntry.moodScore;
      }
    } catch (e) {
      debugPrint('En son form puanı alınamadı: $e');
    }

    final now = DateTime.now();
    
    for (int i = 0; i < 7; i++) {
      // Bugünü veya sonraki günleri kontrol et
      var scheduleDate = DateTime(now.year, now.month, now.day, hour, minute).add(Duration(days: i));
      
      // Eğer bugünün bildirim saati geçmişse bugünü atla
      if (scheduleDate.isBefore(now)) {
        continue;
      }

      int assumedScore = lastScore;
      if (i == 0) {
        // Bugün: Kullanıcı bugün henüz form doldurmadı (aksi takdirde isBefore(now) kontrolü veya entry kaydetme iptali olurdu)
        // Bugün için hala "dünkü" skoru baz alır.
        assumedScore = lastScore; 
      } else if (i == 1) {
        // Yarın (eğer bugün form doldurmazsa 1 gün eksik)
        assumedScore = lastScore;
      } else {
        // 2 gün veya daha uzun süre eksik
        assumedScore = max(1, lastScore - 2);
      }

      String title = assumedScore <= 3 ? "Bugün nasıl hissediyorsun? 💙" : "Harika görünüyorsun! 🌟";
      String body = assumedScore <= 3 
          ? "Son zamanlarda biraz zorlanmış gibisin. Gel ve içini dök, iyi gelebilir."
          : "Kendini iyi hissetmeni görmeyi seviyoruz. Bugün de duygularını kaydetmek ister misin?";

      await _scheduleNotificationForDate(
        id: i, 
        userId: user.uid,
        date: scheduleDate, 
        title: title, 
        body: body, 
        assumedScore: assumedScore
      );
    }
  }

  Future<void> _scheduleNotificationForDate({
    required int id,
    required String userId,
    required DateTime date,
    required String title,
    required String body,
    required int assumedScore,
  }) async {
    final tzDate = tz.TZDateTime.from(date, tz.local);
    
    const androidDetails = AndroidNotificationDetails(
      'mood_journal_dynamic',
      'Dinamik Hatırlatıcılar',
      channelDescription: 'Duruma bağlı duygu kaydı hatırlatıcıları',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );
    const iosDetails = DarwinNotificationDetails(
      presentAlert: true, presentBadge: true, presentSound: true,
    );
    const notificationDetails = NotificationDetails(android: androidDetails, iOS: iosDetails);

    await _notifications.zonedSchedule(
      id,
      title,
      body,
      tzDate,
      notificationDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      payload: 'scheduled_reminder_$id',
    );

    // Veritabanına "scheduled" olarak kaydet
    final appNotification = AppNotification(
      userId: userId,
      title: title,
      body: body,
      scheduledFor: date,
      relatedScore: assumedScore,
    );

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .collection('notifications')
          .add(appNotification.toMap());
    } catch (e) {
      debugPrint('Bildirim Firestore a kaydedilemedi: $e');
    }
  }

  /// Kullanıcı formu doldurduktan sonra çağrılacak.
  Future<void> onEntrySaved(int newScore) async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool('reminders_enabled') ?? false;
    if (!enabled) return;

    final hour = prefs.getInt('reminder_hour') ?? 20;
    final minute = prefs.getInt('reminder_minute') ?? 0;
    
    final now = DateTime.now();
    final notificationTimeToday = DateTime(now.year, now.month, now.day, hour, minute);

    // "Kullanıcı, ayarlarda belirttiği bildirim saatinden önce form doldurursa 
    // form doldurulmasının hemen ardından bildirim verilsin."
    if (now.isBefore(notificationTimeToday)) {
      await _showImmediateAfterFormNotification(newScore);
    }

    // Gelecek bildirimleri yeni skora göre güncelle
    await updateSchedules();
  }

  Future<void> _showImmediateAfterFormNotification(int score) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    String title = "Teşekkürler! 🎉";
    String body = "Bugün nasıl hissettiğini bizimle paylaştığın için teşekkür ederiz. Adım adım ilerliyorsun!";
    if (score <= 3) {
      body = "Bugün kendini çok iyi hissetmesen de, duygularını paylaşmak büyük bir adımdı.";
    }

    const androidDetails = AndroidNotificationDetails(
      'mood_journal_immediate',
      'Anında Bildirim',
      channelDescription: 'Form doldurulduktan sonraki bildirim',
      importance: Importance.high,
      priority: Priority.high,
      icon: '@mipmap/ic_launcher',
    );
    const notificationDetails = NotificationDetails(
      android: androidDetails, 
      iOS: DarwinNotificationDetails(),
    );

    await _notifications.show(
      1000, // Özel bir id
      title,
      body,
      notificationDetails,
    );

    // Veritabanına kaydet
    final appNotification = AppNotification(
      userId: user.uid,
      title: title,
      body: body,
      scheduledFor: DateTime.now(),
      isRead: true, // Zaten gösterildi
      relatedScore: score,
    );

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('notifications')
          .add(appNotification.toMap());
    } catch (e) {
      debugPrint('Anında bildirim kaydedilemedi: $e');
    }
  }
}
