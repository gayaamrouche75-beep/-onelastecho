import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

const _baseUrl = 'https://studio-5553771360-90dbe.web.app/';
const _siteHost = 'studio-5553771360-90dbe.web.app';
const _sweatcoinUrl = 'https://swcapp.com/i/gayaamrouche76006351605';
const _background = Color(0xFF030806);
const _accent = Color(0xFFB7FF63);

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: _background,
    systemNavigationBarIconBrightness: Brightness.light,
  ));
  runApp(const GayaApp());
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
          backgroundColor: const Color(0xFF07110C),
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
  bool _loading = true;
  bool _failed = false;
  int _tab = 0;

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
          onUrlChange: (change) => _syncTab(change.url),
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

    final platform = _controller.platform;
    if (platform is AndroidWebViewController) {
      // Localisation demandée par le site.
      platform.setGeolocationPermissionsPromptCallbacks(
        onShowPrompt: (request) async {
          final status = await Permission.locationWhenInUse.request();
          return GeolocationPermissionsResponse(
            allow: status.isGranted,
            retain: status.isGranted,
          );
        },
      );
      // Envoi de fichiers / photos depuis les pages (chat, etc.).
      platform.setOnShowFileSelector((params) async {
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

  Future<void> _handleBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
    } else {
      await SystemNavigator.pop();
    }
  }

  void _showMore() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF07110C),
      showDragHandle: true,
      builder: (sheetContext) {
        Widget item(IconData icon, String label, VoidCallback onTap) {
          return ListTile(
            leading: Icon(icon, color: _accent),
            title: Text(label),
            onTap: () {
              Navigator.pop(sheetContext);
              onTap();
            },
          );
        }

        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                item(Icons.refresh_rounded, 'Actualiser la page',
                    () => _controller.reload()),
                item(Icons.directions_walk_rounded, 'Rejoindre Sweatcoin',
                    () => launchUrl(Uri.parse(_sweatcoinUrl),
                        mode: LaunchMode.externalApplication)),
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
                item(Icons.privacy_tip_rounded, 'Confidentialité',
                    () => _open('privacy.html')),
                item(Icons.description_rounded, 'Conditions générales',
                    () => _open('terms.html')),
                item(Icons.admin_panel_settings_rounded, 'Espace Admin',
                    () => _open('admin.html')),
                item(Icons.cleaning_services_rounded, 'Vider le cache',
                    () async {
                  await _controller.clearCache();
                  await _controller.clearLocalStorage();
                  _controller.reload();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Cache vidé')),
                    );
                  }
                }),
                item(Icons.settings_rounded, 'Permissions de l\'application',
                    () => openAppSettings()),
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
                        const Text(
                          'Impossible de charger le site.\nVérifie ta connexion.',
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
            ],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (i) {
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
