/// حالة التطبيق العامة (المستخدم، الثيم، اللغة، الإعدادات، والمستودعات).
/// تُستخدم عبر ChangeNotifier وتُوفّر عبر InheritedWidget في شجر التطبيق.
library glowara.state;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:glowara/core/db/legacy_migration.dart';
import 'package:glowara/core/db/local_database.dart';
import 'package:glowara/core/models/app_models.dart';
import 'package:glowara/core/repositories/appointment_repository.dart';
import 'package:glowara/core/repositories/auth_repository.dart';
import 'package:glowara/core/repositories/care_repository.dart';
import 'package:glowara/core/repositories/habit_repository.dart';
import 'package:glowara/core/repositories/health_repository.dart';
import 'package:glowara/core/repositories/journal_repository.dart';
import 'package:glowara/core/repositories/language_repository.dart';
import 'package:glowara/core/repositories/progress_repository.dart';
import 'package:glowara/core/repositories/settings_repository.dart';
import 'package:glowara/core/repositories/study_repository.dart';
import 'package:glowara/core/repositories/task_repository.dart';
import 'package:glowara/core/repositories/worship_repository.dart';
import 'package:glowara/core/security/privacy_service.dart';
import 'package:glowara/core/services/notification_service.dart';
import 'package:glowara/core/services/prayer_service.dart';
import 'package:glowara/core/services/quran_service.dart';
import 'package:glowara/core/services/reminder_types.dart';
import 'package:glowara/core/services/widget_sync.dart';
import 'package:glowara/core/utils/app_log.dart';

class AppState extends ChangeNotifier {
  AppState({
    required this.db,
    required this.auth,
    required this.settings,
    required this.privacy,
    required this.tasks,
    required this.habits,
    required this.worship,
    required this.journal,
    required this.study,
    required this.care,
    required this.health,
    required this.language,
    required this.progress,
    QuranService? quran,
    this.scheduler,
  }) : quran = quran ?? BundledQuranService();

  final LocalDatabase db;
  final QuranService quran;

  /// مجدول التذكيرات (اختياري؛ لا يوجد في الاختبارات).
  final ReminderScheduler? scheduler;
  final AuthRepository auth;
  final SettingsRepository settings;
  final PrivacyService privacy;
  final TaskRepository tasks;
  final HabitRepository habits;
  final WorshipRepository worship;
  final JournalRepository journal;
  final StudyRepository study;
  final CareRepository care;
  final HealthRepository health;
  final LanguageRepository language;
  final ProgressRepository progress;

  AppUser? _user;
  bool _isLoading = true;
  String? _initError;

  String _locale = 'ar';
  String _themeId = 'serene';
  ThemeMode _themeMode = ThemeMode.system;
  ReminderSettings _reminders = const ReminderSettings();
  DisplaySettings _display = const DisplaySettings();
  int _waterGoalMl = 2000;
  int _cupSizeMl = 250;
  bool _pinSet = false;
  bool _appLock = false;

  AppUser? get user => _user;
  bool get isLoading => _isLoading;
  String? get initError => _initError;

  String get locale => _locale;
  String get themeId => _themeId;
  ThemeMode get themeMode => _themeMode;
  ReminderSettings get reminders => _reminders;
  DisplaySettings get display => _display;
  int get waterGoalMl => _waterGoalMl;
  int get cupSizeMl => _cupSizeMl;
  bool get pinSet => _pinSet;

  /// قفل التطبيق كله بالرمز نفسه (على هذا الجهاز). لا يعمل دون رمز مضبوط.
  bool get appLockEnabled => _appLock && _pinSet;

  bool get isLoggedIn => _user != null;

  /// معرف المستخدم الحالي (لازم لأن التطبيق يتطلب حسابًا محليًا).
  String get userId => _user?.id ?? 'local';

