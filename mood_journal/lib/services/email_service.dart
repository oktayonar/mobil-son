import 'dart:typed_data';
import 'package:mailer/mailer.dart';
import 'package:mailer/smtp_server.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/journal_entry.dart';
import 'auth_service.dart';
import 'pdf_service.dart';

/// Danışman e-posta adresini yerel olarak saklama ve
/// mood kayıtlarını Gmail SMTP ile danışmana iletme işlemlerini yönetir.
class EmailService {
  static const _prefKeyConsultantEmail = 'consultant_email';
  static const _prefKeySenderEmail = 'sender_email';
  static const _prefKeySenderPassword = 'sender_app_password';

  // ─── Danışman e-posta adresi (kaydet / oku) ───

  Future<String?> getConsultantEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefKeyConsultantEmail);
  }

  Future<void> saveConsultantEmail(String email) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKeyConsultantEmail, email);
  }

  // ─── Gönderici bilgileri (kaydet / oku) ───

  Future<String?> getSenderEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefKeySenderEmail);
  }

  Future<void> saveSenderEmail(String email) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKeySenderEmail, email);
  }

  Future<String?> getSenderPassword() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefKeySenderPassword);
  }

  Future<void> saveSenderPassword(String password) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKeySenderPassword, password);
  }

  // ─── Tüm ayarların yapılandırılmış olup olmadığını kontrol et ───

  /// Danışman e-postası, gönderici e-postası ve şifre hepsi doluysa `true` döner.
  Future<bool> isConfigured() async {
    final consultant = await getConsultantEmail();
    final sender = await getSenderEmail();
    final password = await getSenderPassword();
    return consultant != null &&
        consultant.isNotEmpty &&
        sender != null &&
        sender.isNotEmpty &&
        password != null &&
        password.isNotEmpty;
  }

  // ─── Son Kaydı Danışmana Otomatik Gönder ───

  /// Form doldurulduktan hemen sonra çağrılır.
  /// Sadece yeni eklenen [latestEntry]'yi PDF'e çevirip gönderir.
  /// Ayarlar eksikse sessizce çıkar (hata fırlatmaz).
  Future<void> sendLatestEntryReport({
    required JournalEntry latestEntry,
  }) async {
    final configured = await isConfigured();
    if (!configured) return;

    final consultantEmail = (await getConsultantEmail())!;
    final senderEmail = (await getSenderEmail())!;
    final senderAppPassword = (await getSenderPassword())!;

    final now = DateTime.now();
    final entryDay = DateTime(
        latestEntry.date.year, latestEntry.date.month, latestEntry.date.day);
    final entryDayEnd = entryDay.add(const Duration(days: 1));

    final Uint8List pdfBytes = await PdfService().generatePdfBytes(
      entries: [latestEntry],
      startDate: entryDay,
      endDate: entryDayEnd,
      averageMood: latestEntry.moodScore.toDouble(),
      topTriggers: [
        {'trigger': latestEntry.trigger, 'count': 1}
      ],
    );

    final smtpServer = gmail(senderEmail, senderAppPassword);

    final dateStr =
        '${now.day.toString().padLeft(2, '0')}.${now.month.toString().padLeft(2, '0')}.${now.year}';
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    final authService = AuthService();
    final userName = authService.currentUser?.displayName ?? 'kullanıcı';

    final message = Message()
      ..from = Address(senderEmail, 'MoodJournal')
      ..recipients.add(consultantEmail)
      ..subject = 'MoodJournal – Yeni Duygu Kaydı ($dateStr $timeStr)'
      ..text = '''Sayın Danışman,

$dateStr $timeStr itibarıyla $userName yeni bir duygu kaydı oluşturdu. Kayıt detayları ekte PDF olarak sunulmuştur.

Kayıt Özeti:
• Tarih / Saat   : $dateStr $timeStr
• Duygu Skoru    : ${latestEntry.moodScore} / 10
• Tetikleyici    : ${latestEntry.trigger}
${latestEntry.notes != null && latestEntry.notes!.isNotEmpty ? '• Not            : ${latestEntry.notes}' : ''}${latestEntry.copingStrategy != null && latestEntry.copingStrategy!.isNotEmpty ? '\n• Baş Etme Str.  : ${latestEntry.copingStrategy}' : ''}

Bu e-posta MoodJournal uygulaması tarafından otomatik olarak gönderilmiştir.
'''
      ..attachments = [
        StreamAttachment(
          Stream.fromIterable([pdfBytes]),
          'application/pdf',
          fileName: 'MoodJournal_Kayit_${dateStr}_$timeStr.pdf',
        ),
      ];

    await send(message, smtpServer);
  }

  // ─── Bugünün Raporunu Danışmana Gönder (geçmişe yönelik yardımcı) ───

  /// [todayEntries] bugünün kayıtlarıdır.
  Future<void> sendDailyReportToConsultant({
    required List<JournalEntry> todayEntries,
    required List<Map<String, dynamic>> topTriggers,
    required String senderEmail,
    required String senderAppPassword,
    required String consultantEmail,
  }) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    final double avgMood = todayEntries.isNotEmpty
        ? todayEntries.map((e) => e.moodScore).reduce((a, b) => a + b) /
            todayEntries.length
        : 0.0;

    final Uint8List pdfBytes = await PdfService().generatePdfBytes(
      entries: todayEntries,
      startDate: today,
      endDate: tomorrow,
      averageMood: avgMood,
      topTriggers: topTriggers,
    );

    final smtpServer = gmail(senderEmail, senderAppPassword);

    final dateStr =
        '${now.day.toString().padLeft(2, '0')}.${now.month.toString().padLeft(2, '0')}.${now.year}';

    final authService = AuthService();
    final userName = authService.currentUser?.displayName ?? 'kullanıcı';

    final message = Message()
      ..from = Address(senderEmail, 'MoodJournal')
      ..recipients.add(consultantEmail)
      ..subject = 'MoodJournal – Günlük Duygusal Sağlık Raporu ($dateStr)'
      ..text = '''Sayın Danışman,

$userName adlı kullanıcının $dateStr tarihine ait duygusal sağlık raporu ekte PDF olarak sunulmuştur.

Rapor Özeti:
• Toplam Kayıt : ${todayEntries.length}
• Ortalama Duygu Skoru : ${avgMood.toStringAsFixed(1)} / 10

Bu e-posta MoodJournal uygulaması tarafından otomatik olarak gönderilmiştir.
'''
      ..attachments = [
        StreamAttachment(
          Stream.fromIterable([pdfBytes]),
          'application/pdf',
          fileName: 'MoodJournal_Rapor_$dateStr.pdf',
        ),
      ];

    await send(message, smtpServer);
  }
}
