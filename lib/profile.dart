import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:local_auth/local_auth.dart';

import 'api/api_error.dart';
import 'config.dart';
import 'theme_controller.dart';
import 'ui/app_chrome.dart';
import 'ui/app_toast.dart';

const _kCachedUserKey = 'cached_user_json';
const _kBiometricEnabledKey = 'biometric_enabled';

final List<String> _profilePaths = [
  '/api/user/me',
  '/api/users/me',
  '/api/user',
  '/api/users/me/',
];

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _user;
  bool _loading = true;
  bool _saving = false;
  bool _hasToken = false;
  bool _biometricEnabled = false;
  String? _token;

  DateTime? _lastSyncedAt;
  String? _lastSettingsNote;

  // ✅ appointments (client)
  bool _apLoading = false;
  List<Map<String, dynamic>> _myAppointments = [];
  String? _apError;

  @override
  void initState() {
    super.initState();
    _initAndLoad();
  }

  Future<void> _initAndLoad() async {
    final prefs = await SharedPreferences.getInstance();
    const storage = FlutterSecureStorage();

    final token = await storage.read(key: 'auth_token');
    final raw = prefs.getString(_kCachedUserKey);
    _biometricEnabled = prefs.getBool(_kBiometricEnabledKey) ?? false;

    Map<String, dynamic>? cached;
    if (raw != null && raw.isNotEmpty) {
      try {
        final parsed = jsonDecode(raw);
        if (parsed is Map<String, dynamic>) cached = parsed;
      } catch (_) {}
    }

    if (!mounted) return;

    if (token != null && token.isNotEmpty) {
      _token = token;
      _hasToken = true;

      if (cached != null) {
        setState(() {
          _user = cached;
          _loading = false;
        });
      }

      await _fetchProfileFromServer(silentIfHasUser: true);

      // ✅ load my appointments (client)
      await _loadMyAppointments(silent: true);
      return;
    }

    if (cached != null) {
      setState(() {
        _user = cached;
        _loading = false;
        _hasToken = false;
      });
      return;
    }

    Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
  }

  Future<void> _fetchProfileFromServer({bool silentIfHasUser = false}) async {
    if (_token == null) return;

    if (!silentIfHasUser || _user == null) {
      if (mounted) setState(() => _loading = true);
    }

    http.Response? lastResp;
    Exception? lastEx;

    for (final p in _profilePaths) {
      try {
        final uri = Uri.parse('${AppConfig.apiBaseUrl}$p');
        final res = await http.get(uri, headers: {
          'Authorization': 'Bearer $_token',
        }).timeout(const Duration(seconds: 10));

        lastResp = res;

        if (res.statusCode == 200) {
          final parsed = _safeDecode(res.body);
          final userData = parsed == null ? null : _extractUserObject(parsed);
          if (userData == null) continue;

          final user = {
            'id': (userData['_id'] ?? userData['id'])?.toString(),
            'name': userData['name'] ?? '',
            'email': userData['email'] ?? '',
            'phone': userData['phone'] ?? '',
            'city': userData['city'] ?? '',
            'avatarUrl': userData['avatarUrl'] ?? userData['avatar'] ?? '',
          };

          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_kCachedUserKey, jsonEncode(user));

          if (mounted) {
            setState(() {
              _user = user;
              _loading = false;
              _hasToken = true;
              _lastSyncedAt = DateTime.now();
            });
          }
          return;
        }

        if (res.statusCode == 401) {
          await _forceLogout();
          return;
        }
      } catch (e) {
        lastEx = e is Exception ? e : Exception(e.toString());
        continue;
      }
    }

    if (!mounted) return;
    setState(() => _loading = false);
    final msg = (lastResp != null)
        ? 'Профиль жүктелмеді (код: ${lastResp.statusCode}).'
        : humanizeApiError(lastEx ?? Exception('unknown'));
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Map<String, dynamic>? _safeDecode(String body) {
    if (body.trim().isEmpty) return null;
    try {
      final x = jsonDecode(body);
      if (x is Map<String, dynamic>) return x;
      if (x is List) return {'list': x};
      return null;
    } catch (_) {
      return null;
    }
  }

  Map<String, dynamic>? _extractUserObject(Map<String, dynamic> parsed) {
    if (parsed['user'] is Map<String, dynamic>) return parsed['user'];
    if (parsed['data'] is Map<String, dynamic>) {
      final d = parsed['data'] as Map<String, dynamic>;
      if (d['user'] is Map<String, dynamic>) return d['user'];
      return d;
    }
    if (parsed.containsKey('email') ||
        parsed.containsKey('id') ||
        parsed.containsKey('_id')) {
      return parsed;
    }
    return null;
  }

  Future<void> _forceLogout() async {
    final prefs = await SharedPreferences.getInstance();
    const storage = FlutterSecureStorage();
    await storage.delete(key: 'auth_token');
    await prefs.remove(_kCachedUserKey);
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil('/login', (r) => false);
  }

  Future<void> _logout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Аккаунттан шығу керек пе?'),
        content: const Text('Сессия аяқталады. Қайта кіре аласыз.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Болдырмау')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Шығу')),
        ],
      ),
    );
    if (ok == true) await _forceLogout();
  }

  Future<void> _editProfile() async {
    if (!_hasToken) {
      final go = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Авторизация қажет'),
          content: const Text('Профильді өзгерту үшін аккаунтқа кіріңіз.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Болдырмау')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Кіру')),
          ],
        ),
      );
      if (go == true && mounted) Navigator.of(context).pushNamed('/login');
      return;
    }

    final nameC = TextEditingController(text: _user?['name'] ?? '');
    final emailC = TextEditingController(text: _user?['email'] ?? '');
    final phoneC = TextEditingController(text: _user?['phone'] ?? '');
    final cityC = TextEditingController(text: _user?['city'] ?? '');

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        return Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 14,
            bottom: 16 + MediaQuery.of(ctx).viewInsets.bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 52,
                height: 4,
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: cs.onSurface.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
              const Text('Профильді өңдеу',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
              const SizedBox(height: 12),
              _Field(controller: nameC, label: 'Аты-жөні'),
              _Field(
                  controller: emailC,
                  label: 'Email',
                  keyboard: TextInputType.emailAddress),
              _Field(
                  controller: phoneC,
                  label: 'Телефон',
                  keyboard: TextInputType.phone),
              _Field(controller: cityC, label: 'Қала'),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Сақтау'),
                ),
              ),
              const SizedBox(height: 6),
            ],
          ),
        );
      },
    );

    if (saved == true) {
      final currentPassword = await _askCurrentPassword(
        title: 'Өзгерістерді растау',
        message: 'Аккаунт деректерін сақтау үшін құпиясөзді енгізіңіз.',
      );
      if (currentPassword == null) return;

      final updated = <String, String>{
        'name': nameC.text.trim(),
        'email': emailC.text.trim(),
        'phone': phoneC.text.trim(),
        'city': cityC.text.trim(),
        'currentPassword': currentPassword,
      };
      await _saveProfileToServerAndVerify(updated);
    }
  }

  Future<String?> _askCurrentPassword({
    required String title,
    required String message,
  }) async {
    final controller = TextEditingController();
    var obscure = true;

    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(message),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                obscureText: obscure,
                decoration: InputDecoration(
                  labelText: 'Қазіргі құпиясөз',
                  prefixIcon: const Icon(Icons.password),
                  suffixIcon: IconButton(
                    icon:
                        Icon(obscure ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setLocal(() => obscure = !obscure),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Болдырмау'),
            ),
            FilledButton(
              onPressed: () {
                final value = controller.text.trim();
                if (value.isEmpty) return;
                Navigator.pop(ctx, value);
              },
              child: const Text('Растау'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changePassword() async {
    if (!_hasToken || _token == null) {
      Navigator.of(context).pushNamed('/login');
      return;
    }

    final currentC = TextEditingController();
    final newC = TextEditingController();
    final repeatC = TextEditingController();
    var obscureCurrent = true;
    var obscureNew = true;
    String? localError;

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setLocal) {
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 14,
              bottom: 16 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Құпиясөзді өзгерту',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
                ),
                const SizedBox(height: 12),
                _PasswordField(
                  controller: currentC,
                  label: 'Қазіргі құпиясөз',
                  obscure: obscureCurrent,
                  onToggle: () =>
                      setLocal(() => obscureCurrent = !obscureCurrent),
                ),
                _PasswordField(
                  controller: newC,
                  label: 'Жаңа құпиясөз',
                  obscure: obscureNew,
                  onToggle: () => setLocal(() => obscureNew = !obscureNew),
                ),
                _PasswordField(
                  controller: repeatC,
                  label: 'Жаңа құпиясөзді қайталаңыз',
                  obscure: obscureNew,
                  onToggle: () => setLocal(() => obscureNew = !obscureNew),
                ),
                if (localError != null) ...[
                  const SizedBox(height: 8),
                  Text(localError!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ],
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    icon: const Icon(Icons.verified_user_outlined),
                    label: const Text('Құпиясөзді сақтау'),
                    onPressed: () {
                      if (currentC.text.trim().isEmpty) {
                        setLocal(
                            () => localError = 'Қазіргі құпиясөзді енгізіңіз');
                        return;
                      }
                      if (newC.text.length < 8) {
                        setLocal(() =>
                            localError = 'Жаңа құпиясөз кемі 8 таңба болсын');
                        return;
                      }
                      if (newC.text != repeatC.text) {
                        setLocal(() => localError = 'Құпиясөздер сәйкес емес');
                        return;
                      }
                      Navigator.pop(ctx, true);
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (ok != true) return;

    setState(() => _saving = true);
    try {
      final res = await http
          .patch(
            Uri.parse('${AppConfig.apiBaseUrl}/api/user/me/password'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_token',
            },
            body: jsonEncode({
              'currentPassword': currentC.text,
              'newPassword': newC.text,
            }),
          )
          .timeout(const Duration(seconds: 12));

      if (res.statusCode == 200) {
        if (!mounted) return;
        showAppToast(
          context,
          title: 'Құпиясөз жаңартылды',
          message: 'Аккаунтыңыз қауіпсіз сақталды',
          type: AppToastType.success,
        );
      } else if (res.statusCode == 401) {
        if (!mounted) return;
        showAppToast(
          context,
          title: 'Құпиясөз дұрыс емес',
          message: 'Қазіргі құпиясөзді қайта тексеріңіз',
          type: AppToastType.error,
        );
      } else {
        String msg = 'Құпиясөзді өзгерту қатесі';
        try {
          final data = jsonDecode(res.body);
          if (data is Map && data['message'] is String) msg = data['message'];
        } catch (_) {}
        if (!mounted) return;
        showAppToast(
          context,
          title: 'Сақтау қатесі',
          message: msg,
          type: AppToastType.error,
        );
      }
    } catch (e) {
      if (!mounted) return;
      showAppToast(
        context,
        title: 'Серверге қосыла алмадық',
        message: humanizeApiError(e),
        type: AppToastType.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _themeLabel(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.system => 'Жүйе бойынша',
      ThemeMode.light => 'Жарық режим',
      ThemeMode.dark => 'Қараңғы режим',
    };
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    await ThemeController.instance.setMode(mode);
    if (!mounted) return;
    setState(() {
      _lastSettingsNote = 'Тақырып: ${_themeLabel(mode)}';
    });
  }

  Future<void> _toggleBiometric(bool next) async {
    if (!_hasToken || _token == null) {
      Navigator.of(context).pushNamed('/login');
      return;
    }

    final currentPassword = await _askCurrentPassword(
      title: 'Қауіпсіздік растауы',
      message: next
          ? 'Биометриямен кіруді қосу үшін құпиясөзді растаңыз.'
          : 'Биометриямен кіруді өшіру үшін құпиясөзді растаңыз.',
    );
    if (currentPassword == null) return;

    try {
      final auth = LocalAuthentication();
      final supported = await auth.isDeviceSupported();
      final canAuth = await auth.canCheckBiometrics;
      final types = canAuth
          ? await auth.getAvailableBiometrics()
          : const <BiometricType>[];

      if (next && (!supported || types.isEmpty)) {
        if (!mounted) return;
        showAppToast(
          context,
          title: 'Биометрия табылмады',
          message: 'Бұл құрылғыда Face ID немесе Touch ID қосылмаған',
          type: AppToastType.info,
        );
        return;
      }

      final res = await http
          .patch(
            Uri.parse('${AppConfig.apiBaseUrl}/api/user/me'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_token',
            },
            body: jsonEncode({'currentPassword': currentPassword}),
          )
          .timeout(const Duration(seconds: 10));

      if (res.statusCode == 401) {
        if (!mounted) return;
        showAppToast(
          context,
          title: 'Құпиясөз дұрыс емес',
          message: 'Баптауды өзгерту үшін парольді растаңыз',
          type: AppToastType.error,
        );
        return;
      }

      if (res.statusCode < 200 || res.statusCode >= 300) {
        if (!mounted) return;
        showAppToast(
          context,
          title: 'Растау қатесі',
          message: 'Код: ${res.statusCode}',
          type: AppToastType.error,
        );
        return;
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kBiometricEnabledKey, next);
      if (!mounted) return;
      setState(() {
        _biometricEnabled = next;
        _lastSettingsNote =
            next ? 'Биометриямен кіру қосылды' : 'Биометриямен кіру өшірілді';
      });
      showAppToast(
        context,
        title: _lastSettingsNote!,
        message:
            next ? 'Кіру экранында Face ID көрінеді' : 'Кіру тек пароль арқылы',
        type: AppToastType.success,
      );
    } catch (e) {
      if (!mounted) return;
      showAppToast(
        context,
        title: 'Баптау сақталмады',
        message: humanizeApiError(e),
        type: AppToastType.error,
      );
    }
  }

  Future<void> _clearLocalCache() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Жергілікті кэшті тазалау?'),
        content: const Text(
          'Профильдің сақталған көшірмесі өшеді. Аккаунттан шықпайсыз.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Болдырмау'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Тазалау'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kCachedUserKey);
    if (!mounted) return;
    setState(() => _lastSettingsNote = 'Кэш тазаланды');
    showAppToast(
      context,
      title: 'Кэш тазаланды',
      message: 'Профиль келесіде серверден қайта жүктеледі',
      type: AppToastType.success,
    );
  }

  Future<void> _showServerInfo() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Сервер байланысы'),
        content: SelectableText(
          'API: ${AppConfig.apiBaseUrl}\n'
          'Соңғы синхрон: ${_lastSyncedAt == null ? 'жоқ' : DateFormat('dd.MM.yyyy HH:mm').format(_lastSyncedAt!.toLocal())}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Жабу'),
          ),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              _fetchProfileFromServer(silentIfHasUser: false);
            },
            icon: const Icon(Icons.sync),
            label: const Text('Тексеру'),
          ),
        ],
      ),
    );
  }

  Future<void> _showSettings() async {
    final cs = Theme.of(context).colorScheme;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: cs.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setLocal) {
          final currentTheme = ThemeController.instance.mode.value;
          return SafeArea(
            top: false,
            child: DraggableScrollableSheet(
              expand: false,
              initialChildSize: 0.74,
              minChildSize: 0.55,
              maxChildSize: 0.9,
              builder: (context, controller) => ListView(
                controller: controller,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                children: [
                  Center(
                    child: Container(
                      width: 52,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: cs.onSurface.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Аккаунт баптаулары',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Жабу',
                        onPressed: () => Navigator.pop(ctx),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  if (_lastSettingsNote != null) ...[
                    const SizedBox(height: 6),
                    _SettingsNotice(text: _lastSettingsNote!),
                  ],
                  const SizedBox(height: 12),
                  const _SettingsSectionTitle(
                    icon: Icons.account_circle_outlined,
                    title: 'Аккаунт',
                  ),
                  _SettingsTile(
                    icon: Icons.person_outline,
                    title: 'Жеке деректер',
                    subtitle: 'Аты-жөні, email, телефон және қала',
                    onTap: () {
                      Navigator.pop(ctx);
                      _editProfile();
                    },
                  ),
                  _SettingsTile(
                    icon: Icons.lock_reset,
                    title: 'Құпиясөзді өзгерту',
                    subtitle: 'Қазіргі құпиясөз арқылы қорғалған',
                    onTap: () {
                      Navigator.pop(ctx);
                      _changePassword();
                    },
                  ),
                  const SizedBox(height: 10),
                  const _SettingsSectionTitle(
                    icon: Icons.shield_outlined,
                    title: 'Қауіпсіздік',
                  ),
                  _SettingsTile(
                    icon: Icons.fingerprint,
                    title: 'Face ID / Touch ID',
                    subtitle: _biometricEnabled
                        ? 'Қосулы, кіру экранында көрсетіледі'
                        : 'Өшірулі, қосу үшін құпиясөз қажет',
                    trailing: Switch.adaptive(
                      value: _biometricEnabled,
                      onChanged: (value) async {
                        await _toggleBiometric(value);
                        if (context.mounted) setLocal(() {});
                      },
                    ),
                    onTap: () async {
                      await _toggleBiometric(!_biometricEnabled);
                      if (context.mounted) setLocal(() {});
                    },
                  ),
                  _SettingsTile(
                    icon: Icons.verified_user_outlined,
                    title: 'Маңызды өзгерістер',
                    subtitle:
                        'Профиль, құпиясөз және биометрия құпиясөзбен расталады',
                    trailing: const Icon(Icons.lock_outline),
                    onTap: () {},
                  ),
                  const SizedBox(height: 10),
                  const _SettingsSectionTitle(
                    icon: Icons.palette_outlined,
                    title: 'Көрініс',
                  ),
                  _ThemeModeSelector(
                    value: currentTheme,
                    onChanged: (mode) async {
                      await _setThemeMode(mode);
                      if (context.mounted) setLocal(() {});
                    },
                  ),
                  const SizedBox(height: 10),
                  const _SettingsSectionTitle(
                    icon: Icons.cloud_sync_outlined,
                    title: 'Деректер және сервер',
                  ),
                  _SettingsTile(
                    icon: Icons.sync,
                    title: 'Сервермен синхрондау',
                    subtitle: _lastSyncedAt == null
                        ? 'Профильді серверден қайта жүктеу'
                        : 'Соңғы синхрон: ${DateFormat('dd.MM.yyyy HH:mm').format(_lastSyncedAt!.toLocal())}',
                    onTap: () {
                      Navigator.pop(ctx);
                      _fetchProfileFromServer(silentIfHasUser: false);
                    },
                  ),
                  _SettingsTile(
                    icon: Icons.dns_outlined,
                    title: 'API мекенжайы',
                    subtitle: AppConfig.apiBaseUrl,
                    onTap: _showServerInfo,
                  ),
                  _SettingsTile(
                    icon: Icons.cleaning_services_outlined,
                    title: 'Жергілікті кэш',
                    subtitle: 'Профильдің сақталған көшірмесін тазалау',
                    onTap: _clearLocalCache,
                  ),
                  const SizedBox(height: 10),
                  const _SettingsSectionTitle(
                    icon: Icons.logout,
                    title: 'Сессия',
                  ),
                  _SettingsTile(
                    icon: Icons.logout,
                    title: 'Аккаунттан шығу',
                    subtitle: 'Бұл құрылғыдағы сессияны аяқтау',
                    danger: true,
                    onTap: () {
                      Navigator.pop(ctx);
                      _logout();
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Тақырып: ${_themeLabel(currentTheme)}',
                    style: TextStyle(
                      color: cs.onSurface.withValues(alpha: 0.58),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _saveProfileToServerAndVerify(
      Map<String, String> updated) async {
    if (_token == null) {
      await _forceLogout();
      return;
    }

    setState(() => _saving = true);

    http.Response? lastResp;

    for (final p in _profilePaths) {
      try {
        final uri = Uri.parse('${AppConfig.apiBaseUrl}$p');
        final res = await http
            .patch(
              uri,
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer $_token',
              },
              body: jsonEncode(updated),
            )
            .timeout(const Duration(seconds: 10));

        lastResp = res;

        if (res.statusCode == 200) {
          final merged = {
            ...?_user,
            ...updated,
          };
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_kCachedUserKey, jsonEncode(merged));
          if (mounted) setState(() => _user = merged);

          await _fetchProfileFromServer(silentIfHasUser: true);

          if (!mounted) return;
          setState(() => _saving = false);

          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Сақталды және сервермен синхрондалды ✅')),
          );
          return;
        }

        if (res.statusCode == 401) {
          await _forceLogout();
          return;
        }

        if (res.statusCode == 404 || res.statusCode == 405) {
          continue;
        }

        break;
      } catch (_) {
        continue;
      }
    }

    if (!mounted) return;
    setState(() => _saving = false);
    final msg = (lastResp != null)
        ? 'Сақтау қатесі (код: ${lastResp.statusCode}).'
        : 'Желі қатесі: серверге қосыла алмады.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _changeAvatar() async {
    if (!_hasToken || _token == null) {
      Navigator.of(context).pushNamed('/login');
      return;
    }

    try {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      final file = picked?.files.single;
      final bytes = file?.bytes;
      if (bytes == null || bytes.isEmpty) return;

      if (bytes.length > 5 * 1024 * 1024) {
        if (!mounted) return;
        showAppToast(
          context,
          title: 'Сурет тым үлкен',
          message: '5MB-тан кіші сурет таңдаңыз',
          type: AppToastType.error,
        );
        return;
      }

      setState(() => _saving = true);
      final ext = (file!.extension ?? '').toLowerCase();
      final mimeType = switch (ext) {
        'png' => 'image/png',
        'webp' => 'image/webp',
        _ => 'image/jpeg',
      };

      final res = await http
          .post(
            Uri.parse('${AppConfig.apiBaseUrl}/api/user/me/avatar'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $_token',
            },
            body: jsonEncode({
              'imageBase64': base64Encode(bytes),
              'mimeType': mimeType,
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (res.statusCode == 200) {
        final data = _safeDecode(res.body);
        final userData = data == null ? null : _extractUserObject(data);
        final nextUser = userData == null
            ? {
                ...?_user,
                'avatarUrl': (data?['avatarUrl'] ?? '').toString(),
              }
            : {
                'id': (userData['_id'] ?? userData['id'])?.toString(),
                'name': userData['name'] ?? '',
                'email': userData['email'] ?? '',
                'phone': userData['phone'] ?? '',
                'city': userData['city'] ?? '',
                'avatarUrl': userData['avatarUrl'] ?? userData['avatar'] ?? '',
              };

        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_kCachedUserKey, jsonEncode(nextUser));
        if (!mounted) return;
        setState(() => _user = nextUser);
        showAppToast(
          context,
          title: 'Аватарка сақталды',
          message: 'Профиль суреті жаңартылды',
          type: AppToastType.success,
        );
      } else {
        if (!mounted) return;
        showAppToast(
          context,
          title: 'Аватарка сақталмады',
          message: 'Код: ${res.statusCode}',
          type: AppToastType.error,
        );
      }
    } catch (e) {
      if (!mounted) return;
      showAppToast(
        context,
        title: 'Суретті жүктей алмадық',
        message: humanizeApiError(e),
        type: AppToastType.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  // ===========================
  // ✅ APPOINTMENTS (mine + cancel)
  // ===========================

  Future<void> _loadMyAppointments({bool silent = false}) async {
    if (_token == null) return;

    if (!silent) {
      setState(() {
        _apLoading = true;
        _apError = null;
      });
    } else {
      _apLoading = true;
      _apError = null;
    }

    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/appointment/mine');
      final res = await http.get(uri, headers: {
        'Authorization': 'Bearer $_token',
      }).timeout(const Duration(seconds: 12));

      if (res.statusCode == 401) {
        await _forceLogout();
        return;
      }

      if (res.statusCode != 200) {
        setState(() {
          _apLoading = false;
          _apError = 'Код: ${res.statusCode}';
        });
        return;
      }

      final decoded = jsonDecode(res.body);
      final List list = (decoded is Map && decoded['items'] is List)
          ? decoded['items'] as List
          : <dynamic>[];

      final items = <Map<String, dynamic>>[];
      for (final it in list) {
        if (it is Map) items.add(it.cast<String, dynamic>());
      }

      if (!mounted) return;
      setState(() {
        _myAppointments = items;
        _apLoading = false;
        _apError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _apLoading = false;
        _apError = humanizeApiError(e);
      });
    }
  }

  String _formatApDateTime(Map<String, dynamic> a) {
    // backend field: dateTime
    final raw = (a['dateTime'] ?? '').toString();
    if (raw.isEmpty) return '—';

    try {
      // DateTime.parse works for ISO
      final dt = DateTime.parse(raw).toLocal();
      return DateFormat('dd.MM.yyyy HH:mm').format(dt);
    } catch (_) {
      return raw;
    }
  }

  String _formatApFormat(Map<String, dynamic> a) {
    final f = (a['format'] ?? '').toString().toLowerCase();
    if (f.contains('online')) return 'Онлайн';
    if (f.contains('offline')) return 'Офлайн';
    return (a['format'] ?? '—').toString();
  }

  String _formatApStatus(Map<String, dynamic> a) {
    final s = (a['status'] ?? '').toString().toLowerCase();
    if (s == 'pending') return 'Күтілуде';
    if (s == 'confirmed') return 'Расталды';
    if (s == 'cancelled') return 'Болдырылды';
    if (s.isEmpty) return '—';
    return s;
  }

  Color _statusColor(BuildContext context, String statusLabel) {
    final cs = Theme.of(context).colorScheme;
    if (statusLabel == 'Расталды') return cs.primary;
    if (statusLabel == 'Күтілуде') return cs.tertiary;
    if (statusLabel == 'Болдырылды') return cs.error;
    return cs.onSurface.withValues(alpha: 0.6);
  }

  String _psychologistName(Map<String, dynamic> a) {
    final p = a['psychologistId'];
    if (p is Map) {
      final name = (p['name'] ?? '').toString().trim();
      if (name.isNotEmpty) return name;
    }
    return 'Психолог';
  }

  Future<void> _cancelAppointment(Map<String, dynamic> a) async {
    if (_token == null) return;

    final id = (a['_id'] ?? a['id'] ?? '').toString();
    if (id.isEmpty) return;

    final status = (a['status'] ?? '').toString().toLowerCase();
    if (!(status == 'pending' || status == 'confirmed')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Бұл жазбаны болдырмауға болмайды')),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Жазбаны болдырмау?'),
        content: Text(
            'Кеңес беру уақыты: ${_formatApDateTime(a)}\n\nБұл жазбаны болдырмаймыз ба?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Жоқ')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Иә, болдырмау')),
        ],
      ),
    );

    if (ok != true) return;

    try {
      setState(() => _apLoading = true);

      final uri =
          Uri.parse('${AppConfig.apiBaseUrl}/api/appointment/$id/cancel');
      final res = await http.patch(uri, headers: {
        'Authorization': 'Bearer $_token',
      }).timeout(const Duration(seconds: 12));

      if (res.statusCode == 401) {
        await _forceLogout();
        return;
      }

      if (res.statusCode == 200) {
        // ✅ refresh list
        await _loadMyAppointments(silent: true);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Жазба болдырылды ✅')),
        );
        return;
      }

      String msg = 'Қате: ${res.statusCode}';
      try {
        final m = jsonDecode(res.body);
        if (m is Map && m['message'] is String) msg = m['message'];
      } catch (_) {}
      if (!mounted) return;
      setState(() => _apLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      setState(() => _apLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(humanizeApiError(e))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final name = (_user?['name'] ?? 'Қолданушы').toString();
    final email = (_user?['email'] ?? 'email@example.com').toString();

    return Scaffold(
      appBar: AppBar(
        leading: sezimBackButton(context),
        title: Text('Жеке кабинет', style: sezimTitleStyle(context)),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Баптаулар',
            onPressed: (_loading || _saving) ? null : _showSettings,
            icon: const Icon(Icons.tune),
          ),
          IconButton(
            tooltip: 'Өңдеу',
            onPressed: (_loading || _saving) ? null : _editProfile,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            tooltip: 'Шығу',
            onPressed: (_loading || _saving) ? null : _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () async {
                await _fetchProfileFromServer(silentIfHasUser: false);
                if (_hasToken) await _loadMyAppointments(silent: true);
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  if (!_hasToken)
                    _InfoBanner(
                      title: 'Сіз жүйеге кірмедіңіз',
                      subtitle:
                          'Профильді өзгерту және қызметтерді қолдану үшін аккаунтқа кіріңіз.',
                      actionText: 'Кіру',
                      onAction: () => Navigator.of(context).pushNamed('/login'),
                    ),

                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(32),
                            onTap: _saving ? null : _changeAvatar,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                CircleAvatar(
                                  radius: 28,
                                  backgroundColor: cs.primaryContainer,
                                  backgroundImage: (_user?['avatarUrl'] ?? '')
                                          .toString()
                                          .isNotEmpty
                                      ? NetworkImage(_user!['avatarUrl'])
                                      : null,
                                  child: (_user?['avatarUrl'] ?? '')
                                          .toString()
                                          .isEmpty
                                      ? Icon(Icons.person,
                                          color: cs.onPrimaryContainer,
                                          size: 30)
                                      : null,
                                ),
                                Positioned(
                                  right: -2,
                                  bottom: -2,
                                  child: Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: cs.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: cs.surface, width: 2),
                                    ),
                                    child: Icon(
                                      Icons.photo_camera_outlined,
                                      color: cs.onPrimary,
                                      size: 14,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(name,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 18)),
                                const SizedBox(height: 4),
                                Text(email,
                                    style: TextStyle(
                                        color: cs.onSurface
                                            .withValues(alpha: 0.7))),
                                if (_lastSyncedAt != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    'Синхрон: ${_lastSyncedAt!.toLocal().toString().substring(0, 16)}',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: cs.onSurface
                                            .withValues(alpha: 0.55)),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  const _SectionTitle('Ақпарат'),
                  Card(
                    child: Column(
                      children: [
                        _InfoTile(
                            icon: Icons.call_outlined,
                            label: 'Телефон',
                            value: (_user?['phone'] ?? '—').toString()),
                        const Divider(height: 1),
                        _InfoTile(
                            icon: Icons.location_city_outlined,
                            label: 'Қала',
                            value: (_user?['city'] ?? '—').toString()),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ✅ MY APPOINTMENTS SECTION (client)
                  const _SectionTitle('Менің жазбаларым'),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.event_note),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text('Кеңес берулер тізімі',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w700)),
                              ),
                              IconButton(
                                tooltip: 'Жаңарту',
                                onPressed: !_hasToken || _apLoading
                                    ? null
                                    : () => _loadMyAppointments(silent: false),
                                icon: const Icon(Icons.refresh),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (!_hasToken)
                            Text(
                              'Жазбаларды көру үшін аккаунтқа кіріңіз.',
                              style: TextStyle(
                                  color: cs.onSurface.withValues(alpha: 0.7)),
                            )
                          else if (_apLoading)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 10),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (_apError != null)
                            Text('Қате: $_apError',
                                style: TextStyle(color: cs.error))
                          else if (_myAppointments.isEmpty)
                            Text('Әзірге жазба жоқ',
                                style: TextStyle(
                                    color: cs.onSurface.withValues(alpha: 0.7)))
                          else
                            Column(
                              children: _myAppointments.map((a) {
                                final dt = _formatApDateTime(a);
                                final f = _formatApFormat(a);
                                final statusLabel = _formatApStatus(a);
                                final psyName = _psychologistName(a);

                                final rawStatus = (a['status'] ?? '')
                                    .toString()
                                    .toLowerCase();
                                final canCancel = rawStatus == 'pending' ||
                                    rawStatus == 'confirmed';

                                return Container(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  decoration: BoxDecoration(
                                    color: cs.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                        color: cs.outlineVariant
                                            .withValues(alpha: 0.55)),
                                  ),
                                  child: ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    title: Text('$psyName • $dt',
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700)),
                                    subtitle: Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          _Chip(
                                              text: f,
                                              icon: Icons.videocam_outlined),
                                          _Chip(
                                            text: statusLabel,
                                            icon: Icons.info_outline,
                                            color: _statusColor(
                                                context, statusLabel),
                                          ),
                                        ],
                                      ),
                                    ),
                                    trailing: canCancel
                                        ? TextButton(
                                            onPressed: _apLoading
                                                ? null
                                                : () => _cancelAppointment(a),
                                            child: const Text('Болдырмау'),
                                          )
                                        : null,
                                  ),
                                );
                              }).toList(),
                            ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  const _SectionTitle('Қауіпсіздік'),
                  Card(
                    child: Column(
                      children: [
                        _ActionTile(
                          icon: Icons.lock_reset,
                          title: 'Құпиясөзді өзгерту',
                          subtitle: 'Қазіргі құпиясөзбен растау қажет',
                          onTap: _changePassword,
                        ),
                        const Divider(height: 1),
                        _ActionTile(
                          icon: Icons.tune,
                          title: 'Кеңейтілген баптаулар',
                          subtitle: 'Аккаунт, қауіпсіздік және синхрондау',
                          onTap: _showSettings,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 16),

                  FilledButton.icon(
                    icon: const Icon(Icons.logout),
                    label: const Text('Аккаунттан шығу'),
                    onPressed: (_saving) ? null : _logout,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(double.infinity, 52),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18)),
                    ),
                  ),

                  if (_saving)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                ],
              ),
            ),
      bottomNavigationBar: const SezimBottomNav(currentIndex: 0),
      floatingActionButton: (_loading || _saving)
          ? null
          : FloatingActionButton.extended(
              onPressed: _editProfile,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Өңдеу'),
            ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text,
          style: TextStyle(fontWeight: FontWeight.w700, color: cs.onSurface)),
    );
  }
}

class _InfoBanner extends StatelessWidget {
  final String title;
  final String subtitle;
  final String actionText;
  final VoidCallback onAction;

  const _InfoBanner({
    required this.title,
    required this.subtitle,
    required this.actionText,
    required this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        color: cs.tertiaryContainer,
        child: ListTile(
          leading: Icon(Icons.info_outline, color: cs.onTertiaryContainer),
          title: Text(title,
              style: TextStyle(
                  color: cs.onTertiaryContainer, fontWeight: FontWeight.w700)),
          subtitle: Text(subtitle,
              style: TextStyle(
                  color: cs.onTertiaryContainer.withValues(alpha: 0.8))),
          trailing: TextButton(onPressed: onAction, child: Text(actionText)),
        ),
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _InfoTile(
      {required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(icon, color: cs.onSurface.withValues(alpha: 0.85)),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(value),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final TextInputType? keyboard;
  const _Field({required this.controller, required this.label, this.keyboard});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        decoration: InputDecoration(labelText: label),
      ),
    );
  }
}

class _PasswordField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool obscure;
  final VoidCallback onToggle;

  const _PasswordField({
    required this.controller,
    required this.label,
    required this.obscure,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: TextField(
        controller: controller,
        obscureText: obscure,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.lock_outline),
          suffixIcon: IconButton(
            icon: Icon(obscure ? Icons.visibility : Icons.visibility_off),
            onPressed: onToggle,
          ),
        ),
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _ActionTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(icon, color: cs.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }
}

class _SettingsTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool danger;
  final Widget? trailing;

  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.danger = false,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final color = danger ? cs.error : cs.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        child: ListTile(
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color),
          ),
          title: Text(title,
              style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: danger ? cs.error : null)),
          subtitle: Text(subtitle),
          trailing: trailing ?? const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      ),
    );
  }
}

