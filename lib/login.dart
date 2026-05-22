import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:local_auth/local_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';
import 'ui/app_toast.dart';

const _kBiometricEnabledKey = 'biometric_enabled';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  final LocalAuthentication _localAuth = LocalAuthentication();
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  bool _loading = false;
  bool _obscure = true;
  String? _error;

  BiometricType? _availableBiometricType;

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  IconData _getBiometricIcon(BiometricType type) {
    switch (type) {
      case BiometricType.face:
        return Icons.face;
      case BiometricType.fingerprint:
      case BiometricType.strong:
      case BiometricType.weak:
        return Icons.fingerprint;
      case BiometricType.iris:
        return Icons.visibility;
    }
  }

  String _getBiometricLabel(BiometricType type) {
    switch (type) {
      case BiometricType.face:
        return 'Face ID арқылы кіру';
      case BiometricType.fingerprint:
      case BiometricType.strong:
      case BiometricType.weak:
        return 'Touch ID арқылы кіру';
      default:
        return 'Биометриямен кіру';
    }
  }

  Future<void> _checkBiometrics() async {
    final prefs = await SharedPreferences.getInstance();
    final biometricEnabled = prefs.getBool(_kBiometricEnabledKey) ?? false;
    if (!biometricEnabled) {
      if (!mounted) return;
      setState(() => _availableBiometricType = null);
      return;
    }

    // ✅ теперь токен лежит в secure storage
    final token = await _storage.read(key: 'auth_token');
    if (token == null || token.isEmpty) return;

    try {
      final supported = await _localAuth.isDeviceSupported();
      final canAuth = await _localAuth.canCheckBiometrics;
      if (!supported || !canAuth) {
        if (!mounted) return;
        setState(() => _availableBiometricType = null);
        return;
      }

      final types = await _localAuth.getAvailableBiometrics();

      if (!mounted) return;

      if (types.contains(BiometricType.face)) {
        setState(() => _availableBiometricType = BiometricType.face);
      } else if (types.contains(BiometricType.fingerprint)) {
        setState(() => _availableBiometricType = BiometricType.fingerprint);
      } else if (types.contains(BiometricType.strong) ||
          types.contains(BiometricType.weak)) {
        setState(() => _availableBiometricType = BiometricType.strong);
      } else {
        setState(() => _availableBiometricType = null);
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _availableBiometricType = null);
    }
  }

  Future<void> _goByRole() async {
    final role = (await _storage.read(key: 'role')) ?? 'client';

    if (!mounted) return;

    if (role == 'psychologist') {
      Navigator.pushReplacementNamed(context, '/psy_home');
    } else {
      Navigator.pushReplacementNamed(context, '/home');
    }
  }

  Future<void> _authBiometrics() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final token = await _storage.read(key: 'auth_token');
      if (token == null || token.isEmpty) {
        setState(() => _error = 'Токен жоқ. Парольмен кіріңіз.');
        return;
      }

      final ok = await _localAuth.authenticate(
        localizedReason: _availableBiometricType != null
            ? '${_getBiometricLabel(_availableBiometricType!)} растаңыз'
            : 'Биометриямен растаңыз',
        options: const AuthenticationOptions(
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );

      if (ok) {
        await _goByRole();
      } else {
        setState(() => _error = 'Биометрия сәтсіз немесе тоқтатылды.');
      }
    } catch (e) {
      setState(() => _error = 'Биометрия қатесі: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/auth/login');
      final res = await http.post(
        uri,
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': _email.text.trim(),
          'password': _password.text.trim(),
        }),
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final token = data['token'] as String?;
        if (token == null || token.isEmpty) {
          throw Exception('Пустой токен от сервера');
        }

        final user = (data['user'] as Map?)?.cast<String, dynamic>();
        final role = (user?['role'] as String?) ?? 'client';

        // ✅ сохраняем ТУДА, ГДЕ ВСЕ ОСТАЛЬНОЕ ЧИТАЕТ
        await _storage.write(key: 'auth_token', value: token);
        await _storage.write(key: 'role', value: role);

        await _checkBiometrics();
        await _goByRole();
      } else {
        String msg = 'Кіру қатесі';
        try {
          final m = jsonDecode(res.body);
          if (m is Map && m['message'] is String) msg = m['message'];
        } catch (_) {}
        setState(() => _error = 'API ${res.statusCode}: $msg');
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final emailC = TextEditingController(text: _email.text.trim());
    final codeC = TextEditingController();
    final passC = TextEditingController();
    final repeatC = TextEditingController();

    var codeSent = false;
    var loading = false;
    var obscure = true;
    String? message;
    String? error;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setLocal) {
          Future<void> requestCode() async {
            final email = emailC.text.trim();
            if (!email.contains('@')) {
              setLocal(() => error = 'Email дұрыс емес');
              return;
            }
            setLocal(() {
              loading = true;
              error = null;
              message = null;
            });
            try {
              final res = await http
                  .post(
                    Uri.parse(
                        '${AppConfig.apiBaseUrl}/api/auth/forgot-password'),
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode({'email': email}),
                  )
                  .timeout(const Duration(seconds: 12));
              if (res.statusCode == 200) {
                setLocal(() {
                  codeSent = true;
                  message =
                      'Код email-ге жіберілді. 15 минут ішінде енгізіңіз.';
                });
                if (mounted) {
                  showAppToast(
                    this.context,
                    title: 'Код жіберілді',
                    message: 'Поштаңызды тексеріңіз',
                    type: AppToastType.success,
                  );
                }
              } else {
                setLocal(() => error = 'Код жіберу қатесі: ${res.statusCode}');
              }
            } catch (e) {
              setLocal(() => error = 'Серверге қосыла алмадық: $e');
            } finally {
              setLocal(() => loading = false);
            }
          }

          Future<void> resetPassword() async {
            if (codeC.text.trim().length < 4) {
              setLocal(() => error = 'Кодты енгізіңіз');
              return;
            }
            if (passC.text.length < 8) {
              setLocal(() => error = 'Жаңа құпиясөз кемі 8 таңба болсын');
              return;
            }
            if (passC.text != repeatC.text) {
              setLocal(() => error = 'Құпиясөздер сәйкес емес');
              return;
            }
            setLocal(() {
              loading = true;
              error = null;
            });
            try {
              final res = await http
                  .post(
                    Uri.parse(
                        '${AppConfig.apiBaseUrl}/api/auth/reset-password'),
                    headers: {'Content-Type': 'application/json'},
                    body: jsonEncode({
                      'email': emailC.text.trim(),
                      'code': codeC.text.trim(),
                      'newPassword': passC.text,
                    }),
                  )
                  .timeout(const Duration(seconds: 12));
              if (res.statusCode == 200) {
                if (mounted) {
                  _email.text = emailC.text.trim();
                  showAppToast(
                    this.context,
                    title: 'Құпиясөз жаңартылды',
                    message: 'Енді жаңа құпиясөзбен кіріңіз',
                    type: AppToastType.success,
                  );
                }
                if (ctx.mounted) Navigator.pop(ctx);
              } else {
                String msg = 'Құпиясөзді қалпына келтіру қатесі';
                try {
                  final data = jsonDecode(res.body);
                  if (data is Map && data['message'] is String) {
                    msg = data['message'];
                  }
                } catch (_) {}
                setLocal(() => error = msg);
              }
            } catch (e) {
              setLocal(() => error = 'Серверге қосыла алмадық: $e');
            } finally {
              setLocal(() => loading = false);
            }
          }

          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 14,
                bottom: 16 + MediaQuery.of(ctx).viewInsets.bottom,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Құпиясөзді қалпына келтіру',
                      style:
                          TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailC,
                    enabled: !codeSent && !loading,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      prefixIcon: Icon(Icons.email_outlined),
                    ),
                  ),
                  if (codeSent) ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: codeC,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Email коды',
                        prefixIcon: Icon(Icons.pin_outlined),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: passC,
                      obscureText: obscure,
                      decoration: InputDecoration(
                        labelText: 'Жаңа құпиясөз',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          icon: Icon(obscure
                              ? Icons.visibility
                              : Icons.visibility_off),
                          onPressed: () => setLocal(() => obscure = !obscure),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: repeatC,
                      obscureText: obscure,
                      decoration: const InputDecoration(
                        labelText: 'Қайталау',
                        prefixIcon: Icon(Icons.lock_reset),
                      ),
                    ),
                  ],
                  if (message != null) ...[
                    const SizedBox(height: 8),
                    Text(message!, textAlign: TextAlign.center),
                  ],
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Text(error!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      icon: loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : Icon(codeSent
                              ? Icons.check_circle_outline
                              : Icons.mark_email_read_outlined),
                      label:
                          Text(codeSent ? 'Құпиясөзді жаңарту' : 'Код жіберу'),
                      onPressed: loading
                          ? null
                          : (codeSent ? resetPassword : requestCode),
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

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final availableType = _availableBiometricType;

    return Scaffold(
      backgroundColor: cs.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  children: [
                    Icon(Icons.lock, size: 72, color: cs.primary),
                    const SizedBox(height: 12),
                    const Text('Кіру',
                        style: TextStyle(
                            fontSize: 28, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: _email,
                      decoration: const InputDecoration(
                        labelText: 'Email',
                        prefixIcon: Icon(Icons.email),
                        border: OutlineInputBorder(),
                      ),
                      keyboardType: TextInputType.emailAddress,
                      validator: (v) {
                        final value = v?.trim() ?? '';
                        if (value.isEmpty) return 'Email енгізіңіз';
                        if (!value.contains('@')) return 'Email қате';
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _password,
                      obscureText: _obscure,
                      decoration: InputDecoration(
                        labelText: 'Құпиясөз',
                        prefixIcon: const Icon(Icons.lock),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(_obscure
                              ? Icons.visibility
                              : Icons.visibility_off),
                          onPressed: () => setState(() => _obscure = !_obscure),
                        ),
                      ),
                      validator: (v) {
                        final value = v ?? '';
                        if (value.length < 6) return 'Кемі 6 таңба';
                        return null;
                      },
                    ),
                    const SizedBox(height: 18),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: _loading ? null : _forgotPassword,
                        icon: const Icon(Icons.help_outline, size: 18),
                        label: const Text('Құпиясөзді ұмыттыңыз ба?'),
                      ),
                    ),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(_error!,
                            style: const TextStyle(color: Colors.red)),
                      ),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _loading ? null : _login,
                        child: _loading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Text('Кіру'),
                      ),
                    ),
                    if (availableType != null) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _loading ? null : _authBiometrics,
                          icon: Icon(_getBiometricIcon(availableType)),
                          label: Text(_getBiometricLabel(availableType)),
                        ),
                      ),
                    ],
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: _loading
                          ? null
                          : () => Navigator.pushReplacementNamed(
                              context, '/register'),
                      child: const Text('Аккаунт жоқ па? Тіркелу'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
