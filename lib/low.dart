import 'package:flutter/material.dart';

class LawItem {
  final String id;
  final String title;
  final String article;
  final String description;
  final String imageUrl;

  LawItem({
    required this.id,
    required this.title,
    required this.article,
    required this.description,
    required this.imageUrl,
  });
}

class LowScreen extends StatefulWidget {
  const LowScreen({super.key});

  @override
  State<LowScreen> createState() => _LowScreenState();
}

class _LowScreenState extends State<LowScreen> {
  final TextEditingController _searchController = TextEditingController();

  final List<LawItem> _allLaws = [
  LawItem(
    id: '1',
    title: 'Всеобщие принципы равенства',
    article: 'Конституция РК',
    description:
        'Гарантирует равенство прав и свобод всех граждан, независимо от пола, внешнего вида и религии. '
        'Никто не может быть дискриминирован на основании одежды или вероисповедания.',
        imageUrl: 'assets/images/Unknown.jpeg',
  ),
  LawItem(
    id: '2',
    title: 'Задача Уголовного кодекса — защита личности',
    article: 'УК РК ст. 2',
    description:
        'Уголовный кодекс защищает права, свободы и законные интересы личности и общества. '
        'Он определяет, какие действия считаются преступлениями и устанавливает наказания.',
                imageUrl: 'assets/images/Unknown.jpeg',
  ),
  LawItem(
    id: '3',
    title: 'Бытовое насилие',
    article: 'Закон РК «О профилактике бытового насилия»',
    description:
        'Предусматривает защиту от насилия в семье и близких отношениях, включая меры профилактики и защитные приказы.',
          imageUrl: 'assets/images/Unknown.jpeg',
  ),
  LawItem(
    id: '4',
    title: 'Побои и физическое насилие',
    article: 'УК РК (разные статьи о причинении вреда)',
    description:
        'Любое физическое насилие, включая побои и причинение вреда здоровью, является преступлением. '
        'Полиция обязана расследовать такие случаи.',
          imageUrl: 'assets/images/Unknown.jpeg',
),
  LawItem(
    id: '5',
    title: 'Сталкинг (преследование)',
    article: 'УК РК ст. 115‑1',
    description:
        'Навязчивое преследование человека против его воли — уголовное правонарушение. '
        'За это могут назначаться штрафы, общественные работы или арест. :contentReference[oaicite:1]{index=1}',
          imageUrl: 'assets/images/Unknown.jpeg',
),
  LawItem(
    id: '6',
    title: 'Угроза насилием',
    article: 'УК РК ст. 115',
    description:
        'Угроза убийством или причинением тяжкого вреда — преступление, даже если побои ещё не были нанесены.',
          imageUrl: 'assets/images/Unknown.jpeg',
),
  LawItem(
    id: '7',
    title: 'Оскорбление личности',
    article: 'УК РК ст. 131',
    description:
        'Оскорбление, унижающее честь и достоинство человека, является уголовно наказуемым действием.',
          imageUrl: 'assets/images/Unknown.jpeg',
),
  LawItem(
    id: '8',
    title: 'Разжигание розни (в т.ч. религиозной)',
    article: 'УК РК ст. 174',
    description:
        'Действия, направленные на разжигание социальной или религиозной розни, наказуемы — вплоть до лишения свободы. :contentReference[oaicite:2]{index=2}',
          imageUrl: 'assets/images/Unknown.jpeg',
),
  LawItem(
    id: '9',
    title: 'Угроза или насилие в связи с правосудием',
    article: 'УК РК ст. 409',
    description:
        'Угроза или нанесение насилия в отношении людей, участвующих в правосудии или расследовании, наказуемы. :contentReference[oaicite:3]{index=3}',
          imageUrl: 'assets/images/Unknown.jpeg',
),
  LawItem(
    id: '10',
    title: 'Насилие в общественном месте',
    article: 'УК РК (общие нормы)',
    description:
        'Любое насилие в общественном месте (улица, транспорт, работа, школа) также незаконно и карается по УК.',
          imageUrl: 'assets/images/Unknown.jpeg',
),
  LawItem(
    id: '11',
    title: 'Экономическое насилие',
    article: 'УК и КоАП РК (в зависимости от ситуации)',
    description:
        'Принуждение к отказу от дохода, контроль над финансовыми ресурсами и другие формы экономического давления могут быть наказуемы.',
          imageUrl: 'assets/images/Unknown.jpeg',
),
  LawItem(
    id: '12',
    title: 'Психологическое насилие',
    article: 'Закон РК «О профилактике бытового насилия»',
    description:
        'Запугивание, угрозы, оскорбления и другие формы морального давления признаются психологическим насилием.',
          imageUrl: 'assets/images/Unknown.jpeg',
),
  LawItem(
    id: '13',
    title: 'Цифровые угрозы и домогательства',
    article: 'УК РК и КоАП РК',
    description:
        'Угрозы, домогательства или преследование через интернет также могут быть наказуемы по закону.',
          imageUrl: 'assets/images/Unknown.jpeg',
),
  // LawItem(
  //   id: '14',
  //   title: 'Принуждение к браку',
  //   article: 'УК РК (новые поправки)',
  //   description:
  //       'Принуждение к вступлению в брак против воли человека является уголовным преступлением. :contentReference[oaicite:4]{index=4}',
  // ),
  // LawItem(
  //   id: '15',
  //   title: 'Покушение на жизнь и здоровье',
  //   article: 'УК РК (статьи об умышленном убийстве и тяжком вреде)',
  //   description:
  //       'Убийство или причинение тяжкого вреда здоровью — самые тяжкие преступления с серьёзными наказаниями.',
  // ),
  // LawItem(
  //   id: '16',
  //   title: 'Похищение человека',
  //   article: 'УК РК (статьи о похищении)',
  //   description:
  //       'Похищение человека против его воли — уголовно наказуемо, и потерпевший имеет право на защиту.',
  // ),
  // LawItem(
  //   id: '17',
  //   title: 'Защитный (ограничительный) приказ',
  //   article: 'Закон РК «О профилактике бытового насилия»',
  //   description:
  //       'Государственная мера, запрещающая обидчику приближаться или контактировать с пострадавшей.',
  // ),
  // LawItem(
  //   id: '18',
  //   title: 'Процессуальные права пострадавшего',
  //   article: 'УПК РК',
  //   description:
  //       'Потерпевший имеет право участвовать в деле, подавать доказательства и требовать компенсации и защиты. :contentReference[oaicite:5]{index=5}',
  // ),
  // LawItem(
  //   id: '19',
  //   title: 'Защита персональных данных',
  //   article: 'Закон РК о персональных данных',
  //   description:
  //       'Незаконный сбор или распространение личной информации без согласия личности запрещён и защищается законом.',
  // ),
  // LawItem(
  //   id: '20',
  //   title: 'Запрет на дискриминацию',
  //   article: 'Закон РК «О государственных гарантиях равных прав»',
  //   description:
  //       'Ограничение прав из‑за пола, вероисповедания или внешнего вида запрещено законом.',
  // ),
  // LawItem(
  //   id: '21',
  //   title: 'Тяжкие и особо тяжкие преступления',
  //   article: 'УК РК (соответствующие части)',
  //   description:
  //       'Тяжкие преступления (покушение на убийство, изнасилование, похищение и др.) имеют самые строгие наказания.',
  // ),
  // LawItem(
  //   id: '22',
  //   title: 'Обязанности полиции в деле насилия',
  //   article: 'Законы об МВД и полиции',
  //   description:
  //       'Полиция обязана реагировать на сообщения о насилии и преследовании и принимать соответствующие меры.',
  // ),
  // LawItem(
  //   id: '23',
  //   title: 'Ответственность за клевету',
  //   article: 'УК и КоАП РК (клевета и оскорбление)',
  //   description:
  //       'Ложные обвинения, клевета и порочащие слухи также могут быть наказуемы.',
  // ),
  // LawItem(
  //   id: '24',
  //   title: 'Усиление наказания за мотивы ненависти',
  //   article: 'УК РК (отягчающие обстоятельства)',
  //   description:
  //       'Если преступление совершено по мотивам ненависти (по религии или другим признакам), наказание усиливается. :contentReference[oaicite:6]{index=6}',
  // ),
    
  ];