  /// تهيئة الحالة عند تشغيل التطبيق.
  Future<void> initialize() async {
    // لا نُظهر شاشة تحميل عند إعادة التهيئة بعد الاستيراد: الشاشة الحالية
    // ستبقى حيّة، ثم تُحدَّث بياناتها بعد انتهاء العملية.
    if (_user == null) {
      _isLoading = true;
      notifyListeners();
    }
    try {
      _user = await auth.currentUser();
      _locale = (await settings.get<String>('locale')) ?? 'ar';
      _themeId = (await settings.get<String>('themeId')) ?? 'serene';
      final mode = await settings.get<String>('themeMode');
      _themeMode = switch (mode) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };
      _reminders = await settings.reminders();
      _display = await settings.display();
      _waterGoalMl = await settings.waterGoalMl();
      _cupSizeMl = await settings.cupSizeMl();
      _pinSet = await privacy.isPinSet();
      _appLock = (await db.getSetting('applock_enabled')) == true;
      _initError = null;
      _applyReminders();
    } catch (e) {
      _initError = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------------------
  // المصادقة
  // ---------------------------------------------------------------------------

  Future<AuthResult> login({required String email, required String password}) async {
    final result = await auth.login(email: email, password: password);
    if (result.ok) {
      _user = result.user;
      notifyListeners();
    }
    return result;
  }

  Future<AuthResult> register({
    required String email,
    required String password,
    required String name,
  }) async {
    final result = await auth.register(email: email, password: password, name: name);
    if (result.ok) {
      _user = result.user;
      notifyListeners();
    }
    return result;
  }

  Future<void> logout() async {
    await auth.logout();
    await WidgetSync.clearForLogout();
    _user = null;
    notifyListeners();
  }

  /// حذف الحساب الحالي وبياناته فقط.
  ///
  /// إن لم يبقَ أي حساب على الجهاز بعد الحذف تُمسح أيضًا التفضيلات المشتركة
  /// (اللغة، الثيم، الرمز...) فيعود التطبيق كأنه جديد. أما إن بقيت حسابات
  /// أخرى فتبقى تفضيلات الجهاز كما هي.
  Future<void> deleteAccount() async {
    final id = _user?.id;
    if (id == null) return;
    await auth.deleteAccount(id);
    await WidgetSync.clearForLogout();
    if (!await auth.hasAccounts()) {
      await db.clearAll();
      await _clearLegacyData();
      _resetDevicePreferences();
    }
    _user = null;
    notifyListeners();
  }

  Future<void> updateDisplayName(String name) async {
    if (_user == null) return;
    _user = _user!.copyWith(displayName: name, lastModified: DateTime.now());
    await auth.updateProfile(_user!);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // التفضيلات
  // ---------------------------------------------------------------------------

  Future<void> setLocale(String locale) async {
    _locale = locale;
    await settings.set('locale', locale);
    _applyReminders();
    notifyListeners();
  }

  Future<void> setTheme(String themeId, ThemeMode mode) async {
    _themeId = themeId;
    _themeMode = mode;
    await settings.set('themeId', themeId);
    await settings.set(
      'themeMode',
      mode == ThemeMode.light ? 'light' : mode == ThemeMode.dark ? 'dark' : 'system',
    );
    notifyListeners();
  }

  Future<void> setReminders(ReminderSettings value) async {
    _reminders = value;
    await settings.saveReminders(value);
    await _applyRemindersNow();
    notifyListeners();
  }

  /// يعيد جدولة التذكيرات دون انتظار (عند فتح التطبيق وتغيير اللغة).
  /// يعيد جدولة كل التذكيرات (يُستدعى بعد حفظ موعد أو حذفه).
  Future<void> refreshReminders() => _applyRemindersNow();

  void _applyReminders() {
    _applyRemindersNow();
  }

  Future<void> _applyRemindersNow() async {
    final sched = scheduler;
    if (sched == null) return;
    try {
      final method = await settings.get<String>('prayer_method');
      final plan = PrayerPlan(
        cityId: (await settings.get<String>('prayer_city')) ?? kDefaultPrayerCity,
        method: kPrayerMethods.containsKey(method) ? method! : kDefaultPrayerMethod,
        hanafi: (await settings.get<String>('prayer_madhab')) == 'hanafi',
      );
      // تذكيرات المواعيد القادمة للحساب الحالي (تُعاد جدولتها مع كل تطبيق للتذكيرات).
      final once = _user == null
          ? const <OneOffReminder>[]
          : await AppointmentRepository(db).upcomingReminders(_user!.id, now: DateTime.now(), arabic: _locale == 'ar');
      await sched.apply(_reminders, arabic: _locale == 'ar', prayer: plan, oneOff: once);
    } catch (e, st) {
      logError('AppState.applyReminders', e, st);
    }
  }

  Future<void> setDisplay(DisplaySettings value) async {
    _display = value;
    await settings.saveDisplay(value);
    notifyListeners();
  }

  Future<void> setWaterGoalMl(int value) async {
    _waterGoalMl = value.clamp(500, 6000).toInt();
    await settings.setWaterGoalMl(_waterGoalMl);
    notifyListeners();
  }

  Future<void> setCupSizeMl(int value) async {
    _cupSizeMl = value.clamp(100, 1000).toInt();
    await settings.setCupSizeMl(_cupSizeMl);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // الخصوصية
  // ---------------------------------------------------------------------------

  Future<void> setPin(String pin) async {
    await privacy.setPin(pin);
    _pinSet = true;
    notifyListeners();
  }

  PinCheck _lastPinCheck = PinCheck.ok;

  Future<bool> verifyPin(String pin) async {
    _lastPinCheck = await privacy.verifyPinDetailed(pin);
    return _lastPinCheck == PinCheck.ok;
  }

  /// مفتاح رسالة الخطأ المناسبة بعد فشل التحقق من الرمز:
  /// `pinLocked` أثناء القفل المؤقت، وإلا `wrongPin`.
  Future<String> pinFailureMessageKey() async {
    // عطل داخلي في الاشتقاق: ليس «رمزًا خاطئًا» ولم يُحتسب محاولة.
    if (_lastPinCheck == PinCheck.error) return 'pinCheckError';
    final remaining = await privacy.lockRemaining();
    return remaining > Duration.zero ? 'pinLocked' : 'wrongPin';
  }

  Future<void> setAppLock(bool value) async {
    if (value && !_pinSet) return;
    await db.setSetting('applock_enabled', value);
    _appLock = value;
    notifyListeners();
  }

  Future<void> removePin() async {
    await privacy.removePin();
    _pinSet = false;
    _appLock = false;
    await db.setSetting('applock_enabled', false);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // إدارة البيانات
  // ---------------------------------------------------------------------------

  /// يصدّر بيانات **الحساب الحالي فقط**. الملف JSON نصي غير مشفّر.
  /// [includeAllAccounts] يصدّر بيانات كل الحسابات المحلية ولا يُستعمل في الواجهة.
  Future<String> exportData({bool includeAllAccounts = false}) async {
    final data = await db.exportAll(
      onlyUserId: includeAllAccounts || _user == null ? null : _user!.id,
    );
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  /// يستورد نسخة إلى الحساب الحالي. إن كانت من حساب آخر أو مصدرها مجهول يرمي
  /// [ImportSourceMismatch] ولا يغيّر شيئًا حتى تؤكد المستخدمة ([confirmedDifferentSource]).
  Future<int> importData(String source, {bool confirmedDifferentSource = false}) async {
    if (_user == null) {
      throw StateError('Login is required before importing data');
    }
    final decoded = jsonDecode(source);
    if (decoded is! Map) {
      throw const FormatException('JSON root must be an object');
    }
    final data = Map<String, dynamic>.from(decoded);
    if (data['app'] != 'glowara') {
      throw const FormatException('This is not a Glowara backup');
    }
    final count = await db.importAll(
      data,
      targetUserId: userId,
      allowDifferentSource: confirmedDifferentSource,
    );
    await initialize();
    return count;
  }

  Future<void> clearAllData() async {
    await db.clearAll();
    await _clearLegacyData();
    _user = null;
    _resetDevicePreferences();
    notifyListeners();
  }

  /// يمسح مفاتيح النسخة القديمة (shared_preferences). فشله لا يمنع اكتمال الحذف.
  Future<void> _clearLegacyData() async {
    try {
      await LegacyMigration.clearLegacy();
    } catch (e, st) {
      logError('AppState.clearLegacy', e, st);
    }
  }

  /// يعيد تفضيلات الجهاز في الذاكرة إلى قيمها الافتراضية.
  void _resetDevicePreferences() {
    _pinSet = false;
    _appLock = false;
    _locale = 'ar';
    _themeId = 'serene';
    _themeMode = ThemeMode.system;
    _reminders = const ReminderSettings();
    _display = const DisplaySettings();
    _waterGoalMl = 2000;
    _cupSizeMl = 250;
  }

  Future<int> storageBytes() => db.estimatedSizeBytes();

  /// تُستدعى بعد أي تعديل في البيانات لإعادة بناء الشاشات المعتمدة.
  void refresh() => notifyListeners();

  /// الوصول إلى الحالة المشتركة من شجرة الواجهة.
  static AppState of(BuildContext context) => AppStateProvider.of(context);

  /// مثل [of] لكن يرجع null بدل الفشل إن لم يوجد مزوّد.
  static AppState? maybeOf(BuildContext context) => AppStateProvider.maybeOf(context);
}

/// توفير AppState للشجرة عبر InheritedNotifier.
/// يستمع إلى تغييرات ChangeNotifier ويُعيد بناء كل من يعتمد عليه
/// (اللغة، الثيم، تسجيل الدخول، قفل المذكرات...).
class AppStateProvider extends InheritedNotifier<AppState> {
  const AppStateProvider({
    super.key,
    required AppState state,
    required super.child,
  }) : super(notifier: state);

  static AppState of(BuildContext context) {
    final provider = context.dependOnInheritedWidgetOfExactType<AppStateProvider>();
    assert(provider != null, 'AppStateProvider not found in widget tree');
    return provider!.notifier!;
  }

  static AppState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppStateProvider>()?.notifier;
}
