import 'package:flutter/material.dart';

import 'ui/app_chrome.dart';

class LawItem {
  final String id;
  final String title;
  final String article;
  final String description;
  final String simple;
  final List<String> keywords;

  const LawItem({
    required this.id,
    required this.title,
    required this.article,
    required this.description,
    required this.simple,
    required this.keywords,
  });
}

class LowScreen extends StatefulWidget {
  final bool showBottomNav;

  const LowScreen({super.key, this.showBottomNav = false});

  @override
  State<LowScreen> createState() => _LowScreenState();
}

class _LowScreenState extends State<LowScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  final List<LawItem> _allLaws = const [
    LawItem(
      id: 'constitution-14',
      title: 'Теңдік және кемсітпеу',
      article: 'Қазақстан Республикасының Конституциясы, 14-бап',
      description:
          'Заң мен сот алдында жұрттың бәрі тең. Тегіне, әлеуметтік, лауазымдық және мүліктік жағдайына, жынысына, нәсіліне, ұлтына, тіліне, дінге көзқарасына, нанымына, тұрғылықты жеріне немесе өзге де жағдайларға байланысты ешкімді кемсітуге болмайды.',
      simple:
          'Сені жынысыңа, киіміңе, дініңе, ұлтыңа немесе жағдайыңа қарап кемсітуге болмайды. Қорғау сұрауға бәрінің құқығы тең.',
      keywords: ['теңдік', 'кемсіту', 'құқық', 'әйел'],
    ),
    LawItem(
      id: 'uk-32',
      title: 'Қажетті қорғаныс',
      article: 'Қазақстан Республикасының Қылмыстық кодексі, 32-бап',
      description:
          'Адам өзiнiң және басқа адамдардың жеке басын, құқықтарын, тұрғынжайын, мүлкін және заңмен қорғалатын мүдделерін қоғамға қауіпті қолсұғушылықтан қорғауға құқылы. Қажетті қорғаныс құқығы адамға шабуылдан қашу немесе көмек шақыру мүмкіндігі болғанына қарамастан тиесілі.',
      simple:
          'Егер саған немесе басқа адамға нақты қауіп төніп тұрса, өзіңді қорғауға құқығың бар. Бірақ қорғаныс шабуылдың қауіптілігіне сай болуы керек.',
      keywords: ['қорғаныс', 'өзін қорғау', 'қауіп', 'шабуыл'],
    ),
    LawItem(
      id: 'koap-73',
      title: 'Отбасылық-тұрмыстық қатынастардағы құқық бұзушылық',
      article: 'Әкімшілік құқық бұзушылық туралы кодекс, 73-бап',
      description:
          'Отбасылық-тұрмыстық қатынастағы адамдарға қатысты былапыт сөйлеу, қорлап тиісу, кемсіту, үй заттарын бүлдіру және тыныштығын бұзатын басқа да әрекеттер үшін әкімшілік жауаптылық көзделеді, егер әрекетте қылмыстық құқық бұзушылық белгілері болмаса.',
      simple:
          'Үй ішінде қорлау, қорқыту, мүлікті сындыру, тыныштық бермеу де “жай жанжал” емес. Мұндай жағдай полицияға хабарлауға негіз болады.',
      keywords: ['тұрмыстық', 'отбасы', 'қорлау', 'кемсіту'],
    ),
    LawItem(
      id: 'prevention-245',
      title: 'Құқық бұзушылық профилактикасы және қорғау шаралары',
      article:
          '«Құқық бұзушылық профилактикасы туралы» ҚР Заңы, 30.12.2025 №245-VIII',
      description:
          'Бұл заң құқық бұзушылықтардың алдын алу бойынша мемлекеттік органдардың, ұйымдардың және азаматтардың қызметінің құқықтық, әлеуметтік және ұйымдастырушылық негіздерін белгілейді. 2009 жылғы тұрмыстық зорлық-зомбылық профилактикасы туралы заң 2025 жылғы жаңа заңмен күшін жойды.',
      simple:
          'Қазір тұрмыстық зорлық-зомбылыққа қатысты алдын алу шаралары жаңа профилактика заңымен және кодекстермен бірге қолданылады. Қауіп болса, полициядан қорғау шараларын сұрау керек.',
      keywords: ['профилактика', 'қорғау', 'полиция', 'қауіпсіздік'],
    ),
    LawItem(
      id: 'uk-106',
      title: 'Денсаулыққа ауыр зиян келтіру',
      article: 'Қылмыстық кодекс, 106-бап',
      description:
          'Денсаулыққа қасақана ауыр зиян келтіру қылмыстық жауаптылыққа әкеп соғады. Бұл өмірге қауіпті жарақат, ауыр зардап немесе ұзақ емделуді қажет ететін зиян болуы мүмкін.',
      simple:
          'Қатты ұрып, ауыр жарақат салса, бұл әкімшілік іс емес, қылмыстық іс болуы мүмкін. Дәрігерге қаралып, жарақатты тіркету маңызды.',
      keywords: ['ауыр зиян', 'жарақат', 'ұру', 'денсаулық'],
    ),
    LawItem(
      id: 'uk-107',
      title: 'Денсаулыққа орташа зиян келтіру',
      article: 'Қылмыстық кодекс, 107-бап',
      description:
          'Денсаулыққа қасақана ауырлығы орташа зиян келтіру үшін айыппұл, қоғамдық жұмыстар, бас бостандығын шектеу немесе айыру түріндегі жауаптылық қарастырылған.',
      simple:
          'Жарақат ауыр емес болып көрінсе де, емделуді қажет етсе немесе денсаулыққа нақты зиян келсе, оны тіркетіп, арыз беруге болады.',
      keywords: ['орташа зиян', 'денсаулық', 'жарақат'],
    ),
    LawItem(
      id: 'uk-108-1',
      title: 'Денсаулыққа жеңіл зиян келтіру',
      article: 'Қылмыстық кодекс, 108-1-бап',
      description:
          'Денсаулыққа қасақана жеңіл зиян келтіру қылмыстық құқық бұзушылық ретінде қаралады және айыппұл, қоғамдық жұмыстар немесе қамақ түріндегі жазаға әкеп соғуы мүмкін.',
      simple:
          'Көгеру, жара, жеңіл жарақат та ескерусіз қалмауы керек. Фото, дәрігер қорытындысы және куәгерлер кейін дәлел бола алады.',
      keywords: ['жеңіл зиян', 'көгеру', 'жара'],
    ),
    LawItem(
      id: 'uk-109-1',
      title: 'Ұрып-соғу',
      article: 'Қылмыстық кодекс, 109-1-бап',
      description:
          'Ұрып-соғу немесе денсаулыққа жеңіл зиян келтірмесе де тән ауырсынуын келтіретін өзге де күш қолдану әрекеттері үшін қылмыстық жауаптылық көзделеді.',
      simple:
          '“Ізі қалмады” деген сөз жауаптылық жоқ дегенді білдірмейді. Ауырсыну келтіретін күш қолданудың өзі заң бойынша қаралады.',
      keywords: ['ұрып-соғу', 'күш қолдану', 'ауырсыну'],
    ),
    LawItem(
      id: 'uk-110',
      title: 'Қинау',
      article: 'Қылмыстық кодекс, 110-бап',
      description:
          'Жүйелі түрде ұрып-соғу немесе өзге зорлық әрекеттері арқылы тән немесе психикалық зардап келтіру қинау ретінде бағалануы мүмкін.',
      simple:
          'Қайталанатын қорлық, ұру, қорқыту, психологиялық қысым — бір реттік жанжал емес. Мұндай жағдайды күнделікке жазып, дәлел жинау маңызды.',
      keywords: ['қинау', 'психологиялық', 'қайталану', 'қысым'],
    ),
    LawItem(
      id: 'uk-115',
      title: 'Қорқыту',
      article: 'Қылмыстық кодекс, 115-бап',
      description:
          'Өлтіремін немесе денсаулыққа ауыр зиян келтіремін деп қорқыту нақты қауіп ретінде қабылданса, қылмыстық жауаптылыққа негіз болуы мүмкін.',
      simple:
          'Хабарлама, аудио, қоңырау жазбасы, скриншот сияқты дәлелдерді сақта. Қорқыту қайталанса немесе нақты қауіп болса, дереу көмек шақыр.',
      keywords: ['қорқыту', 'қауіп', 'хабарлама'],
    ),
    LawItem(
      id: 'uk-120-121',
      title: 'Жыныстық зорлық-зомбылық',
      article: 'Қылмыстық кодекс, 120 және 121-баптар',
      description:
          'Зорлау және сексуалдық сипаттағы зорлық-зомбылық әрекеттері ауыр қылмыстарға жатады. Кәмелетке толмағандарға, дәрменсіз күйдегі адамға немесе күш қолдану арқылы жасалған әрекеттер үшін жауаптылық күшейеді.',
      simple:
          'Келісімсіз жасалған кез келген сексуалдық әрекетке “өзі кінәлі” деген түсінік жүрмейді. Медициналық көмекке жүгініп, дәлелдерді сақтаған дұрыс.',
      keywords: ['зорлау', 'жыныстық', 'келісім', 'сексуалдық'],
    ),
    LawItem(
      id: 'uk-125',
      title: 'Адамды ұрлау',
      article: 'Қылмыстық кодекс, 125-бап',
      description:
          'Адамды еркінен тыс алып кету немесе ұстау қылмыстық жауаптылыққа әкеп соғады.',
      simple:
          'Біреу сені еркіңнен тыс алып кетсе, қамап қойса немесе кетуге мүмкіндік бермесе, бұл қауіпті жағдай. Орналасқан жеріңді сенімді адамға жіберуге тырыс.',
      keywords: ['ұрлау', 'қамау', 'еркіндік'],
    ),
    LawItem(
      id: 'support-services',
      title: 'Зардап шеккендерге арнайы әлеуметтік қызметтер',
      article: 'Арнайы әлеуметтік қызметтер стандарты',
      description:
          'Тұрмыстық зорлық-зомбылықтан зардап шеккен адамдарға уақытша болу, кеңес беру, психологиялық және әлеуметтік қолдау қызметтері көрсетілуі мүмкін.',
      simple:
          'Қауіпсіз жер керек болса, дағдарыс орталықтары мен әлеуметтік қызметтерге жүгінуге болады. Бұл тек полиция емес, қолдау алу жолы.',
      keywords: ['дағдарыс орталығы', 'қолдау', 'әлеуметтік қызмет'],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() {
      setState(() => _query = _searchController.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final filtered = _allLaws.where((law) {
      if (_query.isEmpty) return true;
      return law.title.toLowerCase().contains(_query) ||
          law.article.toLowerCase().contains(_query) ||
          law.description.toLowerCase().contains(_query) ||
          law.simple.toLowerCase().contains(_query) ||
          law.keywords.any((x) => x.toLowerCase().contains(_query));
    }).toList();

    return Scaffold(
      appBar: widget.showBottomNav
          ? AppBar(
              title: Text('Құқық', style: sezimTitleStyle(context)),
              centerTitle: true,
            )
          : null,
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Іздеу...',
                  prefixIcon: Icon(Icons.search, color: cs.primary),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: filtered.isEmpty
                    ? const Center(child: Text('Ештеңе табылмады'))
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 18),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, index) =>
                            _LawCard(law: filtered[index]),
                      ),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar:
          widget.showBottomNav ? const SezimBottomNav(currentIndex: 2) : null,
    );
  }
}

