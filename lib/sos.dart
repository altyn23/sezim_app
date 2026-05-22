import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:url_launcher/url_launcher.dart';
import 'config.dart';

const _storage = FlutterSecureStorage();
const String kTokenKey = 'auth_token';

Future<void> launchEmergencyCall(BuildContext context) async {
  const number = '112';
  final tel = Uri(scheme: 'tel', path: number);
  var opened = false;
  try {
    opened = await launchUrl(tel, mode: LaunchMode.platformDefault);
  } catch (_) {}

  if (opened || !context.mounted) return;

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Қоңырауды ашу мүмкін болмады'),
      content: const Text(
        'Нақты iPhone құрылғысында тексеріңіз. Симулятор қоңырауды ашпайды.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

Future<void> showSosDialog(BuildContext context) async {
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (sheetContext) {
      return _SosSheet(
        rootContext: context,
      );
    },
  );
}

class _SosSheet extends StatefulWidget {
  final BuildContext rootContext;

  const _SosSheet({required this.rootContext});

  @override
  State<_SosSheet> createState() => _SosSheetState();
}

class _SosSheetState extends State<_SosSheet> {
  final TextEditingController _controller = TextEditingController();
  Position? _position;
  String _locationStatus = 'Орналасуыңыз анықталуда...';
  bool _sending = false;

  // 🔹 Данные пользователя, которые подтянем с /api/user/me
  String? _userName;
  String? _userEmail;
  String? _userPhone;
  String? _userCity;

  @override
  void initState() {
    super.initState();
    _initLocation();
    _loadUser(); // 👈 добавили загрузку пользователя
  }

  Future<void> _initLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _locationStatus = 'Геолокация өшірілген';
        });
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever ||
          permission == LocationPermission.denied) {
        setState(() {
          _locationStatus = 'Рұқсат берілмеді';
        });
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;
      setState(() {
        _position = pos;
        _locationStatus =
            'Орналасуыңыз: ${pos.latitude.toStringAsFixed(5)}, ${pos.longitude.toStringAsFixed(5)}';
      });
    } catch (e) {
      setState(() {
        _locationStatus = 'Орналасуды анықтау мүмкін болмады';
      });
    }
  }

  /// 🔹 Подтягиваем текущего пользователя из /api/user/me
  Future<void> _loadUser() async {
    try {
      final token = await _storage.read(key: kTokenKey);
      if (token == null) return;

      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/user/me');
      final resp = await http.get(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      if (resp.statusCode == 200) {
        final data = jsonDecode(resp.body) as Map<String, dynamic>;
        setState(() {
          _userName = data['name'] as String?;
          _userEmail = data['email'] as String?;
          _userPhone = data['phone'] as String?;
          _userCity = data['city'] as String?;
        });
      } else {
        // можно тихо проигнорировать
        debugPrint('SOS: failed to load user, status ${resp.statusCode}');
      }
    } catch (e) {
      debugPrint('SOS: error loading user: $e');
    }
  }

  Future<void> _sendSos() async {
    if (_sending) return;
    setState(() => _sending = true);

    final rootCtx = widget.rootContext;
    final navigator = Navigator.of(context);
    final rootMessenger = ScaffoldMessenger.of(rootCtx);

    try {
      final token = await _storage.read(key: kTokenKey);

      final messageText = _controller.text.trim().isEmpty
          ? 'Пайдаланушы Sezim қосымшасында SOS батырмасын басты.'
          : _controller.text.trim();

      final uri = Uri.parse('${AppConfig.apiBaseUrl}/api/sos');

      final body = <String, dynamic>{
        'message': messageText,
        'comment': messageText,
        'type': 'sos',
        'source': 'sezim_app_mobile',
        'ts': DateTime.now().toIso8601String(),
        if (_userName != null && _userName!.isNotEmpty) 'userName': _userName,
        if (_userEmail != null && _userEmail!.isNotEmpty)
          'userEmail': _userEmail,
        if (_userPhone != null && _userPhone!.isNotEmpty)
          'userPhone': _userPhone,
        if (_userCity != null && _userCity!.isNotEmpty) 'userCity': _userCity,
      };

      if (_position != null) {
        body['lat'] = _position!.latitude;
        body['lng'] = _position!.longitude;
        body['accuracy'] = _position!.accuracy;
      }

      final resp = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          if (token != null) 'Authorization': 'Bearer $token',
        },
        body: jsonEncode(body),
      );

      if (!mounted) return;
      navigator.pop();

      if (resp.statusCode == 200) {
        rootMessenger.showSnackBar(
          const SnackBar(
            content: Text('SOS жіберілді. Жақын арада сізбен байланысады.'),
          ),
        );
      } else {
        rootMessenger.showSnackBar(
          SnackBar(
            content: Text(
              'SOS жіберу кезінде қате болды (${resp.statusCode}). Кейінірек қайталап көріңіз.',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      navigator.pop();
      rootMessenger.showSnackBar(
        const SnackBar(
          content: Text('Интернет немесе сервер қателігі. SOS жіберілмеді.'),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _sending = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: bottomInset + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 40,
            height: 4,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const Text(
            'SOS – жедел көмек',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Қауіпті немесе өте ауыр жағдайда осы батырма арқылы белгі бере аласың. '
            'Хабарлама жауапты адамға/қызметке жіберіледі.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Colors.black54,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.location_on_outlined, size: 18),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _locationStatus,
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'Қысқаша не болып жатқанын жазыңыз (міндетті емес)',
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed:
                      _sending ? null : () => Navigator.of(context).pop(),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text('Болдырмау'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: _sending ? null : _sendSos,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF4B5C),
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _sending
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(
                          'SOS жіберу',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
