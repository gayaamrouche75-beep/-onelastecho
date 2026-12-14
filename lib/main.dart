import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

const _sweatcoinUrl = 'https://swcapp.com/i/gayaamrouche76006351605';
const _instagramUrl = 'https://www.instagram.com/amrouche_gaya';
const _tiktokUrl = 'https://www.tiktok.com/@gayaamrouche23';
const _youtubeUrl = 'https://www.youtube.com/@GayaAmrouche';
const _facebookUrl = 'https://www.facebook.com/profile.php?id=100082302203362';
const _latestReleaseUrl =
    'https://api.github.com/repos/gayaamrouche75-beep/-onelastecho/releases/latest';
const _updateChannel = MethodChannel('com.onelastecho.v4/app_updates');

const _darkBackground = Color(0xFF030806);
const _darkCard = Color(0xFF0D170E);
const _darkElevated = Color(0xFF102719);
const _greenAccent = Color(0xFFB7FF63);
const _holidayBackground = Color(0xFF0A1128);
const _holidayCard = Color(0xFF121E3C);
const _goldAccent = Color(0xFFFFD700);

class _AvailableUpdate {
  const _AvailableUpdate({required this.version, required this.downloadUrl});

  final String version;
  final Uri downloadUrl;
}

void main() => runApp(const GayaApp());

class GayaApp extends StatefulWidget {
  const GayaApp({super.key});

  @override
  State<GayaApp> createState() => _GayaAppState();
}

class _GayaAppState extends State<GayaApp> {
  bool holidayMode = false;

  @override
  Widget build(BuildContext context) {
    final accent = holidayMode ? _goldAccent : _greenAccent;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Gaya Amrouche — Sweatcoin',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor:
            holidayMode ? _holidayBackground : _darkBackground,
        colorScheme: ColorScheme.fromSeed(
          seedColor: accent,
          brightness: Brightness.dark,
          surface: holidayMode ? _holidayCard : _darkCard,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.black.withOpacity(.25),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: accent.withOpacity(.25)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: accent.withOpacity(.2)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: accent),
          ),
        ),
      ),
      home: const BundledSitePage(
        assetName: 'index.html',
        title: 'Gaya Amrouche — Sweatcoin',
      ),
    );
  }
}

class LandingPage extends StatefulWidget {
  const LandingPage({
    required this.holidayMode,
    required this.onThemeChanged,
    super.key,
  });

  final bool holidayMode;
  final VoidCallback onThemeChanged;

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _scrollController = ScrollController();
  final _sectionKeys = List.generate(10, (_) => GlobalKey());
  final List<_Review> _reviews = [
    const _Review(
      'Sarah M.',
      'Grâce à Gaya, j’ai découvert Sweatcoin. Chaque balade me motive à bouger davantage.',
    ),
    const _Review(
      'Karim B.',
      'La communauté est super motivante. Les défis m’aident à garder le rythme.',
    ),
    const _Review(
      'Lina T.',
      'Une créatrice qui partage ses conseils et donne envie de rester active.',
    ),
  ];

