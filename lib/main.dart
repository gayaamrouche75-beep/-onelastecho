import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'ads.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'agent.dart';
import 'social.dart';

const appVersion = '6.5.0';
const _baseUrl = 'https://studio-5553771360-90dbe.web.app/';
const _siteHost = 'studio-5553771360-90dbe.web.app';
const _sweatcoinUrl = 'https://swcapp.com/i/gayaamrouche76006351605';
const _background = Color(0xFF030806);
const _surface = Color(0xFF07110C);
const _accent = Color(0xFFB7FF63);
const _pullRefreshJs = r'''
(function () {
  if (window.__ptr) return;
  window.__ptr = true;
  var p = location.pathname;
  if (p.indexOf('chat') >= 0 || p.indexOf('admin') >= 0) return;
  var startY = 0, pulling = false, dist = 0;
  var bar = document.createElement('div');
  bar.style.cssText = 'position:fixed;top:0;left:0;right:0;height:3px;background:#b7ff63;transform:scaleX(0);transform-origin:left;z-index:2147483647;pointer-events:none';
  document.documentElement.appendChild(bar);
  function inScroller(el) {
    while (el && el !== document.body && el !== document.documentElement) {
      var s = getComputedStyle(el);
      if ((s.overflowY === 'auto' || s.overflowY === 'scroll') && el.scrollHeight > el.clientHeight) return true;
      el = el.parentElement;
    }
    return false;
  }
  window.addEventListener('touchstart', function (e) {
    var top = (window.scrollY || document.documentElement.scrollTop || 0) <= 0;
    if (top && e.touches.length === 1 && !inScroller(e.target)) {
      startY = e.touches[0].clientY; pulling = true; dist = 0;
    } else { pulling = false; }
  }, { passive: true });
  window.addEventListener('touchmove', function (e) {
    if (!pulling) return;
    dist = e.touches[0].clientY - startY;
    if (dist < 0) { pulling = false; bar.style.transform = 'scaleX(0)'; return; }
    bar.style.transform = 'scaleX(' + Math.min(dist / 150, 1) + ')';
  }, { passive: true });
  window.addEventListener('touchend', function () {
    if (pulling && dist > 150 && window.PullRefresh) window.PullRefresh.postMessage('r');
    bar.style.transform = 'scaleX(0)';
    pulling = false;
  }, { passive: true });
})();
''';
const _ringGradient = SweepGradient(
  colors: [_accent, Color(0xFF5BE3C8), Color(0xFFFFD45D), _accent],
);

void main() {
  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    FlutterError.onError = (details) => FlutterError.presentError(details);
    // Au lieu d'un écran gris, on affiche l'erreur : utile pour diagnostiquer.
    ErrorWidget.builder = (details) => Material(
          color: _background,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: SingleChildScrollView(
                child: Text(
                  'Un problème est survenu :\n${details.exceptionAsString()}',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
          ),
        );
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: _background,
      systemNavigationBarIconBrightness: Brightness.light,
    ));
    runApp(const GayaApp());
  }, (error, stack) => debugPrint('Erreur non gérée : $error'));
}

/// Transition « glissement depuis la droite » (écrite à la main : ne dépend
/// d'aucune classe Cupertino, qui a changé de bibliothèque selon les versions).
class _SlideTransitionsBuilder extends PageTransitionsBuilder {
  const _SlideTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return SlideTransition(
      position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
          .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    );
  }
}

class GayaApp extends StatelessWidget {
  const GayaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'G.A Community',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _accent,
          brightness: Brightness.dark,
        ),
        pageTransitionsTheme: PageTransitionsTheme(
          builders: {
            TargetPlatform.android: _SlideTransitionsBuilder(),
            TargetPlatform.iOS: _SlideTransitionsBuilder(),
          },
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: _surface,
          indicatorColor: _accent.withValues(alpha: 0.2),
        ),
      ),
      home: const SocialHome(),
    );
  }
}

