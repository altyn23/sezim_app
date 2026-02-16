import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:local_auth/local_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'config.dart';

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
    // ✅ теперь токен лежит в secure storage
    final token = await _storage.read(key: 'auth_token');
    if (token == null || token.isEmpty) return;

    try {
      final canAuth = await _localAuth.canCheckBiometrics;
      if (!canAuth) return;

      final types = await _localAuth.getAvailableBiometrics();

      if (!mounted) return;

      if (types.contains(BiometricType.face)) {
        setState(() => _availableBiometricType = BiometricType.face);
      } else if (types.contains(BiometricType.fingerprint)) {
        setState(() => _availableBiometricType = BiometricType.fingerprint);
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