class _LawCard extends StatelessWidget {
  final LawItem law;

  const _LawCard({required this.law});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    return Material(
      color: cs.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => LawDetailsScreen(law: law)),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                law.title,
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 16,
                  color: cs.primary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                law.article,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: cs.onSurface.withValues(alpha: 0.62),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                law.simple,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.35,
                  fontWeight: FontWeight.w700,
                  color: cs.onSurface.withValues(alpha: 0.82),
                ),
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
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        leading: sezimBackButton(context),
        title: Text('Бап түсіндірмесі', style: sezimTitleStyle(context)),
        centerTitle: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Text(law.title, style: sezimTitleStyle(context, size: 22)),
          const SizedBox(height: 8),
          Text(
            law.article,
            style: TextStyle(
              color: cs.primary,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 16),
          _DetailBlock(
            icon: Icons.description_outlined,
            title: 'Заңда не айтылған',
            text: law.description,
          ),
          const SizedBox(height: 12),
          _DetailBlock(
            icon: Icons.lightbulb_outline,
            title: 'Қарапайым тілмен',
            text: law.simple,
          ),
          const SizedBox(height: 12),
          const _DetailBlock(
            icon: Icons.info_outline,
            title: 'Ескерту',
            text:
                'Бұл бөлім анықтамалық ақпарат береді. Нақты жағдайда полицияға, адвокатқа немесе дағдарыс орталығына жүгінген дұрыс.',
          ),
        ],
      ),
      bottomNavigationBar: const SezimBottomNav(currentIndex: 2),
    );
  }
}

class _DetailBlock extends StatelessWidget {
  final IconData icon;
  final String title;
  final String text;

  const _DetailBlock({
    required this.icon,
    required this.title,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.55)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w900, fontSize: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            text,
            style: TextStyle(
              height: 1.45,
              fontWeight: FontWeight.w700,
              color: cs.onSurface.withValues(alpha: 0.82),
            ),
          ),
        ],
      ),
    );
  }
}