class _Tab {
  const _Tab(this.label, this.page, this.icon, this.selectedIcon);
  final String label;
  final String page;
  final IconData icon;
  final IconData selectedIcon;
}

const _tabs = [
  _Tab('Accueil', 'index.html', Icons.home_outlined, Icons.home_rounded),
  _Tab('Contenus', 'contenu.html', Icons.play_circle_outline_rounded,
      Icons.play_circle_rounded),
  // page vide = écran natif de la communauté (voir social.dart)
  _Tab('Communauté', '', Icons.groups_outlined, Icons.groups_rounded),
  _Tab('Chat', 'chat.html', Icons.chat_bubble_outline_rounded,
      Icons.chat_bubble_rounded),
];

class SitePage extends StatefulWidget {
  const SitePage({super.key});

  @override
  State<SitePage> createState() => _SitePageState();
}

class _SitePageState extends State<SitePage> {
  late final WebViewController _controller;
  final _rewarded = RewardedAdManager();
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  bool _loading = true;
  bool _failed = false;
  bool _offline = false;
  bool _fullscreen = false;
  bool _privacyOptions = false;
  int _tab = 0;
  int _textZoom = 100;
  String _currentUrl = _baseUrl;
  List<Map<String, String>> _favorites = [];

  AndroidWebViewController? get _android {
    final p = _controller.platform;
    return p is AndroidWebViewController ? p : null;
  }

  @override
  void initState() {
    super.initState();
    _controller = WebViewController(onPermissionRequest: _onWebPermission)
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(_background)
      ..addJavaScriptChannel('PullRefresh', onMessageReceived: (_) => _controller.reload())
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) => setState(() {
            _loading = true;
            _failed = false;
          }),
          onPageFinished: (_) {
            setState(() => _loading = false);
            _controller.runJavaScript(_pullRefreshJs);
          },
          onUrlChange: (change) {
            if (change.url != null && mounted) {
              setState(() => _currentUrl = change.url!);
            }
            _syncTab(change.url);
          },
          onWebResourceError: (error) {
            if (error.isForMainFrame ?? true) {
              setState(() {
                _failed = true;
                _loading = false;
              });
            }
          },
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            final isSite = uri != null &&
                uri.host == _siteHost &&
                !uri.path.endsWith('.apk');
            if (isSite || request.url.startsWith('about:')) {
              return NavigationDecision.navigate;
            }
            if (uri != null) {
              launchUrl(uri, mode: LaunchMode.externalApplication);
            }
            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(Uri.parse(_baseUrl));

    final android = _android;
    if (android != null) {
      android.setGeolocationPermissionsPromptCallbacks(
        onShowPrompt: (request) async {
          final status = await Permission.locationWhenInUse.request();
          return GeolocationPermissionsResponse(
            allow: status.isGranted,
            retain: status.isGranted,
          );
        },
      );
      android.setOnShowFileSelector((params) async {
        final multiple = params.mode == FileSelectorMode.openMultiple;
        final result = await FilePicker.platform.pickFiles(
          allowMultiple: multiple,
          type: FileType.any,
        );
        if (result == null) return <String>[];
        return result.paths
            .whereType<String>()
            .map((p) => Uri.file(p).toString())
            .toList();
      });
    }

