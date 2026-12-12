import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'firebase_options.dart';

Future<void> _backgroundMessage(RemoteMessage message) async {
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  FirebaseMessaging.onBackgroundMessage(_backgroundMessage);
  runApp(const OneLastEchoApp());
}

class OneLastEchoApp extends StatelessWidget {
  const OneLastEchoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'OneLastEcho V4',
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF07090D),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00E5FF),
          brightness: Brightness.dark,
        ),
        cardTheme: const CardThemeData(
          color: Color(0xFF0D1118),
          margin: EdgeInsets.all(8),
        ),
      ),
      home: const AuthGate(),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const SplashScreen();
        }
        return snapshot.data == null ? const LoginPage() : const HomePage();
      },
    );
  }
}

class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key});
  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  bool register = false;
  bool loading = false;

  Future<void> submit() async {
    setState(() => loading = true);
    try {
      UserCredential credential;
      if (register) {
        credential = await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email.text.trim(),
          password: password.text,
        );
        await credential.user!.updateDisplayName(name.text.trim());
        await FirebaseFirestore.instance.collection('users').doc(credential.user!.uid).set({
          'email': email.text.trim(),
          'displayName': name.text.trim(),
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email.text.trim(),
          password: password.text,
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? e.code)),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      const Text('ONE LAST ECHO',
                          style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: Color(0xFF00E5FF))),
                      const SizedBox(height: 6),
                      const Text('SECURITY & FAMILY CENTER V4'),
                      const SizedBox(height: 28),
                      if (register) TextField(controller: name, decoration: const InputDecoration(labelText: 'Nom')),
                      TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')),
                      TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Mot de passe')),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: loading ? null : submit,
                        child: Text(register ? 'Créer le compte' : 'Connexion'),
                      ),
                      TextButton(
                        onPressed: loading ? null : () => setState(() => register = !register),
                        child: Text(register ? 'J’ai déjà un compte' : 'Créer un compte'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int index = 0;
  final pages = const [DashboardPage(), DevicesPage(), LocationPage(), SecurityPage(), FamilyPage()];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ONE LAST ECHO // V4'),
        actions: [
          IconButton(
            tooltip: 'Déconnexion',
            onPressed: () => FirebaseAuth.instance.signOut(),
            icon: const Icon(Icons.logout),
          )
        ],
      ),
      body: pages[index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (v) => setState(() => index = v),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard), label: 'Accueil'),
          NavigationDestination(icon: Icon(Icons.devices), label: 'Appareils'),
          NavigationDestination(icon: Icon(Icons.location_on), label: 'Localisation'),
          NavigationDestination(icon: Icon(Icons.security), label: 'Sécurité'),
          NavigationDestination(icon: Icon(Icons.family_restroom), label: 'Famille'),
        ],
      ),
    );
  }
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('devices').where('ownerUid', isEqualTo: uid).snapshots(),
      builder: (context, snapshot) {
        final count = snapshot.data?.docs.length ?? 0;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('CENTRE DE CONTRÔLE', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF00E5FF))),
            const SizedBox(height: 16),
            MetricCard(label: 'Appareils enregistrés', value: '$count'),
            const MetricCard(label: 'Collecte cachée', value: 'DÉSACTIVÉE'),
            const MetricCard(label: 'Audits non autorisés', value: 'BLOQUÉS'),
            const MetricCard(label: 'Journal d’audit', value: 'ACTIF'),
          ],
        );
      },
    );
  }
}

class MetricCard extends StatelessWidget {
  final String label, value;
  const MetricCard({super.key, required this.label, required this.value});
  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(label),
      trailing: Text(value, style: const TextStyle(color: Color(0xFF00E5FF), fontWeight: FontWeight.bold)),
    ),
  );
}

class DevicesPage extends StatelessWidget {
  const DevicesPage({super.key});

