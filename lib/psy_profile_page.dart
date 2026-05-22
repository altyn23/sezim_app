import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'config.dart';

class PsyProfilePage extends StatefulWidget {
  const PsyProfilePage({super.key});

  @override
  State<PsyProfilePage> createState() => _PsyProfilePageState();
}

class _PsyProfilePageState extends State<PsyProfilePage> {
  final _storage = const FlutterSecureStorage();

  bool _loading = true;
  bool _saving = false;
  String? _token;

  String _name = 'Психолог';
  String _email = '';
  String _city = '';
  String _specialty = '';
  int _experienceYears = 0;
  String _about = '';
  List<String> _certificates = [];

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _loading = true);
    try {
      _token = await _storage.read(key: 'auth_token');
      if (_token == null || _token!.isEmpty) {
        if (mounted) setState(() => _loading = false);
        return;
      }

      final res = await http.get(
        Uri.parse('${AppConfig.apiBaseUrl}/api/user/me'),
        headers: {'Authorization': 'Bearer $_token'},
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        if (!mounted) return;
        setState(() {
          _name = (data['name'] ?? '').toString().trim().isEmpty
              ? 'Психолог'
              : data['name'].toString().trim();
          _email = (data['email'] ?? '').toString();
          _city = (data['city'] ?? '').toString();
          _specialty = (data['specialty'] ?? '').toString();
          _experienceYears =
              int.tryParse('${data['experienceYears'] ?? 0}') ?? 0;
          _about = (data['about'] ?? '').toString();
          _certificates = ((data['certificates'] as List?) ?? [])
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList();
          _loading = false;
        });
      } else {
        if (mounted) {
          setState(() => _loading = false);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Профиль жүктелмеді: ${res.statusCode}')),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Серверге қосылу қатесі')),
        );
      }
    }
  }

  Future<void> _saveProfile({
    required String name,
    required String city,
    required String specialty,
    required int experienceYears,
    required String about,
    required List<String> certificates,
  }) async {
    if (_token == null || _token!.isEmpty) return;

    setState(() => _saving = true);
    try {
      final res = await http.patch(
        Uri.parse('${AppConfig.apiBaseUrl}/api/user/me'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $_token',
        },
        body: jsonEncode({
          'name': name,
          'city': city,
          'specialty': specialty,
          'experienceYears': experienceYears,
          'about': about,
          'certificates': certificates,
        }),
      );

      if (res.statusCode == 200) {
        if (!mounted) return;
        setState(() {
          _name = name;
          _city = city;
          _specialty = specialty;
          _experienceYears = experienceYears;
          _about = about;
          _certificates = certificates;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Профиль сақталды ✅')),
        );
      } else {
        String msg = 'Сақтау қатесі';
        try {
          final m = jsonDecode(res.body) as Map<String, dynamic>;
          msg = m['message']?.toString() ?? msg;
        } catch (_) {}
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(msg)));
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Серверге қосылу қатесі')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _openEditProfile() async {
    final nameC = TextEditingController(text: _name);
    final cityC = TextEditingController(text: _city);
    final specialtyC = TextEditingController(text: _specialty);
    final yearsC = TextEditingController(text: _experienceYears.toString());
    final aboutC = TextEditingController(text: _about);

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 12,
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Профильді өңдеу',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            _Field(controller: nameC, label: 'Аты-жөні'),
            _Field(controller: cityC, label: 'Қала'),
            _Field(controller: specialtyC, label: 'Мамандық/бағыт'),
            _Field(
              controller: yearsC,
              label: 'Тәжірибе (жыл)',
              keyboard: TextInputType.number,
            ),
            _Field(
                controller: aboutC,
                label: 'Өзі туралы',
                minLines: 3,
                maxLines: 5),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Сақтау'),
              ),
            ),
          ],
        ),
      ),
    );

    if (ok == true) {
      await _saveProfile(
        name: nameC.text.trim().isEmpty ? 'Психолог' : nameC.text.trim(),
        city: cityC.text.trim(),
        specialty: specialtyC.text.trim(),
        experienceYears: int.tryParse(yearsC.text.trim()) ?? 0,
        about: aboutC.text.trim(),
        certificates: _certificates,
      );
    }
  }

  Future<void> _openCertificatesEditor() async {
    final certs = List<String>.from(_certificates);
    final inputC = TextEditingController();

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (context, setLocal) {
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Сертификаттар',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: inputC,
                        decoration: const InputDecoration(
                          labelText: 'Сертификат атауы',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: () {
                        final v = inputC.text.trim();
                        if (v.isEmpty) return;
                        setLocal(() {
                          certs.add(v);
                          inputC.clear();
                        });
                      },
                      icon: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (certs.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 10),
                    child: Text('Сертификаттар әлі жоқ'),
                  ),
                ...certs.asMap().entries.map(
                      (e) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.workspace_premium),
                        title: Text(e.value),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () =>
                              setLocal(() => certs.removeAt(e.key)),
                        ),
                      ),
                    ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, true),
                    child: const Text('Сақтау'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (ok == true) {
      await _saveProfile(
        name: _name,
        city: _city,
        specialty: _specialty,
        experienceYears: _experienceYears,
        about: _about,
        certificates: certs,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final rating = (_certificates.isEmpty ? 4.5 : 4.8);
    final reviewsCount = _certificates.length * 12;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ProfileHeaderCard(
            name: _name,
            city: _city.isEmpty ? 'Қала көрсетілмеген' : _city,
            specialty: _specialty.isEmpty ? 'Психолог' : _specialty,
            experienceYears: _experienceYears,
            verified: true,
            rating: rating,
            reviewsCount: reviewsCount,
            email: _email,
          ),
          const SizedBox(height: 14),
          _SectionTitle(
            title: 'Сертификаттар',
            subtitle: 'Клиент сенімі үшін сертификаттар міндетті',
            actionText: 'Өңдеу',
            onAction: _saving ? null : _openCertificatesEditor,
          ),
          const SizedBox(height: 10),
          if (_certificates.isEmpty)
            const _ChipCard(text: 'Сертификат әлі қосылмаған')
          else
            ..._certificates.map((c) => _ChipCard(text: c)),
          const SizedBox(height: 18),
          _SectionTitle(
            title: 'Профиль сапасы',
            subtitle: 'Клиенттер көретін ақпарат',
            actionText: 'Өңдеу',
            onAction: _saving ? null : _openEditProfile,
          ),
          const SizedBox(height: 10),
          _QualityChecklist(
            about: _about,
            certificatesCount: _certificates.length,
            specialty: _specialty,
            experienceYears: _experienceYears,
          ),
          const SizedBox(height: 18),
          _RatingSummary(rating: rating, reviewsCount: reviewsCount),
          if (_saving) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(minHeight: 3),
          ],
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final TextInputType? keyboard;
  final int minLines;
  final int maxLines;

  const _Field({
    required this.controller,
    required this.label,
    this.keyboard,
    this.minLines = 1,
    this.maxLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: controller,
        keyboardType: keyboard,
        minLines: minLines,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}

class _ProfileHeaderCard extends StatelessWidget {
  final String name;
  final String city;
  final String specialty;
  final int experienceYears;
  final bool verified;
  final double rating;
  final int reviewsCount;
  final String email;

  const _ProfileHeaderCard({
    required this.name,
    required this.city,
    required this.specialty,
    required this.experienceYears,
    required this.verified,
    required this.rating,
    required this.reviewsCount,
    required this.email,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cs.primary, cs.secondary],
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Avatar(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (verified)
                      const Icon(Icons.verified, color: Colors.white, size: 20),
                  ],
                ),
                const SizedBox(height: 6),
                Text(specialty,
                    style: const TextStyle(
                        color: Color(0xFFE9E9FF), fontSize: 13)),
                const SizedBox(height: 6),
                Text(
                  '$city • Тәжірибе: $experienceYears жыл',
                  style:
                      const TextStyle(color: Color(0xFFE9E9FF), fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(email,
                    style: const TextStyle(
                        color: Color(0xFFD9DEFF), fontSize: 12)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _MiniStat(
                        title: 'Рейтинг',
                        value: rating.toStringAsFixed(1),
                        icon: Icons.star),
                    const SizedBox(width: 10),
                    _MiniStat(
                        title: 'Пікір',
                        value: reviewsCount.toString(),
                        icon: Icons.chat_bubble_outline),
                  ],
                ),
              ],
            ),
          )
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      width: 56,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
      ),
      child: const Icon(Icons.person, color: Colors.white, size: 30),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const _MiniStat(
      {required this.title, required this.value, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Color(0xFFE9E9FF), fontSize: 11)),
                  const SizedBox(height: 2),
                  Text(value,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? actionText;
  final VoidCallback? onAction;

  const _SectionTitle({
    required this.title,
    required this.subtitle,
    this.actionText,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: cs.onSurface.withValues(alpha: 0.64),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        if (actionText != null)
          TextButton(
            onPressed: onAction,
            child: Text(actionText!,
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
      ],
    );
  }
}

class _ChipCard extends StatelessWidget {
  final String text;

  const _ChipCard({required this.text});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        children: [
          Icon(Icons.workspace_premium, color: cs.primary),
          const SizedBox(width: 10),
          Expanded(
              child: Text(text,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}

class _QualityChecklist extends StatelessWidget {
  final int certificatesCount;
  final String specialty;
  final int experienceYears;
  final String about;

  const _QualityChecklist({
    required this.certificatesCount,
    required this.specialty,
    required this.experienceYears,
    required this.about,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    final items = <String>[
      certificatesCount > 0
          ? 'Сертификат(тар) қосылған'
          : 'Сертификат қосылмаған',
      specialty.isNotEmpty ? 'Бағыты толтырылған' : 'Бағыты толтырылмаған',
      experienceYears > 0 ? 'Тәжірибе көрсетілген' : 'Тәжірибе көрсетілмеген',
      about.isNotEmpty
          ? 'Өзі туралы бөлім толтырылған'
          : 'Өзі туралы бөлім бос',
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        children: items
            .map(
              (t) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle, color: Color(0xFF12B76A)),
                    const SizedBox(width: 10),
                    Expanded(
                        child: Text(t,
                            style: const TextStyle(
                                fontSize: 13, fontWeight: FontWeight.w600))),
                  ],
                ),
              ),
            )
            .toList(),
      ),
    );
  }
}

class _RatingSummary extends StatelessWidget {
  final double rating;
  final int reviewsCount;

  const _RatingSummary({required this.rating, required this.reviewsCount});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Row(
        children: [
          const Icon(Icons.star, color: Color(0xFFF79009)),
          const SizedBox(width: 10),
          Text(rating.toStringAsFixed(1),
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
          const SizedBox(width: 10),
          Text(
            '($reviewsCount пікір)',
            style: TextStyle(color: cs.onSurface.withValues(alpha: 0.64)),
          ),
        ],
      ),
    );
  }
}