    // Après le premier affichage : une erreur ici ne peut plus empêcher l'ouverture.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadPrefs();
      ActivityTracker.instance.startIfEnabled();
      Future<void>.delayed(const Duration(seconds: 2), _initAds);
    });
    try {
      Connectivity().checkConnectivity().then((results) {
        if (mounted) {
          setState(() => _offline = results.contains(ConnectivityResult.none));
        }
      });
      _connSub = Connectivity().onConnectivityChanged.listen((results) {
      final online = !results.contains(ConnectivityResult.none);
      if (!mounted) return;
      setState(() => _offline = !online);
      if (online && _failed) {
        setState(() => _failed = false);
        _controller.loadRequest(Uri.parse(_baseUrl));
      }
      });
    } catch (e) {
      debugPrint('Connectivité indisponible : $e');
    }
  }

  @override
  void dispose() {
    _connSub?.cancel();
    _rewarded.dispose();
    super.dispose();
  }

  Future<void> _initAds() async {
    try {
      await ConsentManager.gatherAndInit();
      final required = await ConsentManager.privacyOptionsRequired();
      if (mounted) setState(() => _privacyOptions = required);
      await _rewarded.load();
    } catch (e) {
      debugPrint('Pubs indisponibles : $e');
    }
  }

  Future<void> _loadPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final zoom = prefs.getInt('textZoom') ?? 100;
      final full = prefs.getBool('fullscreen') ?? false;
      final favRaw = prefs.getString('favorites');
      if (favRaw != null) {
        _favorites = (jsonDecode(favRaw) as List)
            .map((e) => Map<String, String>.from(e as Map))
            .toList();
      }
      if (!mounted) return;
      _applyTextZoom(zoom, save: false);
      _setFullscreen(full, save: false);
    } catch (e) {
      debugPrint('Préférences indisponibles : $e');
    }
  }

  Future<void> _savePref(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value is int) await prefs.setInt(key, value);
    if (value is bool) await prefs.setBool(key, value);
  }

  void _applyTextZoom(int percent, {bool save = true}) {
    setState(() => _textZoom = percent);
    _android?.setTextZoom(percent);
    if (save) _savePref('textZoom', percent);
  }

  void _setFullscreen(bool value, {bool save = true}) {
    setState(() => _fullscreen = value);
    SystemChrome.setEnabledSystemUIMode(
      value ? SystemUiMode.immersiveSticky : SystemUiMode.edgeToEdge,
    );
    if (save) _savePref('fullscreen', value);
  }

  /// Caméra / micro demandés par une page : permission Android puis accord.
  Future<void> _onWebPermission(WebViewPermissionRequest request) async {
    final needed = <Permission>[];
    for (final type in request.types) {
      if (type == WebViewPermissionResourceType.camera) {
        needed.add(Permission.camera);
      } else if (type == WebViewPermissionResourceType.microphone) {
        needed.add(Permission.microphone);
      }
    }
    final results = await needed.request();
    if (results.values.every((s) => s.isGranted)) {
      await request.grant();
    } else {
      await request.deny();
    }
  }

  void _syncTab(String? url) {
    if (url == null) return;
    final path = Uri.tryParse(url)?.path ?? '';
    int? index;
    if (path.isEmpty || path == '/' || path.endsWith('index.html')) {
      index = 0;
    } else if (path.endsWith('contenu.html')) {
      index = 1;
    } else if (path.endsWith('chat.html')) {
      index = 3;
    }
    if (index != null && index != _tab && mounted) {
      setState(() => _tab = index!);
    }
  }

  void _open(String page) =>
      _controller.loadRequest(Uri.parse('$_baseUrl$page'));

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _saveFavorites() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('favorites', jsonEncode(_favorites));
    } catch (e) {
      debugPrint('Favoris non enregistrés : $e');
    }
  }

  bool get _isFavorite => _favorites.any((f) => f['url'] == _currentUrl);

  Future<void> _toggleFavorite() async {
    final url = _currentUrl;
    final index = _favorites.indexWhere((f) => f['url'] == url);
    if (index >= 0) {
      setState(() => _favorites.removeAt(index));
      _snack('Retiré des enregistrés');
    } else {
      final title = (await _controller.getTitle()) ?? url;
      setState(() => _favorites.add({'title': title, 'url': url}));
      _snack('Page enregistrée 🔖');
    }
    _saveFavorites();
  }

  void _showFavorites() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _surface,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (ctx, setLocal) => SafeArea(
          child: _favorites.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('Rien d\'enregistré pour le moment.\nOuvre une page puis touche ♡ en haut.',
                      textAlign: TextAlign.center),
                )
              : ListView(
                  shrinkWrap: true,
                  children: [
                    for (final f in List<Map<String, String>>.of(_favorites))
                      ListTile(
                        leading: const Icon(Icons.star_rounded, color: _accent),
                        title: Text(f['title'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(f['url'] ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
                        onTap: () {
                          Navigator.pop(sheetContext);
                          _controller.loadRequest(Uri.parse(f['url'] ?? _baseUrl));
                        },
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () {
                            setState(() => _favorites.remove(f));
                            setLocal(() {});
                            _saveFavorites();
                          },
                        ),
                      ),
                  ],
                ),
        ),
      ),
    );
  }

  void _goTab(int i) {
    if (_tabs[i].page.isEmpty) {
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => const SocialHome()));
      return;
    }
    setState(() => _tab = i);
    _open(_tabs[i].page);
  }

  Future<void> _searchDialog() async {
    final controller = TextEditingController();
    final query = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rechercher sur le site'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: (v) => Navigator.pop(ctx, v),
          decoration: const InputDecoration(
            hintText: 'Mot-clé…',
            prefixIcon: Icon(Icons.search_rounded),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text),
              child: const Text('Chercher')),
        ],
      ),
    );
    final q = query?.trim() ?? '';
    if (q.isEmpty) return;
    final url = 'https://www.google.com/search?q=' +
        Uri.encodeQueryComponent('site:$_siteHost $q');
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  Widget _profileHeader(BuildContext sheetContext) {
    Widget bubble(IconData icon, String label, VoidCallback onTap) {
      return InkWell(
        borderRadius: BorderRadius.circular(40),
        onTap: () {
          Navigator.pop(sheetContext);
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, gradient: _ringGradient),
                child: CircleAvatar(
                  radius: 26,
                  backgroundColor: _surface,
                  child: Icon(icon, color: _accent),
                ),
              ),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(fontSize: 11)),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                    shape: BoxShape.circle, gradient: _ringGradient),
                child: const CircleAvatar(
                  radius: 34,
                  backgroundColor: _surface,
                  child: Text('G',
                      style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w800,
                          color: _accent)),
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Gaya Amrouche',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.w700)),
                    SizedBox(height: 2),
                    Text('Influenceuse Sweatcoin',
                        style: TextStyle(color: Colors.white70)),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.tonal(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    launchUrl(Uri.parse(_sweatcoinUrl),
                        mode: LaunchMode.externalApplication);
                  },
                  child: const Text('Rejoindre'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonal(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    Share.share(
                        'Rejoins la communauté de Gaya Amrouche sur Sweatcoin : $_baseUrl');
                  },
                  child: const Text('Partager'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            bubble(Icons.play_circle_rounded, 'Contenus', () => _goTab(1)),
            bubble(Icons.groups_rounded, 'Communauté', () => _goTab(2)),
            bubble(Icons.chat_bubble_rounded, 'Chat', () => _goTab(3)),
            bubble(Icons.person_rounded, 'Profil', () => _open('about.html')),
          ],
        ),
        const Divider(height: 24),
      ],
    );
  }

  Future<void> _handleBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
    } else {
      await SystemNavigator.pop();
    }
  }

  Future<void> _textSizeDialog() async {
    var value = _textZoom.toDouble();
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Taille du texte'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${value.round()} %'),
              Slider(
                min: 80,
                max: 160,
                divisions: 8,
                value: value,
                onChanged: (v) => setLocal(() => value = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => setLocal(() => value = 100),
              child: const Text('Réinitialiser'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      ),
    );
    _applyTextZoom(value.round());
  }

  void _showMore() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _surface,
      showDragHandle: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        Widget item(IconData icon, String label, VoidCallback onTap,
            {String? subtitle}) {
          return ListTile(
            leading: Icon(icon, color: _accent),
            title: Text(label),
            subtitle: subtitle == null ? null : Text(subtitle),
            onTap: () {
              Navigator.pop(sheetContext);
              onTap();
            },
          );
        }

        Widget section(String title) => Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(title.toUpperCase(),
                    style: const TextStyle(
                        color: _accent, fontSize: 12, letterSpacing: 1.2)),
              ),
            );

        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _profileHeader(sheetContext),
                section('Page'),
                item(Icons.refresh_rounded, 'Actualiser la page',
                    () => _controller.reload()),
                item(Icons.vertical_align_top_rounded, 'Aller en haut',
                    () => _controller.scrollTo(0, 0)),
                item(
                    _isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                    _isFavorite ? 'Retirer des enregistrés' : 'Enregistrer la page',
                    _toggleFavorite),
                item(Icons.bookmarks_rounded, 'Enregistrés', _showFavorites,
                    subtitle: '${_favorites.length} page(s)'),
                item(Icons.link_rounded, 'Copier le lien', () async {
                  final url = await _controller.currentUrl() ?? _baseUrl;
                  await Clipboard.setData(ClipboardData(text: url));
                  _snack('Lien copié');
                }),
                item(Icons.share_rounded, 'Partager le site', () {
                  Share.share(
                      'Rejoins la communauté de Gaya Amrouche sur Sweatcoin : $_baseUrl');
                }),
                item(Icons.open_in_browser_rounded, 'Ouvrir dans le navigateur',
                    () async {
                  final url = await _controller.currentUrl() ?? _baseUrl;
                  launchUrl(Uri.parse(url),
                      mode: LaunchMode.externalApplication);
                }),
                section('Communauté'),
                item(Icons.directions_walk_rounded, 'Rejoindre Sweatcoin',
                    () => launchUrl(Uri.parse(_sweatcoinUrl),
                        mode: LaunchMode.externalApplication)),
                item(Icons.card_giftcard_rounded, 'Soutenir avec une pub', () {
                  final shown = _rewarded.show(
                    onReward: () => _snack('Merci pour ton soutien 💚'),
                  );
                  if (!shown) {
                    _snack('La pub n\'est pas encore prête, réessaie dans un instant.');
                  }
                }, subtitle: 'Une courte vidéo pour soutenir Gaya'),
                section('Administration'),
                item(Icons.smart_toy_rounded, 'Agent IA (admin)', () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const AgentPage()),
                  );
                }, subtitle: 'Réservé à l\'administrateur'),
                section('Affichage'),
                item(Icons.text_fields_rounded, 'Taille du texte',
                    _textSizeDialog,
                    subtitle: '$_textZoom %'),
                item(
                    _fullscreen
                        ? Icons.fullscreen_exit_rounded
                        : Icons.fullscreen_rounded,
                    _fullscreen ? 'Quitter le plein écran' : 'Plein écran',
                    () => _setFullscreen(!_fullscreen)),
                section('Informations'),
                item(Icons.privacy_tip_rounded, 'Confidentialité',
                    () => _open('privacy.html')),
                item(Icons.description_rounded, 'Conditions générales',
                    () => _open('terms.html')),
                if (_privacyOptions)
                  item(Icons.ads_click_rounded, 'Choix de confidentialité (pubs)',
                      ConsentManager.showPrivacyOptions),
                item(Icons.admin_panel_settings_rounded, 'Espace Admin',
                    () => _open('admin.html')),
                section('Application'),
                item(Icons.cleaning_services_rounded, 'Vider le cache',
                    () async {
                  await _controller.clearCache();
                  await _controller.clearLocalStorage();
                  _controller.reload();
                  _snack('Cache vidé');
                }),
                item(Icons.settings_rounded, 'Permissions de l\'application',
                    () => openAppSettings()),
                item(Icons.info_outline_rounded, 'À propos', () {
                  showAboutDialog(
                    context: context,
                    applicationName: 'G.A Community',
                    applicationVersion: appVersion,
                    applicationLegalese: '© 2026 Gaya Amrouche',
                    children: const [
                      SizedBox(height: 12),
                      Text('Application officielle de la communauté Sweatcoin de Gaya Amrouche.'),
                    ],
                  );
                }, subtitle: 'Version $appVersion'),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        appBar: _fullscreen
            ? null
            : AppBar(
                toolbarHeight: 48,
                backgroundColor: _background,
                elevation: 0,
                scrolledUnderElevation: 0,
                titleSpacing: 16,
                title: ShaderMask(
                  shaderCallback: (rect) => const LinearGradient(
                    colors: [_accent, Color(0xFF5BE3C8)],
                  ).createShader(rect),
                  child: const Text(
                    'G.A Community',
                    maxLines: 1,
                    overflow: TextOverflow.fade,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      fontStyle: FontStyle.italic,
                      color: Colors.white,
                    ),
                  ),
                ).animate(onPlay: (c) => c.repeat()).shimmer(
                      duration: 2600.ms,
                      color: Colors.white.withValues(alpha: 0.5),
                      delay: 900.ms,
                    ),
                actions: [
                  IconButton(
                    tooltip: 'Rechercher',
                    icon: const Icon(Icons.search_rounded),
                    onPressed: _searchDialog,
                  ),
                  IconButton(
                    tooltip: _isFavorite
                        ? 'Retirer des enregistrés'
                        : 'Enregistrer la page',
                    icon: Icon(
                      _isFavorite
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: _isFavorite ? Colors.redAccent : null,
                    ),
                    onPressed: _toggleFavorite,
                  ),
                  IconButton(
                    tooltip: 'Messages',
                    icon: const Icon(Icons.send_outlined),
                    onPressed: () => _goTab(3),
                  ),
                ],
              ),
        body: SafeArea(
          top: _fullscreen,
          bottom: false,
          child: Stack(
            children: [
              if (!_failed) WebViewWidget(controller: _controller),
              if (_failed)
                Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.wifi_off_rounded,
                            size: 56, color: _accent),
                        const SizedBox(height: 16),
                        Text(
                          _offline
                              ? 'Tu es hors ligne.\nLa page se rechargera dès le retour de la connexion.'
                              : 'Impossible de charger le site.\nVérifie ta connexion.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: () {
                            setState(() => _failed = false);
                            _controller.loadRequest(Uri.parse(_baseUrl));
                          },
                          child: const Text('Réessayer'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (_loading)
                const Align(
                  alignment: Alignment.topCenter,
                  child: LinearProgressIndicator(
                    minHeight: 3,
                    color: _accent,
                    backgroundColor: Colors.transparent,
                  ),
                ),
              if (_offline && !_failed)
                Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: double.infinity,
                    color: Colors.orange.shade800,
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: const Text('Hors ligne',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12)),
                  ),
                ),
              if (_fullscreen)
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton.filledTonal(
                    onPressed: () => _setFullscreen(false),
                    icon: const Icon(Icons.fullscreen_exit_rounded),
                    tooltip: 'Quitter le plein écran',
                  ),
                ),
            ],
          ),
        ),
        bottomNavigationBar: _fullscreen
            ? null
            : NavigationBar(
                height: 58,
                labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
                selectedIndex: _tab,
                onDestinationSelected: (i) {
                  HapticFeedback.selectionClick();
                  if (i == _tabs.length) {
                    _showMore();
                    return;
                  }
                  if (i == _tab) {
                    // Comme Instagram : retoucher l'onglet actif remonte en haut.
                    _controller.scrollTo(0, 0);
                    return;
                  }
                  _goTab(i);
                },
                destinations: [
                  for (final t in _tabs)
                    NavigationDestination(
                      icon: Icon(t.icon),
                      selectedIcon: Icon(t.selectedIcon),
                      label: t.label,
                    ),
                  const NavigationDestination(
                    icon: Icon(Icons.menu_rounded),
                    label: 'Plus',
                  ),
                ],
              ),
      ),
    );
  }
}