  Color get _accent => widget.holidayMode ? _goldAccent : _greenAccent;
  Color get _card => widget.holidayMode ? _holidayCard : _darkCard;
  Color get _elevated => widget.holidayMode ? const Color(0xFF1A2A4A) : _darkElevated;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openUrl(String value) async {
    final uri = Uri.parse(value);
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’ouvrir ce lien.')),
      );
    }
  }

  Future<void> _scrollTo(int index) async {
    if (index < 0 || index >= _sectionKeys.length) return;
    Navigator.of(context).maybePop();
    await Future<void>.delayed(const Duration(milliseconds: 220));
    final targetContext = _sectionKeys[index].currentContext;
    if (targetContext != null) {
      await Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    }
  }

  void _showSitePage(String assetName, String title) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BundledSitePage(assetName: assetName, title: title),
      ),
    );
  }

  void _showReviewDialog() {
    final nameController = TextEditingController();
    final reviewController = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _card,
        title: Text('Partage ton expérience', style: TextStyle(color: _accent)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              maxLength: 20,
              decoration: const InputDecoration(labelText: 'Ton prénom'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reviewController,
              maxLength: 200,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Ton témoignage'),
            ),
            const SizedBox(height: 8),
            Text(
              'Ton avis sera visible dans cette session uniquement.',
              style: TextStyle(color: Colors.white.withOpacity(.6), fontSize: 12),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              final name = nameController.text.trim();
              final text = reviewController.text.trim();
              if (name.isEmpty || text.isEmpty) return;
              setState(() => _reviews.insert(0, _Review(name, text)));
              Navigator.pop(dialogContext);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Avis ajouté à la liste affichée.'),
                ),
              );
            },
            child: const Text('Ajouter mon avis'),
          ),
        ],
      ),
    ).then((_) {
      nameController.dispose();
      reviewController.dispose();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildDrawer(),
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverAppBar(
            pinned: true,
            floating: true,
            leading: IconButton(
              tooltip: 'Ouvrir le menu',
              onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              icon: const Icon(Icons.menu_rounded),
            ),
            title: Text(
              'G.A  •  SWEATCOIN',
              style: TextStyle(
                color: _accent,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Ouvrir le site complet',
                onPressed: () => _showSitePage('index.html', 'Site complet'),
                icon: const Icon(Icons.language),
              ),
              IconButton(
                tooltip: widget.holidayMode
                    ? 'Désactiver le thème festif'
                    : 'Activer le thème festif',
                onPressed: widget.onThemeChanged,
                icon: Text(
                  widget.holidayMode ? '☀️' : '🎄',
                  style: const TextStyle(fontSize: 20),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          SliverToBoxAdapter(
            child: Column(
              children: [
                _hero(),
                _about(),
                _howItWorks(),
                _benefits(),
                _goal(),
                _socials(),
                _testimonials(),
                _latestContent(),
                _faq(),
                _contact(),
                _footer(),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _accent,
        foregroundColor: Colors.black,
        onPressed: () => _openUrl(_sweatcoinUrl),
        icon: const Icon(Icons.directions_walk),
        label: const Text('Rejoindre Sweatcoin'),
      ),
    );
  }

  Widget _buildDrawer() {
    final entries = <(String, IconData, int)>[
      ('Accueil', Icons.home_outlined, 0),
      ('À propos', Icons.person_outline, 1),
      ('Comment ça marche', Icons.directions_walk, 2),
      ('Pourquoi me rejoindre', Icons.favorite_border, 3),
      ('Mes réseaux', Icons.share_outlined, 5),
      ('Avis', Icons.star_outline, 6),
      ('FAQ', Icons.help_outline, 7),
      ('Contact', Icons.mail_outline, 9),
    ];
    final sitePages = <(String, IconData, String)>[
      ('Accueil du site', Icons.language, 'index.html'),
      ('À propos', Icons.person_outline, 'about.html'),
      ('Mon contenu', Icons.photo_library_outlined, 'contenu.html'),
      ('Communauté', Icons.chat_bubble_outline, 'chat.html'),
      ('Administration', Icons.admin_panel_settings_outlined, 'admin.html'),
      ('Données visiteurs', Icons.privacy_tip_outlined, 'database.html'),
      ('Modération du chat', Icons.forum_outlined, 'admin-chat.html'),
      ('Page introuvable', Icons.error_outline, '404.html'),
    ];
    return Drawer(
      backgroundColor: _card,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
              child: Row(
                children: [
                  Icon(Icons.directions_walk, color: _accent, size: 32),
                  const SizedBox(width: 12),
                  Text(
                    'GAYA AMROUCHE',
                    style: TextStyle(
                      color: _accent,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),
            Divider(color: _accent.withOpacity(.2)),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 8),
                children: [
                  for (final (label, icon, index) in entries)
                    ListTile(
                      leading: Icon(icon, color: _accent),
                      title: Text(label),
                      onTap: () => _scrollTo(index),
                    ),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                    child: Text(
                      'PAGES DU SITE',
                      style: TextStyle(
                        color: _accent.withOpacity(.8),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                      ),
                    ),
                  ),
                  for (final (label, icon, assetName) in sitePages)
                    ListTile(
                      leading: Icon(icon, color: _accent),
                      title: Text(label),
                      onTap: () {
                        Navigator.of(context).pop();
                        _showSitePage(assetName, label);
                      },
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                '© 2026 Gaya Amrouche',
                style: TextStyle(color: Colors.white.withOpacity(.55)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _hero() {
    return Container(
      key: _sectionKeys[0],
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 46, 24, 56),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            (widget.holidayMode ? _holidayBackground : _darkBackground),
            _card,
          ],
        ),
      ),
      child: _contentWidth(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _pill('●  BIENVENUE DANS MA COMMUNAUTÉ'),
            const SizedBox(height: 24),
            Text.rich(
              TextSpan(
                style: const TextStyle(
                  fontSize: 43,
                  height: 1.06,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -1.4,
                ),
                children: [
                  const TextSpan(text: 'Marche. Gagne.\n'),
                  TextSpan(
                    text: 'Rejoins le mouvement.',
                    style: TextStyle(color: _accent),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Transforme tes pas en récompenses avec Sweatcoin. '
              'Rejoins ma communauté et commence dès aujourd’hui à gagner des SWC !',
              style: TextStyle(
                color: Colors.white.withOpacity(.78),
                fontSize: 16,
                height: 1.65,
              ),
            ),
            const SizedBox(height: 26),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton.icon(
                  onPressed: () => _openUrl(_sweatcoinUrl),
                  icon: const Icon(Icons.directions_walk),
                  label: const Text('Rejoindre Sweatcoin'),
                ),
                OutlinedButton(
                  onPressed: () => _scrollTo(1),
                  child: const Text('En savoir plus'),
                ),
              ],
            ),
            const SizedBox(height: 32),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: const [
                _StatCard(icon: Icons.favorite, value: '100 %', label: 'Gratuit'),
                _StatCard(icon: Icons.phone_iphone, value: 'iOS +', label: 'Android'),
                _StatCard(icon: Icons.directions_walk, value: 'Chaque pas', label: 'compte'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _about() {
    return Container(
      key: _sectionKeys[1],
      width: double.infinity,
      color: _card,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 58),
      child: _contentWidth(
        _responsivePair(
          _portraitCard(),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _pill('MON HISTOIRE'),
              const SizedBox(height: 18),
              _heading('Qui est ', 'Gaya Amrouche ?'),
              const SizedBox(height: 18),
              _mutedText(
                'Salut, moi c’est Gaya ! Passionnée de sport et de marche '
                'quotidienne, j’ai découvert Sweatcoin il y a quelques années. '
                'Depuis, chaque pas compte et chaque balade devient une opportunité.',
              ),
              const SizedBox(height: 14),
              _mutedText(
                'Je partage mes conseils et mon expérience pour motiver ma '
                'communauté à adopter un mode de vie plus actif et sain.',
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _portraitCard() {
    return Container(
      height: 250,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _accent.withOpacity(.35)),
        gradient: LinearGradient(
          colors: [_accent.withOpacity(.22), _elevated],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Center(
        child: Text(
          'G.A',
          style: TextStyle(
            color: _accent,
            fontSize: 66,
            fontWeight: FontWeight.w800,
            fontStyle: FontStyle.italic,
          ),
        ),
      ),
    );
  }

  Widget _howItWorks() {
    const steps = [
      (
        '01',
        Icons.download_rounded,
        'Télécharge l’application',
        'Utilise mon lien de parrainage et télécharge Sweatcoin gratuitement sur iOS ou Android.',
      ),
      (
        '02',
        Icons.directions_walk,
        'Marche au quotidien',
        'L’application compte tes pas. Les taux de conversion et récompenses peuvent varier.',
      ),
      (
        '03',
        Icons.card_giftcard,
        'Découvre les récompenses',
        'Consulte les offres proposées dans Sweatcoin et choisis celles qui te conviennent.',
      ),
    ];
    return Container(
      key: _sectionKeys[2],
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 58),
      child: _contentWidth(
        Column(
          children: [
            _sectionHeading('LE FONCTIONNEMENT', 'Comment ça ', 'marche ?',
                'Trois étapes simples pour commencer.'),
            const SizedBox(height: 26),
            _responsiveCards([
              for (final (number, icon, title, description) in steps)
                _FeatureCard(
                  accent: _accent,
                  number: number,
                  icon: icon,
                  title: title,
                  description: description,
                ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _benefits() {
    const benefits = [
      (
        Icons.savings_outlined,
        'Des pas récompensés',
        'Découvre les récompenses disponibles en marchant avec Sweatcoin.',
      ),
      (
        Icons.groups_outlined,
        'Une communauté active',
        'Partage ta motivation et avance à ton rythme avec d’autres marcheurs.',
      ),
      (
        Icons.emoji_events_outlined,
        'Des offres à découvrir',
        'Explore les offres proposées dans l’application selon ta région.',
      ),
      (
        Icons.trending_up,
        'Tes progrès au quotidien',
        'Suis tes pas et fixe-toi des objectifs personnels réalistes.',
      ),
    ];
    return Container(
      key: _sectionKeys[3],
      width: double.infinity,
      color: widget.holidayMode ? const Color(0xFF0C1730) : const Color(0xFF061209),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 58),
      child: _contentWidth(
        Column(
          children: [
            _sectionHeading('POURQUOI ME REJOINDRE', 'Les avantages de ',
                'ma communauté', 'Bouge à ton rythme et reste motivé.'),
            const SizedBox(height: 26),
            _responsiveCards([
              for (final (icon, title, description) in benefits)
                _FeatureCard(
                  accent: _accent,
                  icon: icon,
                  title: title,
                  description: description,
                ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _goal() {
    return Container(
      key: _sectionKeys[4],
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 58),
      child: _contentWidth(
        Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: Border.all(color: _accent.withOpacity(.35)),
            gradient: LinearGradient(
              colors: [_card, _elevated],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
          child: Column(
            children: [
              _pill('OBJECTIF COMMUNAUTÉ'),
              const SizedBox(height: 16),
              _heading('Ensemble vers ', '1 000 membres'),
              const SizedBox(height: 22),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _goalMetric('1 000', 'objectif'),
                  Container(width: 1, height: 48, color: _accent.withOpacity(.25)),
                  _goalMetric('Et toi ?', 'prochain membre'),
                ],
              ),
              const SizedBox(height: 22),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: LinearProgressIndicator(
                  minHeight: 12,
                  value: 0,
                  backgroundColor: Colors.black.withOpacity(.35),
                  valueColor: AlwaysStoppedAnimation(_accent),
                ),
              ),
              const SizedBox(height: 12),
              _mutedText('Chaque nouveau membre nous rapproche de l’objectif.'),
              const SizedBox(height: 8),
              _mutedText('La progression sera affichée lorsque les statistiques seront connectées.'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _socials() {
    final socials = [
      ('Instagram', '@amrouche_gaya', Icons.camera_alt_outlined, _instagramUrl),
      ('TikTok', '@gayaamrouche23', Icons.music_note, _tiktokUrl),
      ('YouTube', '@GayaAmrouche', Icons.play_circle_outline, _youtubeUrl),
      ('Facebook', 'Gaya Amrouche', Icons.facebook, _facebookUrl),
      ('Sweatcoin', 'Mon lien de parrainage', Icons.directions_walk, _sweatcoinUrl),
    ];
    return Container(
      key: _sectionKeys[5],
      width: double.infinity,
      color: widget.holidayMode ? const Color(0xFF0C1730) : const Color(0xFF061209),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 58),
      child: _contentWidth(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _heading('Retrouve-moi sur ', 'mes réseaux'),
            const SizedBox(height: 8),
            _mutedText('Une communauté bienveillante, où on avance ensemble.'),
            const SizedBox(height: 24),
            _responsiveCards([
              for (final (name, handle, icon, url) in socials)
                InkWell(
                  onTap: () => _openUrl(url),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 82),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: _card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: _accent.withOpacity(.18)),
                    ),
                    child: Row(
                      children: [
                        Icon(icon, color: _accent, size: 28),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                              Text(
                                handle,
                                style: TextStyle(color: Colors.white.withOpacity(.6), fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward, color: _accent),
                      ],
                    ),
                  ),
                ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _testimonials() {
    return Container(
      key: _sectionKeys[6],
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 58),
      child: _contentWidth(
        Column(
          children: [
            _sectionHeading('ILS M’ONT REJOINT', 'Ce que dit la ',
                'communauté', 'Les expériences de la communauté.'),
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: _showReviewDialog,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Laisser un avis'),
              ),
            ),
            const SizedBox(height: 12),
            _responsiveCards([
              for (final review in _reviews)
                _ReviewCard(review: review, accent: _accent, cardColor: _card),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _latestContent() {
    return Container(
      width: double.infinity,
      color: widget.holidayMode ? const Color(0xFF0C1730) : const Color(0xFF061209),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 58),
      child: _contentWidth(
        Column(
          children: [
            _sectionHeading('ACTUALITÉS', 'Mes derniers ', 'contenus',
                'Conseils et idées pour intégrer plus de mouvement à tes journées.'),
            const SizedBox(height: 24),
            _responsiveCards([
              _ContentCard(
                accent: _accent,
                icon: Icons.directions_walk,
                title: 'Chaque pas compte',
                subtitle: 'Conseils marche',
              ),
              _ContentCard(
                accent: _accent,
                icon: Icons.favorite_border,
                title: 'Garder la motivation',
                subtitle: 'Bien-être au quotidien',
              ),
              _ContentCard(
                accent: _accent,
                icon: Icons.phone_iphone,
                title: 'Découvrir Sweatcoin',
                subtitle: 'Guide de démarrage',
              ),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _faq() {
    const questions = [
      (
        'C’est quoi Sweatcoin exactement ?',
        'Sweatcoin est une application qui récompense l’activité de marche avec des '
            'monnaies dans l’application. Les offres et modalités peuvent évoluer.',
      ),
      (
        'Combien puis-je gagner par jour ?',
        'Les gains dépendent des règles de l’application et de ton activité. '
            'Consulte Sweatcoin pour connaître les taux actuels.',
      ),
      (
        'L’application est-elle gratuite ?',
        'Le téléchargement est gratuit. Des fonctionnalités ou offres peuvent '
            'varier selon le pays et la version de l’application.',
      ),
      (
        'Pourquoi utiliser ton lien de parrainage ?',
        'Il permet de rejoindre Sweatcoin via mon lien. Consulte les conditions '
            'de parrainage affichées par l’application.',
      ),
      (
        'Ça fonctionne sur tous les téléphones ?',
        'Sweatcoin est disponible sur iOS et Android compatibles. Vérifie la '
            'disponibilité dans le magasin d’applications de ton appareil.',
      ),
    ];
    return Container(
      key: _sectionKeys[7],
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 58),
      child: _contentWidth(
        Column(
          children: [
            _sectionHeading('QUESTIONS FRÉQUENTES', 'Tout ce que tu dois ',
                'savoir', 'Quelques réponses avant de te lancer.'),
            const SizedBox(height: 20),
            for (final (question, answer) in questions)
              Card(
                color: _card,
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: _accent.withOpacity(.15)),
                ),
                child: ExpansionTile(
                  title: Text(question, style: const TextStyle(fontWeight: FontWeight.w700)),
                  iconColor: _accent,
                  collapsedIconColor: _accent,
                  childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  children: [_mutedText(answer)],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _contact() {
    return Container(
      key: _sectionKeys[9],
      width: double.infinity,
      color: widget.holidayMode ? const Color(0xFF0C1730) : const Color(0xFF061209),
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 58),
      child: _contentWidth(
        Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: _card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _accent.withOpacity(.2)),
          ),
          child: Column(
            children: [
              _heading('Écris-moi ', 'un message'),
              const SizedBox(height: 10),
              _mutedText(
                'Une question ou une collaboration ? Retrouve-moi sur Instagram.',
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: () => _openUrl(_instagramUrl),
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Me contacter sur Instagram'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _footer() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 96),
      decoration: BoxDecoration(
        color: widget.holidayMode ? const Color(0xFF050914) : const Color(0xFF020504),
        border: Border(top: BorderSide(color: _accent.withOpacity(.18))),
      ),
      child: _contentWidth(
        Column(
          children: [
            Text(
              'Gaya Amrouche',
              style: TextStyle(
                color: _accent,
                fontSize: 26,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'SWEATCOIN INFLUENCER',
              style: TextStyle(
                color: Colors.white.withOpacity(.58),
                fontSize: 11,
                letterSpacing: 3,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 20),
            _mutedText('Transforme ta marche quotidienne en une nouvelle habitude.'),
            const SizedBox(height: 18),
            Text(
              '© 2026 Gaya Amrouche · Chaque pas compte',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white.withOpacity(.45), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeading(
    String tag,
    String before,
    String accent,
    String subtitle,
  ) {
    return Column(
      children: [
        _pill(tag),
        const SizedBox(height: 16),
        _heading(before, accent, centered: true),
        const SizedBox(height: 10),
        _mutedText(subtitle, centered: true),
      ],
    );
  }

  Widget _heading(String before, String accent, {bool centered = false}) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: before),
          TextSpan(
            text: accent,
            style: TextStyle(color: _accent),
          ),
        ],
      ),
      textAlign: centered ? TextAlign.center : TextAlign.start,
      style: const TextStyle(
        fontSize: 27,
        height: 1.18,
        fontWeight: FontWeight.w800,
      ),
    );
  }

  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: _accent.withOpacity(.1),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: _accent.withOpacity(.28)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: _accent,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _mutedText(String text, {bool centered = false}) {
    return Text(
      text,
      textAlign: centered ? TextAlign.center : TextAlign.start,
      style: TextStyle(
        color: Colors.white.withOpacity(.68),
        fontSize: 14,
        height: 1.65,
      ),
    );
  }

  Widget _goalMetric(String value, String label) {
    return Column(
      children: [
        Text(value, style: TextStyle(color: _accent, fontSize: 27, fontWeight: FontWeight.w800)),
        Text(label, style: TextStyle(color: Colors.white.withOpacity(.6), fontSize: 12)),
      ],
    );
  }

  Widget _contentWidth(Widget child) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1050),
        child: child,
      ),
    );
  }

  Widget _responsivePair(Widget first, Widget second) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 680) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [first, const SizedBox(height: 28), second],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: first),
            const SizedBox(width: 48),
            Expanded(child: second),
          ],
        );
      },
    );
  }

  Widget _responsiveCards(List<Widget> children) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 3
            : constraints.maxWidth >= 580
                ? 2
                : 1;
        const spacing = 14.0;
        final width = (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final child in children)
              SizedBox(width: width, child: child),
          ],
        );
      },
    );
  }
}

class BundledSitePage extends StatefulWidget {
  const BundledSitePage({
    required this.assetName,
    required this.title,
    super.key,
  });

  final String assetName;
  final String title;

  @override
  State<BundledSitePage> createState() => _BundledSitePageState();
}

class _BundledSitePageState extends State<BundledSitePage> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _showSplash = true;
  bool _isCheckingForUpdate = false;
  bool _isPreparingUpdate = false;
  bool _hasCheckedForUpdate = false;
  bool _canGoBack = false;
  String? _loadError;
  String? _fileSelectionError;
  _AvailableUpdate? _availableUpdate;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _isLoading = true);
          },
          onPageFinished: (_) {
            _updateNavigationState();
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame == true && mounted) {
              setState(() {
                _isLoading = false;
                _showSplash = false;
                _loadError = 'Cette page ne peut pas être chargée.';
              });
            }
          },
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri != null &&
                (uri.scheme == 'http' || uri.scheme == 'https')) {
              _openExternal(uri);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    _initialize();
  }

  Future<void> _initialize() async {
    try {
      await _controller.addJavaScriptChannel(
        'AppActions',
        onMessageReceived: (message) {
          if (message.message == 'shareInvite') _shareInvite();
        },
      );
      await _configureFileSelection();
    } catch (error) {
      _fileSelectionError = error.toString();
    }
    await _loadBundledPage();
    if (_fileSelectionError != null && mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Le choix de fichiers est indisponible : $_fileSelectionError',
            ),
          ),
        );
      });
    }
  }

  Future<void> _configureFileSelection() async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final controller = _controller.platform as AndroidWebViewController;
    await controller.setOnShowFileSelector((params) async {
      try {
        final acceptedTypes = params.acceptTypes
            .expand((type) => type.split(','))
            .map((type) => type.trim())
            .where((type) => type.isNotEmpty)
            .toList();
        final groups = acceptedTypes.isEmpty
            ? <XTypeGroup>[]
            : <XTypeGroup>[
                XTypeGroup(
                  label: 'Fichiers acceptés',
                  mimeTypes: acceptedTypes,
                ),
              ];
        final selected = <XFile>[];
        if (params.mode == FileSelectorMode.openMultiple) {
          selected.addAll(await openFiles(acceptedTypeGroups: groups));
        } else {
          final file = await openFile(acceptedTypeGroups: groups);
          if (file != null) selected.add(file);
        }
        return selected.map((file) => file.path).toList();
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Impossible de choisir ce fichier : $error')),
          );
        }
        return <String>[];
      }
    });
  }

  Future<void> _loadBundledPage() async {
    try {
      await _controller.loadFlutterAsset('assets/site/${widget.assetName}');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _showSplash = false;
        _loadError = 'Erreur de chargement : $error';
      });
    }
  }

  Future<void> _openExternal(Uri uri) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d’ouvrir ce lien.')),
      );
    }
  }

  Future<void> _shareInvite() async {
    try {
      await _updateChannel.invokeMethod<void>('shareInvite');
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(error.message ?? 'Impossible de partager le lien.'),
          ),
        );
      }
    }
  }

  Future<_AvailableUpdate?> _findAvailableUpdate() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 10)
      ..userAgent = 'GayaAmrouche-Android';
    try {
      final request = await client
          .getUrl(Uri.parse(_latestReleaseUrl))
          .timeout(const Duration(seconds: 15));
      request.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      request.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
      final response = await request.close().timeout(const Duration(seconds: 20));
      if (response.statusCode == HttpStatus.notFound) return null;
      if (response.statusCode != HttpStatus.ok) {
        throw HttpException(
          'GitHub a répondu avec le code ${response.statusCode}.',
          uri: Uri.parse(_latestReleaseUrl),
        );
      }

      final release = jsonDecode(
        await response.transform(utf8.decoder).join(),
      );
      if (release is! Map<String, dynamic> ||
          release['draft'] == true ||
          release['prerelease'] == true) {
        throw const FormatException('Réponse de version invalide.');
      }
      final tag = release['tag_name'];
      final assets = release['assets'];
      if (tag is! String || assets is! List) {
        throw const FormatException('La publication ne contient pas de version valide.');
      }
      final asset = assets.whereType<Map<String, dynamic>>().firstWhere(
        (item) => item['name'] == 'gaya-amrouche.apk',
        orElse: () => throw const FormatException(
          'Le fichier de mise à jour est absent de la publication.',
        ),
      );
      final downloadUrl = Uri.tryParse(asset['browser_download_url'] as String? ?? '');
      if (downloadUrl == null ||
          downloadUrl.scheme != 'https' ||
          downloadUrl.host != 'github.com' ||
          !downloadUrl.path.startsWith(
            '/gayaamrouche75-beep/-onelastecho/releases/download/',
          ) ||
          !downloadUrl.path.endsWith('/gaya-amrouche.apk')) {
        throw const FormatException('Le lien de mise à jour n’est pas valide.');
      }

      final installedVersion = (await PackageInfo.fromPlatform()).version;
      if (_compareVersions(tag, installedVersion) <= 0) return null;
      return _AvailableUpdate(version: tag, downloadUrl: downloadUrl);
    } finally {
      client.close(force: true);
    }
  }

  int _compareVersions(String first, String second) {
    final versionPattern = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)(?:\+\d+)?$');
    final firstMatch = versionPattern.firstMatch(first);
    final secondMatch = versionPattern.firstMatch(second);
    if (firstMatch == null || secondMatch == null) {
      throw const FormatException('Format de version non reconnu.');
    }
    for (var index = 1; index <= 3; index++) {
      final difference =
          int.parse(firstMatch.group(index)!) - int.parse(secondMatch.group(index)!);
      if (difference != 0) return difference < 0 ? -1 : 1;
    }
    return 0;
  }

  Future<void> _checkForUpdate({bool manual = false}) async {
    if (_isCheckingForUpdate) return;
    setState(() => _isCheckingForUpdate = true);
    try {
      final update = await _findAvailableUpdate();
      if (!mounted) return;
      setState(() => _availableUpdate = update);
      final message = update == null
          ? 'Aucune mise à jour disponible.'
          : 'La version ${update.version} est disponible.';
      if (manual || update != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            action: update == null
                ? null
                : SnackBarAction(
                    label: 'Installer',
                    onPressed: _installAvailableUpdate,
                  ),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Vérification des mises à jour impossible : $error'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCheckingForUpdate = false);
    }
  }

  Future<void> _installAvailableUpdate() async {
    final update = _availableUpdate;
    if (update == null || _isPreparingUpdate) return;
    setState(() => _isPreparingUpdate = true);
    try {
      final result = await _updateChannel.invokeMethod<String>(
        'installUpdate',
        {
          'url': update.downloadUrl.toString(),
          'version': update.version.replaceFirst(RegExp(r'^[vV]'), ''),
        },
      );
      if (!mounted) return;
      final message = switch (result) {
        'permission_required' =>
          'Autorise les installations depuis Gaya dans les paramètres, puis réessaie.',
        'installer_opened' =>
          'Confirme l’installation dans la fenêtre Android pour terminer la mise à jour.',
        _ => 'Android n’a pas pu ouvrir l’installation.',
      };
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error.message ?? 'Impossible de préparer la mise à jour.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isPreparingUpdate = false);
    }
  }

  Future<void> _updateNavigationState() async {
    final canGoBack = await _controller.canGoBack();
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _showSplash = false;
      _canGoBack = canGoBack;
    });
    if (!_hasCheckedForUpdate &&
        defaultTargetPlatform == TargetPlatform.android) {
      _hasCheckedForUpdate = true;
      _checkForUpdate();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_canGoBack,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _canGoBack) _controller.goBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: Stack(
            children: [
              if (_loadError == null && !_showSplash)
                Semantics(
                  label: widget.title,
                  child: WebViewWidget(controller: _controller),
                )
              else if (_loadError != null)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_loadError!, textAlign: TextAlign.center),
                  ),
                ),
              if (_showSplash && _loadError == null)
                Image.asset(
                  'assets/brand/app-cover.png',
                  fit: BoxFit.cover,
                  width: double.infinity,
                  height: double.infinity,
                  semanticLabel: widget.title,
                ),
              if (_isLoading && !_showSplash)
                const Center(child: CircularProgressIndicator()),
              if (_showSplash && _isLoading && _loadError == null)
                const Positioned(
                  left: 32,
                  right: 32,
                  bottom: 36,
                  child: LinearProgressIndicator(
                    minHeight: 3,
                    color: Color(0xFFB7FF63),
                    backgroundColor: Color(0x55333333),
                  ),
                ),
              if (_loadError != null)
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: FloatingActionButton.small(
                    tooltip: 'Réessayer',
                    onPressed: () {
                      setState(() {
                        _loadError = null;
                        _isLoading = true;
                        _showSplash = true;
                      });
                      _loadBundledPage();
                    },
                    child: const Icon(Icons.refresh),
                  ),
                ),
              if (!_showSplash &&
                  _loadError == null &&
                  defaultTargetPlatform == TargetPlatform.android)
                Positioned(
                  top: 4,
                  left: 4,
                  child: Material(
                    color: const Color(0xCC0D170E),
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Inviter des amis',
                      onPressed: _shareInvite,
                      icon: const Icon(Icons.person_add_alt_1),
                    ),
                  ),
                ),
              if (!_showSplash &&
                  _loadError == null &&
                  defaultTargetPlatform == TargetPlatform.android)
                Positioned(
                  top: 4,
                  right: 4,
                  child: Material(
                    color: const Color(0xCC0D170E),
                    shape: const CircleBorder(),
                    child: IconButton(
                      tooltip: 'Vérifier les mises à jour',
                      onPressed: _isCheckingForUpdate
                          ? null
                          : () => _checkForUpdate(manual: true),
                      icon: _isCheckingForUpdate
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.system_update_alt),
                    ),
                  ),
                ),
              if (_availableUpdate != null &&
                  !_showSplash &&
                  _loadError == null)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Material(
                    color: const Color(0xF20D170E),
                    borderRadius: BorderRadius.circular(18),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.system_update_alt,
                            color: Color(0xFFB7FF63),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Version ${_availableUpdate!.version} disponible',
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                          if (_isPreparingUpdate)
                            const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          else
                            FilledButton(
                              onPressed: _installAvailableUpdate,
                              child: const Text('Mettre à jour'),
                            ),
                          IconButton(
                            tooltip: 'Masquer',
                            onPressed: () =>
                                setState(() => _availableUpdate = null),
                            icon: const Icon(Icons.close, color: Colors.white),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final accent = Theme.of(context).colorScheme.primary;
    return Container(
      constraints: const BoxConstraints(minWidth: 150),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(.32),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withOpacity(.18)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: accent, size: 22),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              Text(label, style: TextStyle(color: Colors.white.withOpacity(.6), fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.accent,
    required this.icon,
    required this.title,
    required this.description,
    this.number,
  });

  final Color accent;
  final IconData icon;
  final String title;
  final String description;
  final String? number;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 190),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface.withOpacity(.78),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withOpacity(.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: accent, size: 32),
              if (number != null)
                Text(
                  number!,
                  style: TextStyle(
                    color: accent.withOpacity(.35),
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            description,
            style: TextStyle(color: Colors.white.withOpacity(.65), height: 1.5, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _Review {
  const _Review(this.name, this.text);

  final String name;
  final String text;
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.review,
    required this.accent,
    required this.cardColor,
  });

  final _Review review;
  final Color accent;
  final Color cardColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: cardColor.withOpacity(.85),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withOpacity(.16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('★★★★★', style: TextStyle(color: accent, letterSpacing: 2)),
          const SizedBox(height: 12),
          Text(
            '“${review.text}”',
            style: TextStyle(color: Colors.white.withOpacity(.72), height: 1.55, fontSize: 14),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: accent,
                foregroundColor: Colors.black,
                child: Text(review.name.characters.first.toUpperCase()),
              ),
              const SizedBox(width: 10),
              Text(review.name, style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ],
      ),
    );
  }
}

class _ContentCard extends StatelessWidget {
  const _ContentCard({
    required this.accent,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final Color accent;
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 165,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withOpacity(.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: accent, size: 30),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(subtitle, style: TextStyle(color: Colors.white.withOpacity(.58), fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }
}
