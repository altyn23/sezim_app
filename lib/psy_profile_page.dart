import 'package:flutter/material.dart';

class PsyProfilePage extends StatelessWidget {
  const PsyProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    // Временно мок-данные (потом подцепим API)
    const name = "Айгерім Нұрланқызы";
    const city = "Астана";
    const specialty = "Психолог • Отбасы терапиясы";
    const experienceYears = 6;
    const verified = true;

    const rating = 4.8;
    const reviewsCount = 126;

    final certificates = const [
      "CBT (Когнитивті мінез-құлық терапиясы) сертификаты",
      "Отбасылық терапия курсы (2024)",
      "Психологиялық кеңес беру (Advanced)",
    ];

    final reviews = const [
      _Review(
          author: "Айдана",
          stars: 5,
          text: "Өте кәсіби. Сабырлы, нақты бағыт береді."),
      _Review(
          author: "Жанерке",
          stars: 4,
          text: "Маған көмектесті, жақсы тыңдайды."),
      _Review(
          author: "Аружан", stars: 5, text: "Сеанс өте пайдалы болды, рахмет!"),
    ];

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ProfileHeaderCard(
            name: name,
            city: city,
            specialty: specialty,
            experienceYears: experienceYears,
            verified: verified,
            rating: rating,
            reviewsCount: reviewsCount,
          ),
          const SizedBox(height: 14),
          _SectionTitle(
            title: "Сертификаттар",
            subtitle: "Клиент сенімі үшін сертификаттар міндетті",
            actionText: "Қосу",
            onAction: () {
              // TODO: сертификат upload/добавление
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Сертификат қосу (әзірге макет)")),
              );
            },
          ),
          const SizedBox(height: 10),
          ...certificates.map((c) => _ChipCard(text: c)),
          const SizedBox(height: 18),
          _SectionTitle(
            title: "Профиль сапасы",
            subtitle: "Админ психологтың сенімділігін осы бойынша бағалайды",
            actionText: "Өңдеу",
            onAction: () {
              // TODO: edit profile
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text("Профильді өңдеу (әзірге макет)")),
              );
            },
          ),
          const SizedBox(height: 10),
          const _QualityChecklist(),
          const SizedBox(height: 18),
          _SectionTitle(
            title: "Пікірлер мен рейтинг",
            subtitle: "Клиенттер бағасы (админ сапаны бақылайды)",
          ),
          const SizedBox(height: 10),
          _RatingSummary(rating: rating, reviewsCount: reviewsCount),
          const SizedBox(height: 10),
          ...reviews.map((r) => _ReviewCard(review: r)),
        ],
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

  const _ProfileHeaderCard({
    required this.name,
    required this.city,
    required this.specialty,
    required this.experienceYears,
    required this.verified,
    required this.rating,
    required this.reviewsCount,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF2F6BFF),
            Color(0xFF7A5CFF),
          ],
        ),
        boxShadow: const [
          BoxShadow(
            blurRadius: 22,
            offset: Offset(0, 12),
            color: Color(0x22000000),
          ),
        ],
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
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (verified)
                      const Icon(Icons.verified, color: Colors.white, size: 20),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  specialty,
                  style:
                      const TextStyle(color: Color(0xFFE9E9FF), fontSize: 13),
                ),
                const SizedBox(height: 6),
                Text(
                  "$city • Тәжірибе: $experienceYears жыл",
                  style:
                      const TextStyle(color: Color(0xFFE9E9FF), fontSize: 13),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _MiniStat(
                      title: "Рейтинг",
                      value: rating.toStringAsFixed(1),
                      icon: Icons.star,
                    ),
                    const SizedBox(width: 10),
                    _MiniStat(
                      title: "Пікір",
                      value: reviewsCount.toString(),
                      icon: Icons.chat_bubble_outline,
                    ),
                    const SizedBox(width: 10),
                    _MiniStat(
                      title: "Статус",
                      value: verified ? "Тексерілді" : "Тексерілмеген",
                      icon: Icons.shield_outlined,
                    ),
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
        color: Colors.white.withOpacity(0.18),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withOpacity(0.35)),
      ),
      child: const Icon(Icons.person, color: Colors.white, size: 30),
    );
  }
}

class _MiniStat extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const _MiniStat({
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.16),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withOpacity(0.22)),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style:
                        const TextStyle(color: Color(0xFFE9E9FF), fontSize: 11),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    softWrap: false,
                    value,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w800),
                  ),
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
    return Row(
      children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(subtitle,
                style: const TextStyle(color: Color(0xFF667085), fontSize: 12)),
          ]),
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
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE4E7EC)),
      ),
      child: Row(
        children: [
          const Icon(Icons.workspace_premium, color: Color(0xFF2F6BFF)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _QualityChecklist extends StatelessWidget {
  const _QualityChecklist();

  @override
  Widget build(BuildContext context) {
    final items = const [
      "Сертификат(тар) жүктелген",
      "Тәжірибе және бағыттары толтырылған",
      "Білім/лицензия көрсетілген",
      "Пікірлер қосулы (рейтинг есептеледі)",
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE4E7EC)),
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
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE4E7EC)),
      ),
      child: Row(
        children: [
          const Icon(Icons.star, color: Color(0xFFF79009)),
          const SizedBox(width: 10),
          Text(
            rating.toStringAsFixed(1),
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(width: 10),
          Text("($reviewsCount пікір)",
              style: const TextStyle(color: Color(0xFF667085))),
          const Spacer(),
          const Icon(Icons.insights, color: Color(0xFF2F6BFF)),
          const SizedBox(width: 6),
          const Text("Админ бақылауы",
              style: TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  final _Review review;

  const _ReviewCard({required this.review});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE4E7EC)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(review.author,
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              const Spacer(),
              _Stars(count: review.stars),
            ],
          ),
          const SizedBox(height: 8),
          Text(review.text, style: const TextStyle(color: Color(0xFF344054))),
        ],
      ),
    );
  }
}

class _Stars extends StatelessWidget {
  final int count;
  const _Stars({required this.count});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(
        5,
        (i) => Icon(
          i < count ? Icons.star : Icons.star_border,
          size: 16,
          color: const Color(0xFFF79009),
        ),
      ),
    );
  }
}

class _Review {
  final String author;
  final int stars;
  final String text;

  const _Review(
      {required this.author, required this.stars, required this.text});
}