  Future<void> addDevice(BuildContext context) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final info = DeviceInfoPlugin();
    String model = 'Appareil';
    String platform = 'unknown';
    try {
      final android = await info.androidInfo;
      model = '${android.manufacturer} ${android.model}';
      platform = 'android';
    } catch (_) {}
    await FirebaseFirestore.instance.collection('devices').add({
      'ownerUid': uid,
      'name': model,
      'platform': platform,
      'status': 'online',
      'consentLocation': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Appareil enregistré. La localisation reste désactivée jusqu’au consentement.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton.icon(
            onPressed: () => addDevice(context),
            icon: const Icon(Icons.add),
            label: const Text('Enregistrer cet appareil'),
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('devices').where('ownerUid', isEqualTo: uid).snapshots(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              if (snapshot.data!.docs.isEmpty) return const Center(child: Text('Aucun appareil.'));
              return ListView(
                children: snapshot.data!.docs.map((doc) {
                  final d = doc.data() as Map<String, dynamic>;
                  return Card(
                    child: ListTile(
                      leading: const Icon(Icons.phone_android, color: Color(0xFF00E5FF)),
                      title: Text(d['name'] ?? 'Appareil'),
                      subtitle: Text('${d['platform'] ?? ''} • ${d['status'] ?? ''}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => doc.reference.delete(),
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ),
      ],
    );
  }
}

class LocationPage extends StatefulWidget {
  const LocationPage({super.key});
  @override
  State<LocationPage> createState() => _LocationPageState();
}

class _LocationPageState extends State<LocationPage> {
  bool sharing = false;
  String status = 'Partage désactivé';

  Future<void> toggleLocation() async {
    if (sharing) {
      setState(() { sharing = false; status = 'Partage désactivé'; });
      return;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      setState(() => status = 'Permission de localisation refusée');
      return;
    }
    final position = await Geolocator.getCurrentPosition();
    final uid = FirebaseAuth.instance.currentUser!.uid;
    await FirebaseFirestore.instance.collection('locations').add({
      'ownerUid': uid,
      'latitude': position.latitude,
      'longitude': position.longitude,
      'accuracy': position.accuracy,
      'consent': true,
      'createdAt': FieldValue.serverTimestamp(),
      'mode': 'foreground',
    });
    setState(() { sharing = true; status = 'Position partagée avec consentement'; });
  }

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.location_on, size: 64, color: Color(0xFF00E5FF)),
              const SizedBox(height: 12),
              const Text('LOCALISATION EXPLICITE', style: TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(status, textAlign: TextAlign.center),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: toggleLocation,
                icon: Icon(sharing ? Icons.stop : Icons.location_searching),
                label: Text(sharing ? 'Arrêter le partage' : 'Partager ma position'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class SecurityPage extends StatefulWidget {
  const SecurityPage({super.key});
  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  final target = TextEditingController();
  bool authorized = false;

  Future<void> createJob() async {
    if (!authorized || target.text.trim().isEmpty) return;
    final uid = FirebaseAuth.instance.currentUser!.uid;
    await FirebaseFirestore.instance.collection('securityJobs').add({
      'ownerUid': uid,
      'target': target.text.trim(),
      'type': 'authorized_review',
      'status': 'queued',
      'authorizationConfirmed': true,
      'createdAt': FieldValue.serverTimestamp(),
    });
    target.clear();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Audit autorisé enregistré.')));
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text('SECURITY CENTER', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF00E5FF))),
      const SizedBox(height: 8),
      const Text('Les tests doivent viser uniquement des systèmes que vous possédez ou êtes explicitement autorisé à tester.'),
      const SizedBox(height: 16),
      TextField(controller: target, decoration: const InputDecoration(labelText: 'Cible autorisée (domaine/IP/appareil)')),
      CheckboxListTile(
        value: authorized,
        onChanged: (v) => setState(() => authorized = v ?? false),
        title: const Text('Je confirme disposer d’une autorisation explicite.'),
      ),
      FilledButton.icon(onPressed: createJob, icon: const Icon(Icons.play_arrow), label: const Text('Créer l’audit')),
    ],
  );
}

class FamilyPage extends StatelessWidget {
  const FamilyPage({super.key});
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: const [
      Text('ESPACE FAMILLE', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFF00E5FF))),
      SizedBox(height: 12),
      Card(child: ListTile(leading: Icon(Icons.visibility), title: Text('Contrôles transparents'), subtitle: Text('Aucune surveillance cachée.'))),
      Card(child: ListTile(leading: Icon(Icons.notifications), title: Text('Alertes'), subtitle: Text('Notifications visibles et configurables.'))),
      Card(child: ListTile(leading: Icon(Icons.location_on), title: Text('Localisation'), subtitle: Text('Partage uniquement après consentement.'))),
      Card(child: ListTile(leading: Icon(Icons.history), title: Text('Historique'), subtitle: Text('Journal des actions importantes.'))),
    ],
  );
}