class _SettingsSectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;

  const _SettingsSectionTitle({
    required this.icon,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 6, 2, 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: cs.primary),
          const SizedBox(width: 8),
          Text(
            title,
            style: TextStyle(
              color: cs.onSurface.withValues(alpha: 0.78),
              fontWeight: FontWeight.w900,
              letterSpacing: 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsNotice extends StatelessWidget {
  final String text;

  const _SettingsNotice({required this.text});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.primaryContainer.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, color: cs.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeModeSelector extends StatelessWidget {
  final ThemeMode value;
  final ValueChanged<ThemeMode> onChanged;

  const _ThemeModeSelector({
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final items = <(ThemeMode, IconData, String)>[
      (ThemeMode.system, Icons.settings_suggest_outlined, 'Жүйе'),
      (ThemeMode.light, Icons.light_mode_outlined, 'Жарық'),
      (ThemeMode.dark, Icons.dark_mode_outlined, 'Қараңғы'),
    ];

    return Material(
      color: cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: SegmentedButton<ThemeMode>(
          segments: [
            for (final item in items)
              ButtonSegment<ThemeMode>(
                value: item.$1,
                icon: Icon(item.$2),
                label: Text(item.$3),
              ),
          ],
          selected: {value},
          showSelectedIcon: false,
          onSelectionChanged: (selected) => onChanged(selected.first),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text;
  final IconData icon;
  final Color? color;
  const _Chip({required this.text, required this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = color ?? cs.onSurface.withValues(alpha: 0.75);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.55)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: c),
          const SizedBox(width: 6),
          Text(text,
              style: TextStyle(
                  color: c, fontWeight: FontWeight.w600, fontSize: 12)),
        ],
      ),
    );
  }
}
