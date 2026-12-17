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
import 'agent.dart';

const appVersion = '1.8.0';
const _baseUrl = 'https://studio-5553771360-90dbe.web.app/';
const _siteHost = 'studio-5553771360-90dbe.web.app';
const _sweatcoinUrl = 'https://swcapp.com/i/gayaamrouche76006351605';
const _background = Color(0xFF030806);
const _surface = Color(0xFF07110C);
const _accent = Color(0xFFB7FF63);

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

class GayaApp extends StatelessWidget {
  const GayaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Gaya Amrouche — Sweatcoin',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _background,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _accent,
          brightness: Brightness.dark,
        ),
        navigationBarTheme: NavigationBarThemeData(
          backgroundColor: _surface,
          indicatorColor: _accent.withValues(alpha: 0.2),
        ),
      ),
      home: const SitePage(),
    );
  }
}

class _Tab {
  const _Tab(this.label, this.page, this.icon);
  final String label;
  final String page;
  final IconData icon;
}

const _tabs = [
  _Tab('Accueil', 'index.html', Icons.home_rounded),
  _Tab('À propos', 'about.html', Icons.person_rounded),
  _Tab('Contenus', 'contenu.html', Icons.play_circle_rounded),
  _Tab('Chat', 'chat.html', Icons.chat_bubble_rounded),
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
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) => setState(() {
            _loading = true;
            _failed = false;
          }),
          onPageFinished: (_) => setState(() => _loading = false),
          onUrlChange: (change) {
            if (change.url != null) _currentUrl = change.url!;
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
    } else if (path.endsWith('about.html')) {
      index = 1;
    } else if (path.endsWith('contenu.html')) {
      index = 2;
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
      _snack('Retiré des favoris');
    } else {
      final title = (await _controller.getTitle()) ?? url;
      setState(() => _favorites.add({'title': title, 'url': url}));
      _snack('Ajouté aux favoris ⭐');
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
                  child: Text('Aucun favori pour le moment.\nOuvre une page puis « Ajouter aux favoris ».',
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
                section('Page'),
                item(Icons.refresh_rounded, 'Actualiser la page',
                    () => _controller.reload()),
                item(Icons.vertical_align_top_rounded, 'Aller en haut',
                    () => _controller.scrollTo(0, 0)),
                item(
                    _isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                    _isFavorite ? 'Retirer des favoris' : 'Ajouter aux favoris',
                    _toggleFavorite),
                item(Icons.bookmarks_rounded, 'Mes favoris', _showFavorites,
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
                    applicationName: 'Gaya Amrouche',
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
        body: SafeArea(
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
                selectedIndex: _tab,
                onDestinationSelected: (i) {
                  HapticFeedback.selectionClick();
                  if (i == _tabs.length) {
                    _showMore();
                    return;
                  }
                  setState(() => _tab = i);
                  _open(_tabs[i].page);
                },
                destinations: [
                  for (final t in _tabs)
                    NavigationDestination(icon: Icon(t.icon), label: t.label),
                  const NavigationDestination(
                      icon: Icon(Icons.more_horiz_rounded), label: 'Plus'),
                ],
              ),
      ),
    );
  }
}
