import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_theme.dart';
import '../main.dart';
import '../providers/journal_provider.dart';
import '../services/pdf_service.dart';
import '../services/notification_service.dart';
import '../services/auth_service.dart';
import '../services/email_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _remindersEnabled = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 20, minute: 0);
  bool _isGeneratingPdf = false;

  // PDF tarih aralığı
  DateTime _pdfStartDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _pdfEndDate = DateTime.now();

  // Danışman iletişim bilgileri
  final _consultantEmailController = TextEditingController();
  final _senderEmailController = TextEditingController();
  final _senderPasswordController = TextEditingController();
  bool _senderPasswordVisible = false;
  bool _consultantInfoSaved = false;

  final _emailService = EmailService();

  @override
  void initState() {
    super.initState();
    _loadSavedEmailSettings();
  }

  Future<void> _loadSavedEmailSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final remEnabled = prefs.getBool('reminders_enabled') ?? false;
    final remHour = prefs.getInt('reminder_hour') ?? 20;
    final remMinute = prefs.getInt('reminder_minute') ?? 0;
    
    final consultant = await _emailService.getConsultantEmail();
    final sender = await _emailService.getSenderEmail();
    final password = await _emailService.getSenderPassword();
    if (mounted) {
      setState(() {
        _remindersEnabled = remEnabled;
        _reminderTime = TimeOfDay(hour: remHour, minute: remMinute);
        if (consultant != null) _consultantEmailController.text = consultant;
        if (sender != null) _senderEmailController.text = sender;
        if (password != null) _senderPasswordController.text = password;
        _consultantInfoSaved = consultant != null && consultant.isNotEmpty;
      });
    }
  }

  @override
  void dispose() {
    _consultantEmailController.dispose();
    _senderEmailController.dispose();
    _senderPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Ayarlar', style: theme.textTheme.headlineLarge),
              const SizedBox(height: 24),

              // ─── Tema ───
              _buildSectionTitle(context, '🎨 Görünüm'),
              const SizedBox(height: 12),
              _buildCard(
                context,
                child: Column(
                  children: [
                    _buildThemeOption(context, 'Sistem', ThemeMode.system, Icons.phone_android_rounded),
                    const Divider(height: 1),
                    _buildThemeOption(context, 'Açık Tema', ThemeMode.light, Icons.light_mode_rounded),
                    const Divider(height: 1),
                    _buildThemeOption(context, 'Koyu Tema', ThemeMode.dark, Icons.dark_mode_rounded),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ─── Hatırlatıcı ───
              _buildSectionTitle(context, '🔔 Hatırlatıcılar'),
              const SizedBox(height: 12),
              _buildCard(
                context,
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('Günlük Hatırlatıcı'),
                      subtitle: Text('Her gün ${_reminderTime.format(context)}'),
                      value: _remindersEnabled,
                      activeTrackColor: AppTheme.primaryColor.withValues(alpha: 0.5),
                      activeThumbColor: AppTheme.primaryColor,
                      onChanged: (val) async {
                        setState(() => _remindersEnabled = val);
                        final prefs = await SharedPreferences.getInstance();
                        await prefs.setBool('reminders_enabled', val);
                        if (val) {
                          await NotificationService().requestPermission();
                          await NotificationService().updateSchedules();
                          if (!context.mounted) return;
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('✅ Hatırlatıcı ayarlandı!'),
                                backgroundColor: AppTheme.accentGreen,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            );
                          }
                        } else {
                          await NotificationService().cancelAllReminders();
                        }
                      },
                    ),
                    if (_remindersEnabled) ...[
                      const Divider(height: 1),
                      ListTile(
                        title: const Text('Hatırlatıcı Saati'),
                        trailing: Text(
                          _reminderTime.format(context),
                          style: TextStyle(
                            color: AppTheme.primaryColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onTap: () async {
                          final time = await showTimePicker(
                              context: context, initialTime: _reminderTime);
                          if (time != null) {
                            setState(() => _reminderTime = time);
                            final prefs = await SharedPreferences.getInstance();
                            await prefs.setInt('reminder_hour', time.hour);
                            await prefs.setInt('reminder_minute', time.minute);
                            await NotificationService().updateSchedules();
                          }
                        },
                      ),
                      const Divider(height: 1),
                      ListTile(
                        title: const Text('Test Bildirimi'),
                        trailing: const Icon(Icons.send_rounded,
                            color: AppTheme.primaryColor),
                        onTap: () => NotificationService().showTestNotification(),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ─── Danışman İletişim ───
              _buildSectionTitle(context, '👨‍⚕️ Danışman Contact'),
              const SizedBox(height: 8),
              Text(
                'Danışmanınızın Gmail adresini ve kendi Gmail uygulama şifrenizi girin. '
                'Ayarlar kaydedildiğinde, her yeni duygu kaydı oluşturduğunuzda danışmanınıza otomatik olarak e-posta ile bildirilecektir.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 12),
              _buildCard(
                context,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Danışman e-postası
                      TextField(
                        controller: _consultantEmailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'Danışman Gmail Adresi',
                          hintText: 'danisman@gmail.com',
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                                color: AppTheme.primaryColor, width: 2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Gönderici e-postası
                      TextField(
                        controller: _senderEmailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'Gönderici Gmail Adresiniz',
                          hintText: 'siz@gmail.com',
                          prefixIcon: const Icon(Icons.email_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                                color: AppTheme.primaryColor, width: 2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Gmail App Password
                      TextField(
                        controller: _senderPasswordController,
                        obscureText: !_senderPasswordVisible,
                        decoration: InputDecoration(
                          labelText: 'Gmail Uygulama Şifresi (App Password)',
                          hintText: 'xxxx xxxx xxxx xxxx',
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          helperText: 'Google Hesabı › Güvenlik › Uygulama Şifreleri',
                          helperMaxLines: 2,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: const BorderSide(
                                color: AppTheme.primaryColor, width: 2),
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(
                              _senderPasswordVisible
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                            ),
                            onPressed: () => setState(
                                () => _senderPasswordVisible = !_senderPasswordVisible),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Kaydet butonu
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _saveConsultantInfo,
                          icon: const Icon(Icons.save_rounded),
                          label: const Text('Kaydet'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                            side: const BorderSide(
                                color: AppTheme.primaryColor),
                            foregroundColor: AppTheme.primaryColor,
                          ),
                        ),
                      ),

                      // Kayıt durumu göstergesi
                      if (_consultantInfoSaved) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.check_circle_rounded,
                                color: AppTheme.accentGreen, size: 16),
                            const SizedBox(width: 6),
                            Text(
                              'Danışman bilgileri kaydedildi',
                              style: TextStyle(
                                  color: AppTheme.accentGreen,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // ─── PDF Rapor ───
              _buildSectionTitle(context, '📄 PDF Rapor'),
              const SizedBox(height: 12),
              _buildCard(
                context,
                child: Column(
                  children: [
                    ListTile(
                      title: const Text('Başlangıç Tarihi'),
                      trailing: Text(
                        '${_pdfStartDate.day}/${_pdfStartDate.month}/${_pdfStartDate.year}',
                        style: TextStyle(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: _pdfStartDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now(),
                        );
                        if (date != null) setState(() => _pdfStartDate = date);
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      title: const Text('Bitiş Tarihi'),
                      trailing: Text(
                        '${_pdfEndDate.day}/${_pdfEndDate.month}/${_pdfEndDate.year}',
                        style: TextStyle(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onTap: () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: _pdfEndDate,
                          firstDate: _pdfStartDate,
                          lastDate: DateTime.now(),
                        );
                        if (date != null) setState(() => _pdfEndDate = date);
                      },
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: _isGeneratingPdf ? null : _generatePdf,
                          icon: _isGeneratingPdf
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                      color: Colors.white, strokeWidth: 2))
                              : const Icon(Icons.picture_as_pdf_rounded),
                          label: Text(
                              _isGeneratingPdf ? 'Oluşturuluyor...' : 'Rapor Oluştur'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ─── Hakkında ───
              _buildSectionTitle(context, 'ℹ️ Hakkında'),
              const SizedBox(height: 12),
              _buildCard(
                context,
                child: Column(
                  children: [
                    const ListTile(
                        title: Text('Uygulama'),
                        trailing: Text('MoodJournal v1.0.0')),
                    const Divider(height: 1),
                    const ListTile(
                      title: Text('Açıklama'),
                      subtitle: Text(
                          'Psikiyatrik rahatsızlıkları olan bireyler için duygusal sağlık takip uygulaması.'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // ─── Hesap / Çıkış ───
              _buildSectionTitle(context, '👤 Kullanıcı Bilgileri & Hesap'),
              const SizedBox(height: 12),
              _buildCard(
                context,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.person_rounded, color: AppTheme.primaryColor),
                      title: const Text('İsim Soyisim'),
                      subtitle: Text(AuthService().currentUser?.displayName ?? 'Belirtilmemiş'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.email_rounded, color: AppTheme.primaryColor),
                      title: const Text('E-posta'),
                      subtitle: Text(AuthService().currentUser?.email ?? 'Belirtilmemiş'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.logout_rounded, color: Colors.redAccent),
                      title: const Text('Çıkış Yap',
                          style: TextStyle(
                              color: Colors.redAccent, fontWeight: FontWeight.w600)),
                  onTap: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Çıkış Yap'),
                        content: const Text(
                            'Hesabınızdan çıkış yapmak istediğinize emin misiniz?'),
                        actions: [
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text('İptal')),
                          TextButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              child: const Text('Çıkış',
                                  style: TextStyle(color: Colors.red))),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await AuthService().signOut();
                    }
                  },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }

  // ─── Danışman bilgilerini kaydet ───
  Future<void> _saveConsultantInfo() async {
    final consultant = _consultantEmailController.text.trim();
    final sender = _senderEmailController.text.trim();
    final password = _senderPasswordController.text.trim();

    if (consultant.isEmpty || sender.isEmpty || password.isEmpty) {
      _showSnackBar('Lütfen tüm alanları doldurun.', isError: true);
      return;
    }

    if (!_isValidEmail(consultant) || !_isValidEmail(sender)) {
      _showSnackBar('Geçerli bir Gmail adresi girin.', isError: true);
      return;
    }

    await _emailService.saveConsultantEmail(consultant);
    await _emailService.saveSenderEmail(sender);
    await _emailService.saveSenderPassword(password);

    if (mounted) {
      setState(() => _consultantInfoSaved = true);
      _showSnackBar('✅ Danışman bilgileri kaydedildi!');
    }
  }

  // ─── PDF Rapor Oluştur ───
  Future<void> _generatePdf() async {
    setState(() => _isGeneratingPdf = true);

    try {
      final provider = context.read<JournalProvider>();
      final entries =
          await provider.getEntriesByDateRange(_pdfStartDate, _pdfEndDate);
      final topTriggers = await provider.getTopTriggers(limit: 5);

      if (entries.isEmpty) {
        if (mounted) {
          _showSnackBar('Bu tarih aralığında kayıt bulunamadı', isError: true);
        }
        return;
      }

      final avgMood = entries.map((e) => e.moodScore).reduce((a, b) => a + b) /
          entries.length;

      await PdfService().generateAndShareReport(
        entries: entries,
        startDate: _pdfStartDate,
        endDate: _pdfEndDate,
        averageMood: avgMood,
        topTriggers: topTriggers,
      );
    } catch (e) {
      if (mounted) {
        _showSnackBar('Hata: $e', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isGeneratingPdf = false);
    }
  }

  // ─── Yardımcılar ───

  bool _isValidEmail(String email) {
    return RegExp(r'^[\w\.\+\-]+@[\w\-]+\.[a-zA-Z]{2,}$').hasMatch(email);
  }

  void _showSnackBar(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : AppTheme.accentGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  Widget _buildSectionTitle(BuildContext context, String title) {
    return Text(title, style: Theme.of(context).textTheme.titleLarge);
  }

  Widget _buildCard(BuildContext context, {required Widget child}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkCard : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withValues(alpha: 0.15)
                : Colors.grey.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: ClipRRect(borderRadius: BorderRadius.circular(16), child: child),
    );
  }

  Widget _buildThemeOption(
      BuildContext context, String label, ThemeMode mode, IconData icon) {
    final currentMode = MoodJournalApp.themeNotifier.value;
    final isSelected = currentMode == mode;

    return ListTile(
      leading: Icon(icon, color: isSelected ? AppTheme.primaryColor : null),
      title: Text(label),
      trailing: isSelected
          ? const Icon(Icons.check_circle_rounded, color: AppTheme.primaryColor)
          : null,
      onTap: () {
        MoodJournalApp.themeNotifier.value = mode;
        setState(() {});
      },
    );
  }
}