  String _query = '';

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() {
        _query = _searchController.text.trim().toLowerCase();
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final filtered = _allLaws.where((law) {
      if (_query.isEmpty) return true;
      return law.title.toLowerCase().contains(_query) ||
          law.article.toLowerCase().contains(_query) ||
          law.description.toLowerCase().contains(_query);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Законы',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Поиск...',
                prefixIcon:
                    Icon(Icons.search, color: theme.colorScheme.primary),
              ),
            ),
            const SizedBox(height: 20),

            Expanded(
              child: filtered.isEmpty
                  ? const Center(
                      child: Text(
                        'Ничего не найдено',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 14),
                      ),
                    )
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        return _LawCard(law: filtered[index]);
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LawCard extends StatelessWidget {
  final LawItem law;

  const _LawCard({required this.law});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => LawDetailsScreen(law: law),
          ),
        );
      },
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        elevation: 1.5,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                law.title,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                law.article,
                style: const TextStyle(
                  fontWeight: FontWeight.w500,
                  color: Colors.black54,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                law.description.length > 100
                    ? '${law.description.substring(0, 100)}...'
                    : law.description,
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LawDetailsScreen extends StatelessWidget {
  final LawItem law;

  const LawDetailsScreen({super.key, required this.law});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(law.title),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: ListView(
          children: [
            Text(
              law.article,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 17,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              law.description,
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text(
                '⚠️ Эта информация носит справочный характер.',
                style: TextStyle(fontSize: 13),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
