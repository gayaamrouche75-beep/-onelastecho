import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'effects.dart';
import 'mascot.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:pedometer/pedometer.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

// ---------------------------------------------------------------------------
// Réglages à vérifier
// ---------------------------------------------------------------------------
const _apiKey = 'AIzaSyDrSOWnOObleIqVauzBuzE5s6CmM38BArE'; // clé Firebase (publique)
const _projectId = 'studio-5553771360-90dbe';

// Cloudinary (stockage des photos). Ton site l'utilise déjà dans chat.html :
// cherche "CLOUDINARY" dans ce fichier pour retrouver ces deux valeurs.
const _cloudName = 'mbwc5tzw';
const _uploadPreset = 'x22bx_preset';

const _docsRoot = 'projects/$_projectId/databases/(default)/documents';
const _fsBase = 'https://firestore.googleapis.com/v1/$_docsRoot';
const _accent = Color(0xFFB7FF63);
const _surface = Color(0xFF07110C);
const kReactions = <String, String>{
  'heart': '❤️',
  'like': '👍',
  'haha': '😂',
  'wow': '😮',
  'sad': '😢',
  'clap': '👏',
};
const _ring = SweepGradient(
  colors: [_accent, Color(0xFF5BE3C8), Color(0xFFFFD45D), _accent],
);

class SocialException implements Exception {
  SocialException(this.message);
  final String message;
  @override
  String toString() => message;
}

// ---------------------------------------------------------------------------
// Conversion JSON <-> format Firestore REST
// ---------------------------------------------------------------------------
dynamic _enc(dynamic v) {
  if (v == null) return {'nullValue': null};
  if (v is bool) return {'booleanValue': v};
  if (v is int) return {'integerValue': v.toString()};
  if (v is double) return {'doubleValue': v};
  if (v is String) {
    if (v == '__now__') {
      return {'timestampValue': DateTime.now().toUtc().toIso8601String()};
    }
    return {'stringValue': v};
  }
  return {'stringValue': v.toString()};
}

Map<String, dynamic> _encFields(Map<String, dynamic> data) =>
    data.map((k, v) => MapEntry(k, _enc(v)));

dynamic _dec(Map v) {
  if (v.containsKey('stringValue')) return v['stringValue'];
  if (v.containsKey('integerValue')) return int.tryParse('${v['integerValue']}');
  if (v.containsKey('doubleValue')) return v['doubleValue'];
  if (v.containsKey('booleanValue')) return v['booleanValue'];
  if (v.containsKey('timestampValue')) return v['timestampValue'];
  return null;
}

Map<String, dynamic> _decFields(Map? f) =>
    (f ?? {}).map((k, e) => MapEntry(k.toString(), _dec(e as Map)));

String _idOf(Map d) => (d['name'] as String).split('/').last;

String? _errMessage(dynamic d) {
  if (d is Map) {
    final e = d['error'];
    if (e is Map) return e['message']?.toString();
  }
  return null;
}

String _ago(DateTime? t) {
  if (t == null) return '';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'À l\'instant';
  if (d.inMinutes < 60) return 'Il y a ${d.inMinutes} min';
  if (d.inHours < 24) return 'Il y a ${d.inHours} h';
  if (d.inDays < 7) return 'Il y a ${d.inDays} j';
  return '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}/${t.year}';
}

// ---------------------------------------------------------------------------
// Modèles
// ---------------------------------------------------------------------------
class Profile {
  Profile({
    required this.uid,
    required this.username,
    this.bio = '',
    this.photoUrl,
    this.followers = 0,
    this.following = 0,
  });
  final String uid;
  final String username;
  final String bio;
  final String? photoUrl;
  final int followers;
  final int following;

  factory Profile.fromDoc(Map d) {
    final f = _decFields(d['fields'] as Map?);
    final photo = f['photoUrl'] as String?;
    return Profile(
      uid: _idOf(d),
      username: (f['username'] as String?) ?? 'utilisateur',
      bio: (f['bio'] as String?) ?? '',
      photoUrl: (photo == null || photo.isEmpty) ? null : photo,
      followers: (f['followersCount'] as int?) ?? 0,
      following: (f['followingCount'] as int?) ?? 0,
    );
  }
}

class Post {
  Post({
    required this.id,
    required this.uid,
    required this.username,
    required this.userPhoto,
    required this.imageUrl,
    required this.caption,
    required this.likeCount,
    required this.commentCount,
    required this.createdAt,
    this.createdRaw,
    this.filter = 'none',
  });
  final String id;
  final String uid;
  final String username;
  final String? userPhoto;
  final String imageUrl;
  final String caption;
  int likeCount;
  int commentCount;
  final DateTime? createdAt;
  final String? createdRaw;
  final String filter;
  bool liked = false;
  String? reaction;

  factory Post.fromDoc(Map d) {
    final f = _decFields(d['fields'] as Map?);
    final photo = f['userPhoto'] as String?;
    return Post(
      id: _idOf(d),
      uid: (f['uid'] as String?) ?? '',
      username: (f['username'] as String?) ?? 'utilisateur',
      userPhoto: (photo == null || photo.isEmpty) ? null : photo,
      imageUrl: (f['imageUrl'] as String?) ?? '',
      caption: (f['caption'] as String?) ?? '',
      likeCount: (f['likeCount'] as int?) ?? 0,
      commentCount: (f['commentCount'] as int?) ?? 0,
      createdAt: DateTime.tryParse((f['createdAt'] as String?) ?? '')?.toLocal(),
      createdRaw: f['createdAt'] as String?,
      filter: (f['filter'] as String?) ?? 'none',
    );
  }
}

class Comment {
  Comment({
    required this.id,
    required this.uid,
    required this.username,
    required this.text,
    required this.createdAt,
    this.replyTo,
  });
  final String id;
  final String uid;
  final String username;
  final String text;
  final DateTime? createdAt;
  final String? replyTo;

  factory Comment.fromDoc(Map d) {
    final f = _decFields(d['fields'] as Map?);
    final reply = f['replyTo'] as String?;
    return Comment(
      id: _idOf(d),
      uid: (f['uid'] as String?) ?? '',
      username: (f['username'] as String?) ?? 'utilisateur',
      text: (f['text'] as String?) ?? '',
      createdAt: DateTime.tryParse((f['createdAt'] as String?) ?? '')?.toLocal(),
      replyTo: (reply == null || reply.isEmpty) ? null : reply,
    );
  }
}

// ---------------------------------------------------------------------------
// Service : comptes (Firebase Auth REST) + données (Firestore REST) + photos
// ---------------------------------------------------------------------------
class Social {
  Social._();
  static final instance = Social._();

  final _storage = const FlutterSecureStorage();
  String? uid;
  String? email;
  Profile? me;
  final ValueNotifier<int> unread = ValueNotifier<int>(0);
  String? _idToken;
  String? _refreshToken;
  DateTime _expiry = DateTime.fromMillisecondsSinceEpoch(0);

  bool get signedIn => _refreshToken != null && uid != null;

  dynamic _json(http.Response r) {
    try {
      return jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      return null;
    }
  }

  String _friendly(String? code) {
    final c = (code ?? '').split(' ').first;
    switch (c) {
      case 'EMAIL_EXISTS':
        return 'Un compte existe déjà avec cet e-mail.';
      case 'INVALID_EMAIL':
        return 'Adresse e-mail invalide.';
      case 'WEAK_PASSWORD':
        return 'Mot de passe trop faible (6 caractères minimum).';
      case 'INVALID_LOGIN_CREDENTIALS':
      case 'EMAIL_NOT_FOUND':
      case 'INVALID_PASSWORD':
        return 'E-mail ou mot de passe incorrect.';
      case 'TOO_MANY_ATTEMPTS_TRY_LATER':
        return 'Trop de tentatives. Réessaie plus tard.';
      case 'USER_DISABLED':
        return 'Ce compte est désactivé.';
      case 'OPERATION_NOT_ALLOWED':
        return 'La connexion e-mail/mot de passe est désactivée dans Firebase Authentication.';
      default:
        return 'Erreur ($c).';
    }
  }

  Future<Map<String, dynamic>> _identity(String endpoint, Map<String, dynamic> body) async {
    final r = await http.post(
      Uri.parse('https://identitytoolkit.googleapis.com/v1/$endpoint?key=$_apiKey'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    final d = _json(r);
    if (r.statusCode != 200 || d is! Map) {
      throw SocialException(_friendly(_errMessage(d)));
    }
    return Map<String, dynamic>.from(d);
  }

  Future<void> _apply(Map<String, dynamic> d, String mail) async {
    _idToken = d['idToken'] as String;
    _refreshToken = d['refreshToken'] as String;
    uid = d['localId'] as String;
    email = mail;
    _expiry = DateTime.now().add(Duration(seconds: int.parse('${d['expiresIn']}')));
    try {
      await _storage.write(key: 'soc_refresh', value: _refreshToken);
      await _storage.write(key: 'soc_uid', value: uid);
      await _storage.write(key: 'soc_email', value: mail);
    } catch (_) {}
  }

  Future<void> restore() async {
    try {
      final r = await _storage.read(key: 'soc_refresh');
      final u = await _storage.read(key: 'soc_uid');
      final e = await _storage.read(key: 'soc_email');
      if (r == null || u == null) return;
      _refreshToken = r;
      uid = u;
      email = e;
      await _token();
      me = await loadProfile(u);
    } catch (_) {
      await signOut();
    }
  }

  Future<bool> _usernameTaken(String username) async {
    final d = await _fs('POST', '$_fsBase:runQuery', body: {
      'structuredQuery': {
        'from': [
          {'collectionId': 'profiles'}
        ],
        'where': {
          'fieldFilter': {
            'field': {'fieldPath': 'username'},
            'op': 'EQUAL',
            'value': {'stringValue': username}
          }
        },
        'limit': 1,
      }
    });
    if (d is List) {
      for (final row in d) {
        if (row is Map && row['document'] is Map) return true;
      }
    }
    return false;
  }

  /// Crée un profil automatique (compte existant sans profil).
  Future<void> _ensureProfile() async {
    var base = (email ?? 'membre').split('@').first.toLowerCase();
    base = base.replaceAll(RegExp(r'[^a-z0-9_.]'), '');
    if (base.length < 3) base = 'membre$base';
    if (base.length > 16) base = base.substring(0, 16);
    var name = base;
    if (await _usernameTaken(name)) {
      name = '$base${Random().nextInt(900) + 100}';
    }
    await saveProfile(username: name, bio: '');
  }

  Future<void> signUp(String mail, String password, String username) async {
    final d = await _identity('accounts:signUp',
        {'email': mail, 'password': password, 'returnSecureToken': true});
    await _apply(d, mail);
    try {
      if (await _usernameTaken(username)) {
        // On annule le compte qu'on vient de créer.
        try {
          await _identity('accounts:delete', {'idToken': _idToken});
        } catch (_) {}
        await signOut();
        throw SocialException('Ce nom d\'utilisateur est déjà pris.');
      }
      await saveProfile(username: username, bio: '');
    } catch (_) {
      await signOut();
      rethrow;
    }
    // E-mail de vérification (sans bloquer l'inscription).
    try {
      final token = await _token();
      await _identity('accounts:sendOobCode', {'requestType': 'VERIFY_EMAIL', 'idToken': token});
    } catch (_) {}
  }

  Future<void> signIn(String mail, String password) async {
    final d = await _identity('accounts:signInWithPassword',
        {'email': mail, 'password': password, 'returnSecureToken': true});
    await _apply(d, mail);
    try {
      me = await loadProfile(uid!);
      if (me == null) await _ensureProfile();
    } catch (_) {
      await signOut();
      rethrow;
    }
  }

  Future<void> resetPassword(String mail) async {
    await _identity('accounts:sendOobCode', {'requestType': 'PASSWORD_RESET', 'email': mail});
  }

  Future<void> signOut() async {
    uid = null;
    email = null;
    me = null;
    _idToken = null;
    _refreshToken = null;
    try {
      await _storage.delete(key: 'soc_refresh');
      await _storage.delete(key: 'soc_uid');
      await _storage.delete(key: 'soc_email');
    } catch (_) {}
  }

  Future<String> _token() async {
    if (_refreshToken == null) throw SocialException('Connexion requise.');
    if (DateTime.now().isBefore(_expiry.subtract(const Duration(seconds: 60))) &&
        _idToken != null) {
      return _idToken!;
    }
    final r = await http.post(
      Uri.parse('https://securetoken.googleapis.com/v1/token?key=$_apiKey'),
      headers: {'Content-Type': 'application/x-www-form-urlencoded'},
      body: {'grant_type': 'refresh_token', 'refresh_token': _refreshToken!},
    );
    final d = _json(r);
    if (r.statusCode != 200 || d is! Map) {
      await signOut();
      throw SocialException('Session expirée, reconnecte-toi.');
    }
    _idToken = d['id_token'] as String;
    _refreshToken = d['refresh_token'] as String;
    _expiry = DateTime.now().add(Duration(seconds: int.parse('${d['expires_in']}')));
    try {
      await _storage.write(key: 'soc_refresh', value: _refreshToken);
    } catch (_) {}
    return _idToken!;
  }

  Future<dynamic> _fs(String method, String url,
      {Map<String, dynamic>? body, bool allow404 = false}) async {
    final token = await _token();
    final req = http.Request(method, Uri.parse(url));
    req.headers['Authorization'] = 'Bearer $token';
    req.headers['Content-Type'] = 'application/json';
    if (body != null) req.body = jsonEncode(body);
    final streamed = await req.send().timeout(const Duration(seconds: 30));
    final res = await http.Response.fromStream(streamed);
    final data = _json(res);
    if (res.statusCode == 404 && allow404) return null;
    if (res.statusCode >= 400) {
      final msg = _errMessage(data) ?? 'HTTP ${res.statusCode}';
      throw SocialException(res.statusCode == 403
          ? 'Permission refusée. Les règles Firestore doivent être mises à jour (voir README).'
          : msg);
    }
    return data;
  }

  // ----- profils -----
  Future<Profile?> loadProfile(String userId) async {
    final d = await _fs('GET', '$_fsBase/profiles/$userId', allow404: true);
    if (d is Map) return Profile.fromDoc(d);
    return null;
  }

  Future<void> saveProfile({String? username, String? bio, String? photoUrl}) async {
    final id = uid;
    if (id == null) throw SocialException('Connexion requise.');
    final fields = <String, dynamic>{};
    if (username != null) fields['username'] = username;
    if (bio != null) fields['bio'] = bio;
    if (photoUrl != null) fields['photoUrl'] = photoUrl;
    if (me == null) fields['createdAt'] = '__now__';
    final mask = fields.keys.map((k) => 'updateMask.fieldPaths=$k').join('&');
    await _fs('PATCH', '$_fsBase/profiles/$id?$mask', body: {'fields': _encFields(fields)});
    me = await loadProfile(id);
  }

  // ----- publications -----
  List<Post> _postsFromQuery(dynamic d) {
    final out = <Post>[];
    if (d is List) {
      for (final row in d) {
        if (row is Map && row['document'] is Map) {
          out.add(Post.fromDoc(row['document'] as Map));
        }
      }
    }
    return out;
  }

  Future<void> _loadLikes(List<Post> posts) async {
    final mine = uid;
    if (mine == null) return;
    await Future.wait(posts.map((p) async {
      try {
        final d = await _fs('GET', '$_fsBase/posts/${p.id}/likes/$mine', allow404: true);
        if (d is Map) {
          final f = _decFields(d['fields'] as Map?);
          p.reaction = (f['type'] as String?) ?? 'heart';
          p.liked = true;
        } else {
          p.reaction = null;
          p.liked = false;
        }
      } catch (_) {}
    }));
  }

  Future<List<Post>> fetchFeed({String? after}) async {
    final query = <String, dynamic>{
      'from': [
        {'collectionId': 'posts'}
      ],
      'orderBy': [
        {
          'field': {'fieldPath': 'createdAt'},
          'direction': 'DESCENDING'
        }
      ],
      'limit': 15,
    };
    if (after != null) {
      query['startAt'] = {
        'values': [
          {'timestampValue': after}
        ],
        'before': false,
      };
    }
    final d = await _fs('POST', '$_fsBase:runQuery', body: {'structuredQuery': query});
    final posts = _postsFromQuery(d);
    await _loadLikes(posts);
    return posts;
  }

  Future<List<Post>> fetchUserPosts(String userId) async {
    final d = await _fs('POST', '$_fsBase:runQuery', body: {
      'structuredQuery': {
        'from': [
          {'collectionId': 'posts'}
        ],
        'where': {
          'fieldFilter': {
            'field': {'fieldPath': 'uid'},
            'op': 'EQUAL',
            'value': {'stringValue': userId}
          }
        },
        'limit': 60,
      }
    });
    final posts = _postsFromQuery(d);
    posts.sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
    await _loadLikes(posts);
    return posts;
  }

  Future<String> uploadImage(Uint8List bytes, String filename) async {
    if (_cloudName.startsWith('REMPLACE') || _uploadPreset.startsWith('REMPLACE')) {
      throw SocialException(
          'Cloudinary n\'est pas configuré : renseigne _cloudName et _uploadPreset dans lib/social.dart.');
    }
    final req = http.MultipartRequest(
        'POST', Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload'));
    req.fields['upload_preset'] = _uploadPreset;
    req.files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));
    final streamed = await req.send().timeout(const Duration(seconds: 90));
    final res = await http.Response.fromStream(streamed);
    final d = _json(res);
    if (res.statusCode != 200 || d is! Map || d['secure_url'] is! String) {
      final msg = _errMessage(d) ?? 'code ${res.statusCode}';
      final low = msg.toLowerCase();
      if (low.contains('unsigned') || low.contains('preset')) {
        throw SocialException(
            'Cloudinary refuse l\'envoi. Dans Cloudinary → Settings → Upload → preset « $_uploadPreset », mets « Signing mode » sur Unsigned. ($msg)');
      }
      throw SocialException('Envoi de la photo impossible : $msg');
    }
    final url = d['secure_url'] as String;
    // Image allégée à l'affichage : 1080 px max, qualité/format automatiques.
    return url.replaceFirst('/upload/', '/upload/w_1080,c_limit,q_auto,f_auto/');
  }

  Future<void> createPost(Uint8List bytes, String caption, {String filter = 'none'}) async {
    final profile = me;
    final id = uid;
    if (profile == null || id == null) throw SocialException('Connexion requise.');
    final url = await uploadImage(bytes, 'post_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await _fs('POST', '$_fsBase/posts', body: {
      'fields': _encFields({
        'uid': id,
        'username': profile.username,
        'userPhoto': profile.photoUrl ?? '',
        'imageUrl': url,
        'caption': caption,
        'filter': filter,
        'likeCount': 0,
        'commentCount': 0,
        'createdAt': '__now__',
      })
    });
  }

  Future<void> deletePost(String postId) async {
    await _fs('DELETE', '$_fsBase/posts/$postId');
  }

  /// [reaction] est une clé de [kReactions], ou null pour retirer sa réaction.
  /// [hadReaction] doit refléter l'état AVANT l'appel (pour ajuster le compteur).
  Future<void> setReaction(String postId, String? reaction, {required bool hadReaction}) async {
    final id = uid;
    if (id == null) throw SocialException('Connexion requise.');
    final postName = '$_docsRoot/posts/$postId';
    final likeName = '$postName/likes/$id';
    final adding = reaction != null;
    final delta = adding == hadReaction ? 0 : (adding ? 1 : -1);
    final writes = <Map<String, dynamic>>[
      if (adding)
        {
          'update': {
            'name': likeName,
            'fields': _encFields({'type': reaction, 'createdAt': '__now__'})
          },
        }
      else
        {
          'delete': likeName,
        },
      if (delta != 0)
        {
          'transform': {
            'document': postName,
            'fieldTransforms': [
              {
                'fieldPath': 'likeCount',
                'increment': {'integerValue': '$delta'}
              }
            ]
          }
        },
    ];
    await _fs('POST', '$_fsBase:commit', body: {'writes': writes});
  }

  Future<void> setLike(String postId, bool like) =>
      setReaction(postId, like ? 'heart' : null, hadReaction: !like);

  // ----- commentaires -----
  Future<List<Comment>> fetchComments(String postId) async {
    final d = await _fs('GET', '$_fsBase/posts/$postId/comments?pageSize=100&orderBy=createdAt');
    final out = <Comment>[];
    final docs = d is Map ? d['documents'] : null;
    if (docs is List) {
      for (final x in docs) {
        if (x is Map) out.add(Comment.fromDoc(x));
      }
    }
    return out;
  }

  Future<void> addComment(String postId, String text, {String? replyTo}) async {
    final profile = me;
    final id = uid;
    if (profile == null || id == null) throw SocialException('Connexion requise.');
    final postName = '$_docsRoot/posts/$postId';
    final cid = '${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(99999)}';
    final writes = <Map<String, dynamic>>[
      {
        'update': {
          'name': '$postName/comments/$cid',
          'fields': _encFields({
            'uid': id,
            'username': profile.username,
            'text': text,
            if (replyTo != null) 'replyTo': replyTo,
            'createdAt': '__now__',
          })
        },
        'currentDocument': {'exists': false},
      },
      {
        'transform': {
          'document': postName,
          'fieldTransforms': [
            {
              'fieldPath': 'commentCount',
              'increment': {'integerValue': '1'}
            }
          ]
        }
      },
    ];
    await _fs('POST', '$_fsBase:commit', body: {'writes': writes});
  }
}

// ---------------------------------------------------------------------------
// Petits composants
// ---------------------------------------------------------------------------
class _Avatar extends StatelessWidget {
  const _Avatar({required this.url, required this.name, this.radius = 18, this.ring = false});
  final String? url;
  final String name;
  final double radius;
  final bool ring;

  @override
  Widget build(BuildContext context) {
    final letter = name.isEmpty ? '?' : name.substring(0, 1).toUpperCase();
    final avatar = CircleAvatar(
      radius: radius,
      backgroundColor: _surface,
      backgroundImage: url == null ? null : CachedNetworkImageProvider(url!),
      child: url == null
          ? Text(letter,
              style: TextStyle(
                  fontSize: radius * 0.9, fontWeight: FontWeight.w800, color: _accent))
          : null,
    );
    if (!ring) return avatar;
    return Container(
      padding: const EdgeInsets.all(2.5),
      decoration: const BoxDecoration(shape: BoxShape.circle, gradient: _ring),
      child: avatar,
    );
  }
}

void _snack(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

Future<Uint8List?> _pickImage(BuildContext context, ImageSource source) async {
  if (source == ImageSource.camera) {
    final status = await Permission.camera.request();
    if (!status.isGranted) {
      if (context.mounted) _snack(context, 'Autorise la caméra pour prendre une photo.');
      return null;
    }
  }
  final file = await ImagePicker().pickImage(
    source: source,
    maxWidth: 1440,
    maxHeight: 1440,
    imageQuality: 85,
  );
  if (file == null) return null;
  return file.readAsBytes();
}

// ---------------------------------------------------------------------------
// Accueil de la communauté
// ---------------------------------------------------------------------------
class SocialHome extends StatefulWidget {
  const SocialHome({super.key});

  @override
  State<SocialHome> createState() => _SocialHomeState();
}

class _SocialHomeState extends State<SocialHome> {
  final _s = Social.instance;
  final _feedKey = GlobalKey<_FeedPageState>();
  final _chatsKey = GlobalKey<_MessagesPageState>();
  Timer? _unreadTimer;
  bool _loading = true;
  int _tab = 0; // pages : 0 fil, 1 reels, 2 activité, 3 messages, 4 profil

  // boutons du bas : 0 fil, 1 recherche, 2 publier (action), 3 messages, 4 profil
  static const _pageOfNav = [0, 1, 2, -1, 3, 4];
  static const _navOfPage = [0, 1, 2, 4, 5];

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _unreadTimer?.cancel();
    super.dispose();
  }

  Future<void> _refreshUnread() async {
    if (!_s.signedIn) return;
    try {
      await _s.fetchChats();
    } catch (_) {}
  }

  Future<void> _boot() async {
    if (!_s.signedIn) await _s.restore();
    if (mounted) setState(() => _loading = false);
    _refreshUnread();
    _unreadTimer = Timer.periodic(const Duration(seconds: 25), (_) => _refreshUnread());
  }

  Future<void> _create() async {
    final ok = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => const NewPostPage()));
    if (ok == true && mounted) {
      setState(() => _tab = 0);
      _feedKey.currentState?.reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!_s.signedIn) {
      return AuthPage(onDone: () => setState(() {}));
    }
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 48,
        backgroundColor: const Color(0xFF030806),
        title: const Text('G.A Community',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontStyle: FontStyle.italic,
              letterSpacing: -0.4,
            )),
        actions: [
          IconButton(
            tooltip: 'Groupes et communauté',
            icon: const Icon(Icons.groups_2_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const GroupsHubPage(),
            )),
          ),
          IconButton(
            tooltip: 'Rechercher',
            icon: const Icon(Icons.search_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                appBar: AppBar(
                  title: const Text('Explorer G.A'),
                  backgroundColor: const Color(0xFF030806),
                ),
                body: const SearchPage(),
              ),
            )),
          ),
          IconButton(
            tooltip: 'Site officiel',
            icon: const Icon(Icons.language_rounded),
            onPressed: () => launchUrl(
              Uri.parse('https://studio-5553771360-90dbe.web.app/'),
              mode: LaunchMode.externalApplication,
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _tab,
        children: [
          FeedPage(key: _feedKey),
          const ReelsPage(),
          _tab == 2 ? const ActivityPage() : const SizedBox.shrink(),
          MessagesPage(key: _chatsKey),
          ProfilePage(onLogout: () => setState(() => _tab = 0)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 58,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
        selectedIndex: _navOfPage[_tab],
        onDestinationSelected: (i) {
          if (i == 2) {
            _create();
            return;
          }
          final page = _pageOfNav[i];
          setState(() => _tab = page);
          if (page == 3) _chatsKey.currentState?.reload();
        },
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_rounded), label: 'Fil'),
          const NavigationDestination(
              icon: Icon(Icons.play_circle_outline_rounded),
              selectedIcon: Icon(Icons.play_circle_fill_rounded),
              label: 'Reels'),
          NavigationDestination(
              icon: Icon(Icons.directions_walk_outlined),
              selectedIcon: Icon(Icons.directions_walk_rounded),
              label: 'Activité'),
          NavigationDestination(
              icon: Icon(Icons.add_box_outlined),
              selectedIcon: Icon(Icons.add_box_rounded),
              label: 'Publier'),
          NavigationDestination(
            icon: ValueListenableBuilder<int>(
              valueListenable: _s.unread,
              builder: (context, n, _) => Badge(
                isLabelVisible: n > 0,
                label: Text('$n'),
                child: const Icon(Icons.chat_bubble_outline_rounded),
              ),
            ),
            selectedIcon: ValueListenableBuilder<int>(
              valueListenable: _s.unread,
              builder: (context, n, _) => Badge(
                isLabelVisible: n > 0,
                label: Text('$n'),
                child: const Icon(Icons.chat_bubble_rounded),
              ),
            ),
            label: 'Messages',
          ),
          NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profil'),
        ],
      ),
    );
  }
}


// ---------------------------------------------------------------------------
// G.A Reels — flux vidéo vertical. Les vidéos sont stockées dans Firestore
// (collection reels) et hébergées via une URL HTTPS Cloudinary ou équivalente.
// ---------------------------------------------------------------------------
class ReelsPage extends StatefulWidget {
  const ReelsPage({super.key});
  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  final _social = Social.instance;
  final _url = TextEditingController();
  final _caption = TextEditingController();
  List<Map<String, dynamic>> _items = [];
  bool _loading = true;
  bool _publishing = false;
  String? _error;

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _url.dispose(); _caption.dispose(); super.dispose(); }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final data = await _social._fs('GET', '${_docsRoot}/reels?pageSize=50');
      final docs = data is Map ? data['documents'] : null;
      final list = <Map<String, dynamic>>[];
      if (docs is List) {
        for (final d in docs) {
          if (d is Map) {
            final f = _decFields(d['fields'] as Map?);
            final url = f['videoUrl'];
            if (url is String && Uri.tryParse(url)?.hasScheme == true) {
              list.add({
                'id': _idOf(d), 'videoUrl': url,
                'caption': f['caption'] ?? '',
                'username': f['username'] ?? 'Membre G.A',
                'uid': f['uid'] ?? '',
                'likes': f['likeCount'] ?? 0,
                'comments': f['commentCount'] ?? 0,
              });
            }
          }
        }
      }
      if (mounted) setState(() { _items = list; _loading = false; });
    } catch (e) {
      if (mounted) setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _publish() async {
    final url = _url.text.trim();
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty ||
        !(uri.path.toLowerCase().endsWith('.mp4') || uri.host.contains('cloudinary.com'))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Entre une URL HTTPS de vidéo MP4 ou Cloudinary valide.')),
      );
      return;
    }
    final uid = _social.uid;
    if (uid == null) return;
    setState(() => _publishing = true);
    try {
      await _social._fs('POST', '${_docsRoot}/reels', body: {
        'fields': _encFields({
          'uid': uid, 'username': _social.me?.username ?? 'Membre G.A',
          'videoUrl': url, 'caption': _caption.text.trim(),
          'createdAt': '__now__',
        }),
      });
      _url.clear(); _caption.clear();
      if (mounted) Navigator.of(context).pop();
      await _load();
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Publication impossible : $e')),
      );
    } finally {
      if (mounted) setState(() => _publishing = false);
    }
  }

  void _showPublish() {
    showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: _surface,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(18, 20, 18, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Publier un Reel', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          const Text('Ajoute une URL HTTPS de vidéo hébergée. L’upload direct depuis la galerie sera ajouté dans une prochaine phase.',
              style: TextStyle(color: Colors.white60)),
          const SizedBox(height: 12),
          TextField(controller: _url, keyboardType: TextInputType.url, decoration: const InputDecoration(labelText: 'URL vidéo HTTPS')),
          TextField(controller: _caption, maxLength: 220, decoration: const InputDecoration(labelText: 'Légende')),
          const SizedBox(height: 12),
          FilledButton(onPressed: _publishing ? null : _publish,
            child: _publishing ? const CircularProgressIndicator() : const Text('Publier le Reel')),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text('G.A Reels'), actions: [
        IconButton(tooltip: 'Publier un Reel', onPressed: _showPublish, icon: const Icon(Icons.add_box_outlined)),
        IconButton(tooltip: 'Actualiser', onPressed: _load, icon: const Icon(Icons.refresh)),
      ]),
      body: _loading ? const Center(child: CircularProgressIndicator())
        : _error != null ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Text('Chargement impossible.\n$_error', textAlign: TextAlign.center)))
        : _items.isEmpty ? Center(child: Padding(padding: const EdgeInsets.all(28), child: Column(
            mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.video_library_outlined, size: 64, color: _accent),
              const SizedBox(height: 12),
              const Text('Le premier Reel de G.A Community n’attend que toi.', textAlign: TextAlign.center),
              const SizedBox(height: 14),
              FilledButton.icon(onPressed: _showPublish, icon: const Icon(Icons.add), label: const Text('Publier un Reel')),
            ])))
        : PageView.builder(
            scrollDirection: Axis.vertical, itemCount: _items.length,
            itemBuilder: (context, index) => _ReelVideoCard(item: _items[index]),
          ),
    );
  }
}

class _ReelVideoCard extends StatefulWidget {
  const _ReelVideoCard({required this.item});
  final Map<String, dynamic> item;
  @override
  State<_ReelVideoCard> createState() => _ReelVideoCardState();
}

class _ReelVideoCardState extends State<_ReelVideoCard> {
  final _social = Social.instance;
  final _commentController = TextEditingController();
  VideoPlayerController? _controller;
  bool _failed = false;
  bool _liked = false;
  bool _busyLike = false;
  bool _following = false;
  int _likeCount = 0;
  int _commentCount = 0;

  String get _reelId => widget.item['id'] as String;
  String get _ownerId => widget.item['uid'] as String;

  @override
  void initState() {
    super.initState();
    _likeCount = (widget.item['likes'] as num?)?.toInt() ?? 0;
    _commentCount = (widget.item['comments'] as num?)?.toInt() ?? 0;
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.item['videoUrl'] as String));
    _controller = c;
    c.initialize().then((_) {
      if (!mounted) return;
      c.setLooping(true);
      c.play();
      setState(() {});
    }).catchError((_) { if (mounted) setState(() => _failed = true); });
    _loadMyState();
  }

  Future<void> _loadMyState() async {
    final uid = _social.uid;
    if (uid == null || _reelId.isEmpty) return;
    try {
      final like = await _social._fs('GET', '$_docsRoot/reels/$_reelId/likes/$uid', allow404: true);
      final follow = _ownerId.isEmpty ? null : await _social._fs(
        'GET', '$_docsRoot/follows/${uid}_$_ownerId', allow404: true);
      if (mounted) setState(() { _liked = like != null; _following = follow != null; });
    } catch (_) {}
  }

  Future<void> _toggleLike() async {
    final uid = _social.uid;
    if (uid == null) { _snack(context, 'Connecte-toi pour aimer ce Reel.'); return; }
    if (_busyLike) return;
    final next = !_liked;
    setState(() { _busyLike = true; _liked = next; _likeCount += next ? 1 : -1; });
    try {
      final path = '$_docsRoot/reels/$_reelId/likes/$uid';
      if (next) {
        await _social._fs('PATCH', '$_fsBase/reels/$_reelId/likes/$uid', body: {
          'fields': _encFields({'uid': uid, 'createdAt': '__now__'})
        });
      } else {
        await _social._fs('DELETE', '$_fsBase/reels/$_reelId/likes/$uid');
      }
    } catch (e) {
      if (mounted) { setState(() { _liked = !next; _likeCount += next ? -1 : 1; }); _snack(context, 'Réaction impossible : $e'); }
    } finally { if (mounted) setState(() => _busyLike = false); }
  }

  Future<void> _toggleFollow() async {
    final uid = _social.uid;
    if (uid == null) { _snack(context, 'Connecte-toi pour suivre ce créateur.'); return; }
    if (_ownerId.isEmpty || uid == _ownerId) return;
    final next = !_following;
    setState(() => _following = next);
    try {
      final id = '${uid}_$_ownerId';
      if (next) {
        await _social._fs('PATCH', '$_fsBase/follows/$id', body: {
          'fields': _encFields({'follower': uid, 'target': _ownerId, 'createdAt': '__now__'})
        });
      } else {
        await _social._fs('DELETE', '$_fsBase/follows/$id');
      }
    } catch (e) {
      if (mounted) { setState(() => _following = !next); _snack(context, 'Abonnement impossible : $e'); }
    }
  }

  Future<void> _showComments() async {
    final comments = <Map<String, dynamic>>[];
    bool loading = true;
    String? error;
    try {
      final d = await _social._fs('GET', '$_docsRoot/reels/$_reelId/comments?pageSize=100');
      final docs = d is Map ? d['documents'] : null;
      if (docs is List) {
        for (final doc in docs) {
          if (doc is Map) comments.add({'id': _idOf(doc), ..._decFields(doc['fields'] as Map?)});
        }
      }
    } catch (e) { error = e.toString(); }
    loading = false;
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context, isScrollControlled: true, backgroundColor: _surface,
      builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => Padding(
        padding: EdgeInsets.fromLTRB(16, 18, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: SizedBox(height: MediaQuery.of(ctx).size.height * .65, child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Commentaires (${comments.length})', style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Expanded(child: loading ? const Center(child: CircularProgressIndicator()) : error != null
              ? Center(child: Text(error!)) : comments.isEmpty
                ? const Center(child: Text('Aucun commentaire. Lance la discussion !'))
                : ListView.builder(itemCount: comments.length, itemBuilder: (_, i) => ListTile(
                    dense: true, title: Text('@${comments[i]['username'] ?? 'membre'}', style: const TextStyle(color: _accent)),
                    subtitle: Text('${comments[i]['text'] ?? ''}')))),
            Row(children: [Expanded(child: TextField(controller: _commentController, maxLength: 500,
              decoration: const InputDecoration(hintText: 'Écrire un commentaire…', counterText: ''))),
              IconButton(icon: const Icon(Icons.send_rounded, color: _accent), onPressed: () async {
                final text = _commentController.text.trim();
                if (text.isEmpty || _social.uid == null || _social.me == null) return;
                try {
                  final id = '${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(9999)}';
                  await _social._fs('PATCH', '$_fsBase/reels/$_reelId/comments/$id', body: {'fields': _encFields({
                    'uid': _social.uid!, 'username': _social.me!.username, 'text': text, 'createdAt': '__now__'})});
                  comments.add({'username': _social.me!.username, 'text': text});
                  _commentController.clear();
                  refresh(() {});
                  if (mounted) setState(() => _commentCount = comments.length);
                } catch (e) { _snack(context, 'Commentaire non envoyé : $e'); }
              })]),
          ])),
      )),
    );
  }

  Future<void> _share() async {
    final url = widget.item['videoUrl'] as String;
    await Share.share('Découvre ce Reel sur G.A Community : $url');
  }

  @override
  void dispose() { _commentController.dispose(); _controller?.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final username = (widget.item['username'] ?? 'Membre G.A').toString();
    return Stack(fit: StackFit.expand, children: [
      if (_failed) const Center(child: Icon(Icons.broken_image_outlined, size: 54, color: Colors.white54))
      else if (c == null || !c.value.isInitialized) const Center(child: CircularProgressIndicator())
      else GestureDetector(onTap: () => setState(() => c.value.isPlaying ? c.pause() : c.play()),
        child: FittedBox(fit: BoxFit.cover, child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)))),
      Positioned(left: 16, right: 78, bottom: 28, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Text('@$username', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, shadows: [Shadow(blurRadius: 8, color: Colors.black)])),
          if (_social.uid != _ownerId) TextButton(onPressed: _toggleFollow, child: Text(_following ? 'Abonné' : 'Suivre', style: const TextStyle(color: _accent))) ]),
        if ((widget.item['caption'] as String).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Text(widget.item['caption'] as String, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(shadows: [Shadow(blurRadius: 8, color: Colors.black)]))),
        const SizedBox(height: 8), const Text('G.A Community • Reels', style: TextStyle(color: Colors.white70, fontSize: 12)),
      ])),
      Positioned(right: 10, bottom: 88, child: Column(children: [
        IconButton(onPressed: _busyLike ? null : _toggleLike, icon: Icon(_liked ? Icons.favorite : Icons.favorite_border, color: _liked ? Colors.redAccent : Colors.white, size: 34)),
        Text('$_likeCount', style: const TextStyle(color: Colors.white, fontSize: 12)),
        const SizedBox(height: 12),
        IconButton(onPressed: _showComments, icon: const Icon(Icons.mode_comment_outlined, color: Colors.white, size: 30)),
        Text('$_commentCount', style: const TextStyle(color: Colors.white, fontSize: 12)),
        const SizedBox(height: 12),
        IconButton(onPressed: _share, icon: const Icon(Icons.share_outlined, color: Colors.white, size: 30)),
      ])),
      Positioned(right: 14, bottom: 40, child: IconButton(onPressed: () => setState(() {
        if (c != null && c.value.isInitialized) c.value.isPlaying ? c.pause() : c.play();
      }), icon: Icon(c != null && c.value.isInitialized && c.value.isPlaying ? Icons.pause_circle : Icons.play_circle, color: Colors.white, size: 42))),
    ]);
  }
}

// ---------------------------------------------------------------------------
// Groupes G.A — lecture, création et adhésion via Firestore
// ---------------------------------------------------------------------------
class GroupsHubPage extends StatefulWidget {
  const GroupsHubPage({super.key});

  @override
  State<GroupsHubPage> createState() => _GroupsHubPageState();
}

class _GroupsHubPageState extends State<GroupsHubPage> {
  final _social = Social.instance;
  final _name = TextEditingController();
  final _description = TextEditingController();
  List<Map<String, dynamic>> _groups = [];
  bool _loading = true;
  bool _creating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final data = await _social._fs('GET', '${_docsRoot}/groups?pageSize=50');
      final docs = data is Map ? data['documents'] : null;
      final items = <Map<String, dynamic>>[];
      if (docs is List) {
        for (final doc in docs) {
          if (doc is Map) {
            final fields = _decFields(doc['fields'] as Map?);
            items.add({
              'id': _idOf(doc),
              'name': fields['name'] ?? 'Groupe G.A',
              'description': fields['description'] ?? '',
              'ownerUid': fields['ownerUid'] ?? '',
              'memberCount': fields['memberCount'] ?? 1,
            });
          }
        }
      }
      if (!mounted) return;
      setState(() { _groups = items; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    final description = _description.text.trim();
    if (name.length < 3 || name.length > 60 || description.length > 500) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nom : 3 à 60 caractères. Description : 500 maximum.')),
      );
      return;
    }
    setState(() => _creating = true);
    try {
      await _social._fs('POST', '${_docsRoot}/groups', body: {
        'fields': _encFields({
          'name': name,
          'description': description,
          'ownerUid': _social.uid,
          'memberCount': 1,
          'createdAt': '__now__',
        }),
      });
      _name.clear();
      _description.clear();
      if (!mounted) return;
      Navigator.of(context).pop();
      await _load();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Groupe créé.')),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Création impossible : $e')),
      );
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  Future<void> _join(String groupId) async {
    final uid = _social.uid;
    if (uid == null) return;
    try {
      await _social._fs('POST', '${_docsRoot}/groups/$groupId/members?documentId=$uid', body: {
        'fields': _encFields({'uid': uid, 'joinedAt': '__now__'}),
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Demande d’adhésion enregistrée.')),
      );
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Adhésion impossible : $e')),
      );
    }
  }

  void _showCreate() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF101A15),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(sheetContext).viewInsets.bottom + 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Créer un groupe', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          TextField(controller: _name, maxLength: 60, decoration: const InputDecoration(labelText: 'Nom du groupe')),
          TextField(controller: _description, maxLength: 500, maxLines: 3, decoration: const InputDecoration(labelText: 'Description')),
          const SizedBox(height: 12),
          FilledButton(onPressed: _creating ? null : _create, child: _creating ? const CircularProgressIndicator() : const Text('Créer le groupe')),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Groupes G.A'), actions: [
        IconButton(tooltip: 'Créer un groupe', onPressed: _showCreate, icon: const Icon(Icons.add_circle_outline)),
      ]),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _loading
            ? const ListView(children: [SizedBox(height: 180), Center(child: CircularProgressIndicator())])
            : _error != null
                ? ListView(children: [const SizedBox(height: 80), Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(_error!, textAlign: TextAlign.center))), Center(child: TextButton(onPressed: _load, child: const Text('Réessayer')))])
                : _groups.isEmpty
                    ? ListView(children: [const SizedBox(height: 60), const Icon(Icons.groups_2_outlined, size: 64, color: Color(0xFFB7FF63)), const SizedBox(height: 16), const Center(child: Text('Aucun groupe pour le moment')), const Center(child: Text('Crée le premier espace de ta communauté.', style: TextStyle(color: Colors.white60))), const SizedBox(height: 16), Center(child: FilledButton.icon(onPressed: _showCreate, icon: const Icon(Icons.add), label: const Text('Créer un groupe')))])
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: _groups.length,
                        itemBuilder: (context, index) {
                          final group = _groups[index];
                          return Card(
                            color: const Color(0xFF101A15),
                            margin: const EdgeInsets.only(bottom: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Row(children: [const CircleAvatar(backgroundColor: Color(0xFF1E3524), child: Icon(Icons.groups_2, color: Color(0xFFB7FF63))), const SizedBox(width: 12), Expanded(child: Text('${group['name']}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)))]),
                                if ('${group['description']}'.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text('${group['description']}', style: const TextStyle(color: Colors.white70))),
                                const SizedBox(height: 12),
                                Align(alignment: Alignment.centerRight, child: OutlinedButton(onPressed: () => _join('${group['id']}'), child: const Text('Rejoindre'))),
                              ]),
                            ),
                          );
                        },
                      ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Inscription / connexion
// ---------------------------------------------------------------------------
class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _s = Social.instance;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _username = TextEditingController();
  bool _signup = false;
  bool _busy = false;
  bool _hide = true;
  bool _terms = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    _username.dispose();
    super.dispose();
  }

  String? _validate() {
    final mail = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(mail)) {
      return 'Adresse e-mail invalide.';
    }
    if (_password.text.length < 6) return 'Mot de passe : 6 caractères minimum.';
    if (_signup) {
      final u = _username.text.trim().toLowerCase();
      if (!RegExp(r'^[a-z0-9_.]{3,20}$').hasMatch(u)) {
        return 'Nom d\'utilisateur : 3 à 20 caractères (lettres, chiffres, _ et .).';
      }
      if (_password.text != _confirm.text) return 'Les mots de passe ne correspondent pas.';
      if (!_terms) return 'Accepte les conditions d\'utilisation pour continuer.';
    }
    return null;
  }

  Future<void> _submit() async {
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_signup) {
        await _s.signUp(_email.text.trim(), _password.text, _username.text.trim().toLowerCase());
        if (mounted) _snack(context, 'Compte créé. Un e-mail de vérification t\'a été envoyé.');
      } else {
        await _s.signIn(_email.text.trim(), _password.text);
      }
      widget.onDone();
    } on SocialException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Erreur réseau. Réessaie.';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _forgot() async {
    final mail = _email.text.trim();
    if (mail.isEmpty) {
      setState(() => _error = 'Saisis ton e-mail puis touche « Mot de passe oublié ».');
      return;
    }
    try {
      await _s.resetPassword(mail);
      if (mounted) _snack(context, 'E-mail de réinitialisation envoyé.');
    } on SocialException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF030806),
        title: const Text('Communauté'),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ShaderMask(
                    shaderCallback: (rect) => const LinearGradient(
                      colors: [_accent, Color(0xFF5BE3C8)],
                    ).createShader(rect),
                    child: const Text('G.A Community',
                        style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            fontStyle: FontStyle.italic,
                            color: Colors.white)),
                  ),
                  const SizedBox(height: 4),
                  const Text('Marche. Partage. Gagne.',
                      style: TextStyle(color: _accent, fontStyle: FontStyle.italic)),
                  const SizedBox(height: 8),
                  Text(
                    _signup
                        ? 'Crée ton compte pour partager des photos et discuter.'
                        : 'Connecte-toi pour retrouver la communauté.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 24),
                  if (_signup) ...[
                    TextField(
                      controller: _username,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                          labelText: 'Nom d\'utilisateur',
                          helperText: 'Lettres, chiffres, _ et . (3 à 20)',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                        labelText: 'E-mail', border: OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: _hide,
                    textInputAction: _signup ? TextInputAction.next : TextInputAction.done,
                    onSubmitted: (_) {
                      if (!_signup) _submit();
                    },
                    decoration: InputDecoration(
                      labelText: 'Mot de passe',
                      helperText: _signup ? '6 caractères minimum' : null,
                      border: const OutlineInputBorder(),
                      suffixIcon: IconButton(
                        icon: Icon(_hide
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () => setState(() => _hide = !_hide),
                      ),
                    ),
                  ),
                  if (_signup) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _confirm,
                      obscureText: _hide,
                      onSubmitted: (_) => _submit(),
                      decoration: const InputDecoration(
                          labelText: 'Confirmer le mot de passe',
                          border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 4),
                    CheckboxListTile(
                      value: _terms,
                      onChanged: (v) => setState(() => _terms = v ?? false),
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('J\'accepte les conditions d\'utilisation',
                          style: TextStyle(fontSize: 13)),
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => launchUrl(
                          Uri.parse('https://studio-5553771360-90dbe.web.app/terms.html'),
                          mode: LaunchMode.externalApplication,
                        ),
                        child: const Text('Lire les conditions'),
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!,
                        style: const TextStyle(color: Colors.redAccent),
                        textAlign: TextAlign.center),
                  ],
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(_signup ? 'S\'inscrire' : 'Se connecter'),
                    ),
                  ),
                  if (!_signup)
                    TextButton(
                        onPressed: _busy ? null : _forgot,
                        child: const Text('Mot de passe oublié ?')),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              _signup = !_signup;
                              _error = null;
                            }),
                    child: Text(_signup
                        ? 'Déjà un compte ? Se connecter'
                        : 'Pas de compte ? S\'inscrire'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Fil
// ---------------------------------------------------------------------------
class FeedPage extends StatefulWidget {
  const FeedPage({super.key});

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  final _s = Social.instance;
  final _scroll = ScrollController();
  final _storiesKey = GlobalKey<_StoriesBarState>();
  List<Post> _posts = [];
  List<Post> _followingPosts = [];
  bool _following = false;
  bool _followingLoading = false;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  static const _pageSize = 15;

  List<Post> get _shown => _following ? _followingPosts : _posts;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    reload();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.hasClients &&
        _scroll.position.pixels > _scroll.position.maxScrollExtent - 700) {
      _loadMore();
    }
  }

  Future<void> _loadFollowing() async {
    setState(() => _followingLoading = true);
    try {
      final list = await _s.fetchFollowingPosts();
      if (!mounted) return;
      setState(() {
        _followingPosts = list;
        _followingLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _followingLoading = false;
        });
      }
    }
  }

  Future<void> reload() async {
    _storiesKey.currentState?.reload();
    if (_following) _loadFollowing();
    try {
      final posts = await _s.fetchFeed();
      if (!mounted) return;
      setState(() {
        _posts = posts;
        _hasMore = posts.length >= _pageSize;
        _error = null;
        _loading = false;
      });
    } on SocialException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = 'Erreur réseau. Tire pour réessayer.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _loadMore() async {
    if (_following || _loadingMore || !_hasMore || _posts.isEmpty) return;
    final raw = _posts.last.createdRaw;
    if (raw == null) return;
    setState(() => _loadingMore = true);
    try {
      final more = await _s.fetchFeed(after: raw);
      if (!mounted) return;
      setState(() {
        _posts.addAll(more);
        _hasMore = more.length >= _pageSize;
        _loadingMore = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingMore = false;
          _hasMore = false;
        });
      }
    }
  }

  Widget _chips() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          ChoiceChip(
            label: const Text('Pour toi'),
            selected: !_following,
            onSelected: (_) => setState(() => _following = false),
          ),
          const SizedBox(width: 8),
          ChoiceChip(
            label: const Text('Abonnements'),
            selected: _following,
            onSelected: (_) {
              setState(() => _following = true);
              _loadFollowing();
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    final shown = _shown;
    return RefreshIndicator(
      onRefresh: reload,
      child: shown.isEmpty
          ? ListView(
              children: [
                StoriesBar(key: _storiesKey),
                _chips(),
                const SizedBox(height: 60),
                if (_following && _followingLoading)
                  const Center(child: CircularProgressIndicator())
                else
                  Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      _following
                          ? 'Tu ne suis personne pour le moment.\nTouche le nom d\'un membre pour t\'abonner.'
                          : (_error ?? 'Aucune publication pour le moment.\nSois le premier : touche + en bas !'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: (_error == null || _following) ? Colors.white70 : Colors.redAccent),
                    ),
                  ),
              ],
            )
          : ListView.builder(
              controller: _scroll,
              cacheExtent: 1200,
              physics: const AlwaysScrollableScrollPhysics(),
              itemCount: shown.length + 3,
              itemBuilder: (context, i) {
                if (i == 0) return StoriesBar(key: _storiesKey);
                if (i == 1) return _chips();
                if (i == shown.length + 2) {
                  return _loadingMore
                      ? const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
                        )
                      : const SizedBox(height: 24);
                }
                final post = shown[i - 2];
                return PostCard(key: ValueKey(post.id), post: post, onDeleted: reload)
                    .animate(delay: Duration(milliseconds: (i - 2).clamp(0, 6) * 60))
                    .fadeIn(duration: 260.ms)
                    .slideY(begin: 0.06, end: 0, curve: Curves.easeOut);
              },
            ),
    );
  }
}

class PostCard extends StatefulWidget {
  const PostCard({super.key, required this.post, this.onDeleted});
  final Post post;
  final VoidCallback? onDeleted;

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  final _s = Social.instance;
  bool _busy = false;
  bool _bigHeart = false;

  Post get p => widget.post;

  Future<void> _setReaction(String? reaction) async {
    if (_busy) return;
    _busy = true;
    final hadReaction = p.liked;
    final before = p.reaction;
    setState(() {
      p.reaction = reaction;
      p.liked = reaction != null;
      if (reaction != null && !hadReaction) p.likeCount += 1;
      if (reaction == null && hadReaction) p.likeCount -= 1;
    });
    try {
      await _s.setReaction(p.id, reaction, hadReaction: hadReaction);
    } catch (e) {
      if (mounted) {
        setState(() {
          p.reaction = before;
          p.liked = before != null;
          if (reaction != null && !hadReaction) p.likeCount -= 1;
          if (reaction == null && hadReaction) p.likeCount += 1;
        });
        _snack(context, e.toString());
      }
    }
    _busy = false;
  }

  void _toggleLike() => _setReaction(p.liked ? null : 'heart');

  Future<void> _pickReaction() async {
    final box = context.findRenderObject() as RenderBox?;
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox?;
    final chosen = await showMenu<String>(
      context: context,
      position: (box != null && overlay != null)
          ? RelativeRect.fromRect(
              Rect.fromPoints(box.localToGlobal(Offset.zero, ancestor: overlay),
                  box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay)),
              Offset.zero & overlay.size,
            )
          : const RelativeRect.fromLTRB(0, 0, 0, 0),
      color: _surface,
      items: [
        for (final e in kReactions.entries)
          PopupMenuItem<String>(
            value: e.key,
            child: Text(e.value, style: const TextStyle(fontSize: 22)),
          ),
      ],
    );
    if (chosen != null) _setReaction(p.reaction == chosen ? null : chosen);
  }

  void _doubleTap() {
    if (!p.liked) _toggleLike();
    setState(() => _bigHeart = true);
    Future<void>.delayed(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _bigHeart = false);
    });
  }

  void _openComments() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: _surface,
      showDragHandle: true,
      builder: (_) => CommentsSheet(
        post: p,
        onAdded: () {
          if (mounted) setState(() => p.commentCount += 1);
        },
      ),
    );
  }

  void _openUser() {
    if (p.uid == _s.uid) return;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => UserPage(uid: p.uid, username: p.username, photoUrl: p.userPhoto),
    ));
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer la publication ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _s.deletePost(p.id);
      widget.onDeleted?.call();
    } catch (e) {
      if (mounted) _snack(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final mine = p.uid == _s.uid;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _openUser,
                    child: Row(
                      children: [
                        _Avatar(url: p.userPhoto, name: p.username, ring: true),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(p.username,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                      ],
                    ),
                  ),
                ),
                if (mine)
                  PopupMenuButton<String>(
                    onSelected: (_) => _delete(),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                    ],
                  ),
              ],
            ),
          ),
          GestureDetector(
            onDoubleTap: _doubleTap,
            child: Stack(
              alignment: Alignment.center,
              children: [
                AspectRatio(
                  aspectRatio: 4 / 5,
                  child: PhotoFilter(
                    filter: p.filter,
                    child: CachedNetworkImage(
                    imageUrl: p.imageUrl,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    placeholder: (context, url) =>
                        const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                    errorWidget: (context, url, error) =>
                        const Center(child: Icon(Icons.broken_image_outlined, size: 48)),
                  )),
                ),
                AnimatedOpacity(
                  opacity: _bigHeart ? 1 : 0,
                  duration: const Duration(milliseconds: 150),
                  child: const Icon(Icons.favorite_rounded, color: Colors.white, size: 96),
                ),
              ],
            ),
          ),
          Row(
            children: [
              GestureDetector(
                onLongPress: _pickReaction,
                child: IconButton(
                  onPressed: _toggleLike,
                  icon: p.reaction != null
                      ? Text(kReactions[p.reaction] ?? '❤️', style: const TextStyle(fontSize: 20))
                      : const Icon(Icons.favorite_border_rounded),
                ),
              ),
              IconButton(
                onPressed: _openComments,
                icon: const Icon(Icons.chat_bubble_outline_rounded),
              ),
              IconButton(
                onPressed: () => Share.share('${p.username} sur Gaya Amrouche : ${p.imageUrl}'),
                icon: const Icon(Icons.send_outlined),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${p.likeCount} J\'aime', style: const TextStyle(fontWeight: FontWeight.w700)),
                if (p.caption.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  RichText(
                    text: TextSpan(
                      style: DefaultTextStyle.of(context).style,
                      children: [
                        TextSpan(
                            text: '${p.username} ',
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        TextSpan(text: p.caption),
                      ],
                    ),
                  ),
                ],
                if (p.commentCount > 0)
                  GestureDetector(
                    onTap: _openComments,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text('Voir les ${p.commentCount} commentaires',
                          style: const TextStyle(color: Colors.white54)),
                    ),
                  ),
                const SizedBox(height: 4),
                Text(_ago(p.createdAt),
                    style: const TextStyle(color: Colors.white38, fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class CommentsSheet extends StatefulWidget {
  const CommentsSheet({super.key, required this.post, required this.onAdded});
  final Post post;
  final VoidCallback onAdded;

  @override
  State<CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends State<CommentsSheet> {
  final _s = Social.instance;
  final _input = TextEditingController();
  final _focus = FocusNode();
  List<Comment> _comments = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  Comment? _replyingTo;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final c = await _s.fetchComments(widget.post.id);
      if (mounted) {
        setState(() {
          _comments = c;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  void _reply(Comment c) {
    setState(() => _replyingTo = c);
    _focus.requestFocus();
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    if (text.length > 500) {
      setState(() => _error = 'Commentaire trop long (500 caractères max).');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await _s.addComment(widget.post.id, text, replyTo: _replyingTo?.id);
      _input.clear();
      setState(() => _replyingTo = null);
      widget.onAdded();
      await _load();
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _sending = false);
  }

  Widget _commentTile(Comment c, {bool isReply = false}) {
    return Padding(
      padding: EdgeInsets.only(top: 6, bottom: 6, left: isReply ? 28 : 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RichText(
            text: TextSpan(
              style: DefaultTextStyle.of(context).style,
              children: [
                TextSpan(text: '${c.username} ', style: const TextStyle(fontWeight: FontWeight.w700)),
                TextSpan(text: c.text),
              ],
            ),
          ),
          Row(
            children: [
              Text(_ago(c.createdAt), style: const TextStyle(color: Colors.white38, fontSize: 12)),
              const SizedBox(width: 12),
              GestureDetector(
                onTap: () => _reply(c),
                child: const Text('Répondre',
                    style: TextStyle(color: Colors.white54, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final top = _comments.where((c) => c.replyTo == null).toList();
    final repliesOf = <String, List<Comment>>{};
    for (final c in _comments) {
      if (c.replyTo != null) {
        repliesOf.putIfAbsent(c.replyTo!, () => []).add(c);
      }
    }
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Commentaires', style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : top.isEmpty
                      ? const Center(
                          child: Text('Aucun commentaire.', style: TextStyle(color: Colors.white54)))
                      : ListView.builder(
                          padding: const EdgeInsets.all(12),
                          itemCount: top.length,
                          itemBuilder: (context, i) {
                            final c = top[i];
                            final replies = repliesOf[c.id] ?? const <Comment>[];
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _commentTile(c),
                                for (final r in replies) _commentTile(r, isReply: true),
                              ],
                            );
                          },
                        ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
              ),
            if (_replyingTo != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Réponse à ${_replyingTo!.username}',
                          style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _replyingTo = null),
                      child: const Icon(Icons.close_rounded, size: 16, color: Colors.white54),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      focusNode: _focus,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: InputDecoration(
                          hintText: _replyingTo == null
                              ? 'Ajouter un commentaire…'
                              : 'Répondre à ${_replyingTo!.username}…',
                          border: const OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded),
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

// ---------------------------------------------------------------------------
// Nouvelle publication
// ---------------------------------------------------------------------------
class NewPostPage extends StatefulWidget {
  const NewPostPage({super.key});

  @override
  State<NewPostPage> createState() => _NewPostPageState();
}

class _NewPostPageState extends State<NewPostPage> {
  final _s = Social.instance;
  final _caption = TextEditingController();
  Uint8List? _bytes;
  String _filter = 'none';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _caption.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final bytes = await _pickImage(context, source);
      if (bytes != null && mounted) setState(() => _bytes = bytes);
    } catch (e) {
      if (mounted) setState(() => _error = 'Impossible de charger la photo.');
    }
  }

  Future<void> _publish() async {
    final bytes = _bytes;
    if (bytes == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _s.createPost(bytes, _caption.text.trim(), filter: _filter);
      await Gamification.instance.markPosted();
      if (mounted) Navigator.of(context).pop(true);
      return;
    } on SocialException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Erreur réseau. Réessaie.';
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nouvelle publication'),
        backgroundColor: const Color(0xFF030806),
        actions: [
          TextButton(
            onPressed: (_bytes == null || _busy) ? null : _publish,
            child: _busy
                ? const SizedBox(height: 18, width: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Publier'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AspectRatio(
            aspectRatio: 4 / 5,
            child: Container(
              decoration: BoxDecoration(
                color: _surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white24),
              ),
              clipBehavior: Clip.antiAlias,
              child: _bytes == null
                  ? const Center(child: Icon(Icons.add_photo_alternate_outlined, size: 64, color: _accent))
                  : PhotoFilter(filter: _filter, child: Image.memory(_bytes!, fit: BoxFit.cover)),
            ),
          ),
          if (_bytes != null) ...[
            const SizedBox(height: 12),
            FilterPicker(
              preview: Image.memory(_bytes!, fit: BoxFit.cover),
              selected: _filter,
              onSelected: (f) => setState(() => _filter = f),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _pick(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Galerie'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : () => _pick(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Appareil photo'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _caption,
            maxLines: 4,
            maxLength: 2200,
            decoration: const InputDecoration(
                hintText: 'Écris une légende…', border: OutlineInputBorder()),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Profil
// ---------------------------------------------------------------------------
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.onLogout});
  final VoidCallback onLogout;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _s = Social.instance;
  List<Post> _posts = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = _s.uid;
    if (id == null) return;
    try {
      await Gamification.instance.load();
      await _s.refreshMe();
      final posts = await _s.fetchUserPosts(id);
      if (mounted) {
        setState(() {
          _posts = posts;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _changePhoto() async {
    try {
      final bytes = await _pickImage(context, ImageSource.gallery);
      if (bytes == null) return;
      final url = await _s.uploadImage(bytes, 'avatar_${DateTime.now().millisecondsSinceEpoch}.jpg');
      await _s.saveProfile(photoUrl: url);
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) _snack(context, e.toString());
    }
  }

  Future<void> _edit() async {
    final me = _s.me;
    final username = TextEditingController(text: me?.username ?? '');
    final bio = TextEditingController(text: me?.bio ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Modifier le profil'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: username,
              decoration: const InputDecoration(labelText: 'Nom d\'utilisateur'),
            ),
            TextField(
              controller: bio,
              maxLength: 150,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Bio'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Enregistrer')),
        ],
      ),
    );
    if (ok != true) return;
    final u = username.text.trim().toLowerCase();
    if (!RegExp(r'^[a-z0-9_.]{3,20}$').hasMatch(u)) {
      if (mounted) _snack(context, 'Nom d\'utilisateur : 3 à 20 caractères (lettres, chiffres, _ et .).');
      return;
    }
    try {
      if (u != _s.me?.username && await _s._usernameTaken(u)) {
        if (mounted) _snack(context, 'Ce nom d\'utilisateur est déjà pris.');
        return;
      }
      await _s.saveProfile(username: u, bio: bio.text.trim());
      if (mounted) setState(() {});
    } catch (e) {
      if (mounted) _snack(context, e.toString());
    }
  }

  Future<void> _logout() async {
    await _s.signOut();
    widget.onLogout();
    if (mounted) {
      // Retour à l'écran de connexion de la communauté.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const SocialHome()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = _s.me;
    final name = me?.username ?? 'utilisateur';
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: _changePhoto,
                child: _Avatar(url: me?.photoUrl, name: name, radius: 38, ring: true),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('@$name', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    _StatsRow(posts: _posts.length, followers: me?.followers ?? 0, following: me?.following ?? 0),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const MascotWidget(size: 56),
            ],
          ),
          if ((me?.bio ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(me!.bio),
          ],
          const SizedBox(height: 12),
          ValueListenableBuilder<int>(
            valueListenable: Gamification.instance.points,
            builder: (context, pts, _) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.star_rounded, color: Colors.amber, size: 20),
                    const SizedBox(width: 6),
                    Text('$pts points G.A', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 8),
                _badgesWrap(computeBadges(followers: me?.followers ?? 0, posts: _posts.length)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonal(onPressed: _edit, child: const Text('Modifier le profil')),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonal(onPressed: _logout, child: const Text('Se déconnecter')),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Center(child: CircularProgressIndicator())
          else if (_posts.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Aucune publication.',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.white54)),
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _posts.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 2,
                crossAxisSpacing: 2,
              ),
              itemBuilder: (context, i) {
                final post = _posts[i];
                return GestureDetector(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      appBar: AppBar(
                        title: Text(post.username),
                        backgroundColor: const Color(0xFF030806),
                      ),
                      body: ListView(children: [PostCard(post: post, onDeleted: () {
                        Navigator.of(context).pop();
                        _load();
                      })]),
                    ),
                  )),
                  child: CachedNetworkImage(
                    imageUrl: post.imageUrl,
                    fit: BoxFit.cover,
                    errorWidget: (context, url, error) =>
                        const Center(child: Icon(Icons.broken_image_outlined)),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}


// ---------------------------------------------------------------------------
// Messages privés, recherche, profils des autres
// ---------------------------------------------------------------------------
String chatIdFor(String x, String y) => x.compareTo(y) < 0 ? '${x}_$y' : '${y}_$x';

class ChatSummary {
  ChatSummary({
    required this.id,
    required this.other,
    required this.lastText,
    required this.lastAt,
    required this.unread,
  });
  final String id;
  final Profile other;
  final String lastText;
  final DateTime? lastAt;
  final bool unread;

  factory ChatSummary.fromDoc(Map d, String me) {
    final f = _decFields(d['fields'] as Map?);
    final isA = f['a'] == me;
    final otherUid = ((isA ? f['b'] : f['a']) as String?) ?? '';
    final name = ((isA ? f['bName'] : f['aName']) as String?) ?? 'utilisateur';
    final photo = (isA ? f['bPhoto'] : f['aPhoto']) as String?;
    final lastAt = DateTime.tryParse((f['lastAt'] as String?) ?? '')?.toLocal();
    final seen =
        DateTime.tryParse(((isA ? f['aSeen'] : f['bSeen']) as String?) ?? '')?.toLocal();
    final lastFrom = f['lastFrom'] as String?;
    final fromOther = lastFrom != null && lastFrom != me;
    final isUnread = fromOther && (seen == null || (lastAt != null && lastAt.isAfter(seen)));
    return ChatSummary(
      id: _idOf(d),
      other: Profile(
        uid: otherUid,
        username: name,
        photoUrl: (photo == null || photo.isEmpty) ? null : photo,
      ),
      lastText: (f['lastText'] as String?) ?? '',
      lastAt: lastAt,
      unread: isUnread,
    );
  }
}

class Message {
  Message({
    required this.id,
    required this.from,
    required this.text,
    required this.imageUrl,
    required this.createdAt,
  });
  final String id;
  final String from;
  final String text;
  final String? imageUrl;
  final DateTime? createdAt;

  factory Message.fromDoc(Map d) {
    final f = _decFields(d['fields'] as Map?);
    final img = f['imageUrl'] as String?;
    return Message(
      id: _idOf(d),
      from: (f['from'] as String?) ?? '',
      text: (f['text'] as String?) ?? '',
      imageUrl: (img == null || img.isEmpty) ? null : img,
      createdAt: DateTime.tryParse((f['createdAt'] as String?) ?? '')?.toLocal(),
    );
  }
}

extension SocialChat on Social {
  Future<List<Profile>> searchProfiles(String query) async {
    final q = query.trim().toLowerCase();
    if (q.length < 2) return [];
    final d = await _fs('POST', '$_fsBase:runQuery', body: {
      'structuredQuery': {
        'from': [
          {'collectionId': 'profiles'}
        ],
        'where': {
          'compositeFilter': {
            'op': 'AND',
            'filters': [
              {
                'fieldFilter': {
                  'field': {'fieldPath': 'username'},
                  'op': 'GREATER_THAN_OR_EQUAL',
                  'value': {'stringValue': q}
                }
              },
              {
                'fieldFilter': {
                  'field': {'fieldPath': 'username'},
                  'op': 'LESS_THAN',
                  'value': {'stringValue': '$q\uf8ff'}
                }
              },
            ]
          }
        },
        'limit': 20,
      }
    });
    final out = <Profile>[];
    if (d is List) {
      for (final row in d) {
        if (row is Map && row['document'] is Map) {
          final p = Profile.fromDoc(row['document'] as Map);
          if (p.uid != uid) out.add(p);
        }
      }
    }
    return out;
  }

  Future<List<ChatSummary>> fetchChats() async {
    final mine = uid;
    if (mine == null) return [];
    final out = <ChatSummary>[];
    for (final field in ['a', 'b']) {
      final d = await _fs('POST', '$_fsBase:runQuery', body: {
        'structuredQuery': {
          'from': [
            {'collectionId': 'chats'}
          ],
          'where': {
            'fieldFilter': {
              'field': {'fieldPath': field},
              'op': 'EQUAL',
              'value': {'stringValue': mine}
            }
          },
          'limit': 50,
        }
      });
      if (d is List) {
        for (final row in d) {
          if (row is Map && row['document'] is Map) {
            out.add(ChatSummary.fromDoc(row['document'] as Map, mine));
          }
        }
      }
    }
    out.sort((a, b) => (b.lastAt ?? DateTime(2000)).compareTo(a.lastAt ?? DateTime(2000)));
    unread.value = out.where((c) => c.unread).length;
    return out;
  }

  Future<List<Message>> fetchMessages(String chatId) async {
    final d = await _fs(
        'GET', '$_fsBase/chats/$chatId/messages?pageSize=60&orderBy=createdAt%20desc',
        allow404: true);
    final out = <Message>[];
    final docs = d is Map ? d['documents'] : null;
    if (docs is List) {
      for (final x in docs) {
        if (x is Map) out.add(Message.fromDoc(x));
      }
    }
    return out.reversed.toList();
  }

  Future<void> sendMessage(Profile other, String text, {String? imageUrl}) async {
    final mine = me;
    final id = uid;
    if (mine == null || id == null) throw SocialException('Connexion requise.');
    final aIsMe = id.compareTo(other.uid) < 0;
    final chatId = chatIdFor(id, other.uid);
    final chatName = '$_docsRoot/chats/$chatId';
    final mid = '${DateTime.now().microsecondsSinceEpoch}${Random().nextInt(99999)}';
    final preview = imageUrl != null ? (text.isEmpty ? '📷 Photo' : '📷 $text') : text;
    final chatFields = <String, dynamic>{
      'a': aIsMe ? id : other.uid,
      'b': aIsMe ? other.uid : id,
      'aName': aIsMe ? mine.username : other.username,
      'bName': aIsMe ? other.username : mine.username,
      'aPhoto': aIsMe ? (mine.photoUrl ?? '') : (other.photoUrl ?? ''),
      'bPhoto': aIsMe ? (other.photoUrl ?? '') : (mine.photoUrl ?? ''),
      'lastText': preview.length > 120 ? preview.substring(0, 120) : preview,
      'lastFrom': id,
      'lastAt': '__now__',
      if (aIsMe) 'aSeen': '__now__' else 'bSeen': '__now__',
    };
    final msgFields = <String, dynamic>{
      'from': id,
      'text': text,
      if (imageUrl != null) 'imageUrl': imageUrl,
      'createdAt': '__now__',
    };
    final writes = <Map<String, dynamic>>[
      {
        'update': {'name': chatName, 'fields': _encFields(chatFields)},
        'updateMask': {'fieldPaths': chatFields.keys.toList()},
      },
      {
        'update': {'name': '$chatName/messages/$mid', 'fields': _encFields(msgFields)},
        'currentDocument': {'exists': false},
      },
    ];
    await _fs('POST', '$_fsBase:commit', body: {'writes': writes});
    await Gamification.instance.markMessaged();
  }

  Future<void> sendImageMessage(Profile other, Uint8List bytes, String caption) async {
    final url = await uploadImage(bytes, 'dm_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await sendMessage(other, caption, imageUrl: url);
  }

  /// Marque la conversation comme lue (met à jour mon horodatage « vu »).
  Future<void> markSeen(Profile other) async {
    final id = uid;
    if (id == null) return;
    final aIsMe = id.compareTo(other.uid) < 0;
    final field = aIsMe ? 'aSeen' : 'bSeen';
    final chatId = chatIdFor(id, other.uid);
    try {
      await _fs(
        'PATCH',
        '$_fsBase/chats/$chatId?updateMask.fieldPaths=$field&currentDocument.exists=true',
        body: {'fields': _encFields({field: '__now__'})},
        allow404: true,
      );
    } catch (_) {}
  }

  Future<void> deleteMessage(String chatId, String messageId) async {
    await _fs('DELETE', '$_fsBase/chats/$chatId/messages/$messageId');
  }
}

class MessagesPage extends StatefulWidget {
  const MessagesPage({super.key});

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  final _s = Social.instance;
  List<ChatSummary> _chats = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    try {
      final chats = await _s.fetchChats();
      if (!mounted) return;
      setState(() {
        _chats = chats;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: reload,
      child: _chats.isEmpty
          ? ListView(
              children: [
                const SizedBox(height: 120),
                Padding(
                  padding: const EdgeInsets.all(32),
                  child: Text(
                    _error ?? 'Aucune conversation.\nVa dans Recherche pour écrire à quelqu\'un.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: _error == null ? Colors.white70 : Colors.redAccent),
                  ),
                ),
              ],
            )
          : ListView.builder(
              itemCount: _chats.length,
              itemBuilder: (context, i) {
                final c = _chats[i];
                return ListTile(
                  leading: _Avatar(url: c.other.photoUrl, name: c.other.username, radius: 24),
                  title: Text(c.other.username, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(
                    c.lastText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: c.unread ? FontWeight.w800 : FontWeight.w400,
                      color: c.unread ? Colors.white : null,
                    ),
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(_ago(c.lastAt),
                          style: const TextStyle(color: Colors.white38, fontSize: 12)),
                      if (c.unread)
                        Container(
                          margin: const EdgeInsets.only(top: 6),
                          width: 10,
                          height: 10,
                          decoration:
                              const BoxDecoration(color: _accent, shape: BoxShape.circle),
                        ),
                    ],
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => ChatPage(other: c.other)));
                    reload();
                  },
                );
              },
            ),
    );
  }
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final _s = Social.instance;
  final _input = TextEditingController();
  Timer? _debounce;
  List<Profile> _results = [];
  bool _loading = false;
  String? _error;
  String _last = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _input.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(value));
  }

  Future<void> _search(String value) async {
    final q = value.trim();
    _last = q;
    if (q.length < 2) {
      if (mounted) {
        setState(() {
          _results = [];
          _error = null;
          _loading = false;
        });
      }
      return;
    }
    setState(() => _loading = true);
    try {
      final r = await _s.searchProfiles(q);
      if (!mounted || q != _last) return;
      setState(() {
        _results = r;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _input,
            onChanged: _onChanged,
            autocorrect: false,
            decoration: const InputDecoration(
              hintText: 'Rechercher une personne…',
              prefixIcon: Icon(Icons.search_rounded),
              border: OutlineInputBorder(),
            ),
          ),
        ),
        if (_loading) const LinearProgressIndicator(minHeight: 2),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
          ),
        Expanded(
          child: _results.isEmpty && !_loading
              ? Center(
                  child: Text(
                    _input.text.trim().length < 2
                        ? 'Tape au moins 2 lettres.'
                        : 'Aucun résultat.',
                    style: const TextStyle(color: Colors.white54),
                  ),
                )
              : ListView.builder(
                  itemCount: _results.length,
                  itemBuilder: (context, i) {
                    final p = _results[i];
                    return ListTile(
                      leading: _Avatar(url: p.photoUrl, name: p.username, radius: 22),
                      title: Text(p.username, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: p.bio.isEmpty
                          ? null
                          : Text(p.bio, maxLines: 1, overflow: TextOverflow.ellipsis),
                      onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                        builder: (_) =>
                            UserPage(uid: p.uid, username: p.username, photoUrl: p.photoUrl),
                      )),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class UserPage extends StatefulWidget {
  const UserPage({super.key, required this.uid, required this.username, this.photoUrl});
  final String uid;
  final String username;
  final String? photoUrl;

  @override
  State<UserPage> createState() => _UserPageState();
}

class _UserPageState extends State<UserPage> {
  final _s = Social.instance;
  Profile? _profile;
  List<Post> _posts = [];
  bool _loading = true;
  bool _isFollowing = false;
  bool _followBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final profile = await _s.loadProfile(widget.uid);
      final posts = await _s.fetchUserPosts(widget.uid);
      final following = widget.uid == _s.uid ? false : await _s.isFollowing(widget.uid);
      if (mounted) {
        setState(() {
          _profile = profile;
          _posts = posts;
          _isFollowing = following;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _toggleFollow() async {
    if (_followBusy) return;
    setState(() => _followBusy = true);
    try {
      await _s.setFollow(widget.uid, !_isFollowing);
      await _load();
    } catch (e) {
      if (mounted) _snack(context, e.toString());
    }
    if (mounted) setState(() => _followBusy = false);
  }

  Profile get _other =>
      _profile ??
      Profile(uid: widget.uid, username: widget.username, photoUrl: widget.photoUrl);

  @override
  Widget build(BuildContext context) {
    final other = _other;
    final isMe = widget.uid == _s.uid;
    return Scaffold(
      appBar: AppBar(
        title: Text('@${other.username}'),
        backgroundColor: const Color(0xFF030806),
      ),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              children: [
                _Avatar(url: other.photoUrl, name: other.username, radius: 38, ring: true),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('@${other.username}',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      _StatsRow(posts: _posts.length, followers: other.followers, following: other.following),
                    ],
                  ),
                ),
              ],
            ),
            if (other.bio.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(other.bio),
            ],
            if (!isMe) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _isFollowing
                        ? OutlinedButton(
                            onPressed: _followBusy ? null : _toggleFollow,
                            child: const Text('Abonné ✓'),
                          )
                        : FilledButton(
                            onPressed: _followBusy ? null : _toggleFollow,
                            child: const Text('S\'abonner'),
                          ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(builder: (_) => ChatPage(other: other))),
                      child: const Text('Message'),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            if (_loading)
              const Center(child: CircularProgressIndicator())
            else if (_posts.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('Aucune publication.',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white54)),
              )
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _posts.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  mainAxisSpacing: 2,
                  crossAxisSpacing: 2,
                ),
                itemBuilder: (context, i) {
                  final post = _posts[i];
                  return GestureDetector(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        appBar: AppBar(
                          title: Text(post.username),
                          backgroundColor: const Color(0xFF030806),
                        ),
                        body: ListView(children: [PostCard(post: post)]),
                      ),
                    )),
                    child: CachedNetworkImage(
                    imageUrl: post.imageUrl,
                    fit: BoxFit.cover,
                    errorWidget: (context, url, error) =>
                        const Center(child: Icon(Icons.broken_image_outlined)),
                  ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class ChatPage extends StatefulWidget {
  const ChatPage({super.key, required this.other});
  final Profile other;

  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  final _s = Social.instance;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  List<Message> _messages = [];
  bool _loading = true;
  bool _sending = false;
  String? _error;
  Timer? _timer;
  late final String _chatId;

  @override
  void initState() {
    super.initState();
    _chatId = chatIdFor(_s.uid ?? '', widget.other.uid);
    _load();
    _s.markSeen(widget.other);
    // Pas de temps réel en REST : on actualise toutes les 4 secondes.
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _load(silent: true));
  }

  @override
  void dispose() {
    _timer?.cancel();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _load({bool silent = false}) async {
    try {
      final m = await _s.fetchMessages(_chatId);
      if (!mounted) return;
      final grew = m.length != _messages.length;
      setState(() {
        _messages = m;
        _loading = false;
        _error = null;
      });
      if (grew) {
        _scrollDown();
        _s.markSeen(widget.other);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          if (!silent) _error = e.toString();
        });
      }
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    if (text.length > 1000) {
      setState(() => _error = 'Message trop long (1000 caractères max).');
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await _s.sendMessage(widget.other, text);
      _input.clear();
      await _load();
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _sendImage() async {
    if (_sending) return;
    try {
      final bytes = await _pickImage(context, ImageSource.gallery);
      if (bytes == null) return;
      setState(() {
        _sending = true;
        _error = null;
      });
      await _s.sendImageMessage(widget.other, bytes, _input.text.trim());
      _input.clear();
      await _load();
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _confirmDelete(Message m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce message ?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _s.deleteMessage(_chatId, m.id);
      await _load();
    } catch (e) {
      if (mounted) _snack(context, e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final mine = _s.uid;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF030806),
        title: Row(
          children: [
            _Avatar(url: widget.other.photoUrl, name: widget.other.username, radius: 16),
            const SizedBox(width: 10),
            Expanded(
              child: Text(widget.other.username,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? const Center(
                        child: Text('Dis bonjour 👋', style: TextStyle(color: Colors.white54)))
                    : ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.all(12),
                        itemCount: _messages.length,
                        itemBuilder: (context, i) {
                          final m = _messages[i];
                          final isMine = m.from == mine;
                          return Align(
                            alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
                            child: GestureDetector(
                              onLongPress: isMine ? () => _confirmDelete(m) : null,
                              child: Container(
                                margin: const EdgeInsets.symmetric(vertical: 3),
                                padding: const EdgeInsets.all(8),
                                constraints: BoxConstraints(
                                    maxWidth: MediaQuery.of(context).size.width * 0.75),
                                decoration: BoxDecoration(
                                  color: isMine ? const Color(0xFF1D5C3A) : const Color(0xFF14241B),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    if (m.imageUrl != null)
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: CachedNetworkImage(
                                          imageUrl: m.imageUrl!,
                                          width: 220,
                                          fit: BoxFit.cover,
                                          placeholder: (context, url) => const SizedBox(
                                            width: 220,
                                            height: 160,
                                            child: Center(
                                                child: CircularProgressIndicator(strokeWidth: 2)),
                                          ),
                                          errorWidget: (context, url, error) => const SizedBox(
                                            width: 220,
                                            height: 120,
                                            child: Center(child: Icon(Icons.broken_image_outlined)),
                                          ),
                                        ),
                                      ),
                                    if (m.text.isNotEmpty)
                                      Padding(
                                        padding: EdgeInsets.only(
                                            top: m.imageUrl != null ? 6 : 0, left: 4, right: 4),
                                        child: Text(m.text),
                                      ),
                                    const SizedBox(height: 2),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 4),
                                      child: Text(_ago(m.createdAt),
                                          style: const TextStyle(color: Colors.white54, fontSize: 10)),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(_error!, style: const TextStyle(color: Colors.redAccent)),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: _sending ? null : _sendImage,
                    icon: const Icon(Icons.image_outlined),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(
                          hintText: 'Message…', border: OutlineInputBorder()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    onPressed: _sending ? null : _send,
                    icon: const Icon(Icons.send_rounded),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}


// ---------------------------------------------------------------------------
// Stories (24 h)
// ---------------------------------------------------------------------------
class Story {
  Story({
    required this.id,
    required this.uid,
    required this.username,
    required this.userPhoto,
    required this.imageUrl,
    required this.createdAt,
  });
  final String id;
  final String uid;
  final String username;
  final String? userPhoto;
  final String imageUrl;
  final DateTime? createdAt;

  factory Story.fromDoc(Map d) {
    final f = _decFields(d['fields'] as Map?);
    final photo = f['userPhoto'] as String?;
    return Story(
      id: _idOf(d),
      uid: (f['uid'] as String?) ?? '',
      username: (f['username'] as String?) ?? 'utilisateur',
      userPhoto: (photo == null || photo.isEmpty) ? null : photo,
      imageUrl: (f['imageUrl'] as String?) ?? '',
      createdAt: DateTime.tryParse((f['createdAt'] as String?) ?? '')?.toLocal(),
    );
  }
}

class StoryGroup {
  StoryGroup({required this.uid, required this.username, required this.photo, required this.stories});
  final String uid;
  final String username;
  final String? photo;
  final List<Story> stories;
}

extension SocialStories on Social {
  Future<List<StoryGroup>> fetchStories() async {
    final cutoff =
        DateTime.now().toUtc().subtract(const Duration(hours: 24)).toIso8601String();
    final d = await _fs('POST', '$_fsBase:runQuery', body: {
      'structuredQuery': {
        'from': [
          {'collectionId': 'stories'}
        ],
        'where': {
          'fieldFilter': {
            'field': {'fieldPath': 'createdAt'},
            'op': 'GREATER_THAN',
            'value': {'timestampValue': cutoff}
          }
        },
        'orderBy': [
          {
            'field': {'fieldPath': 'createdAt'},
            'direction': 'ASCENDING'
          }
        ],
        'limit': 100,
      }
    });
    final groups = <String, StoryGroup>{};
    if (d is List) {
      for (final row in d) {
        if (row is Map && row['document'] is Map) {
          final st = Story.fromDoc(row['document'] as Map);
          groups
              .putIfAbsent(
                  st.uid,
                  () => StoryGroup(
                      uid: st.uid, username: st.username, photo: st.userPhoto, stories: []))
              .stories
              .add(st);
        }
      }
    }
    final list = groups.values.toList();
    list.sort((a, b) => (b.stories.last.createdAt ?? DateTime(2000))
        .compareTo(a.stories.last.createdAt ?? DateTime(2000)));
    return list;
  }

  Future<void> createStory(Uint8List bytes) async {
    final profile = me;
    final id = uid;
    if (profile == null || id == null) throw SocialException('Connexion requise.');
    final url = await uploadImage(bytes, 'story_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await _fs('POST', '$_fsBase/stories', body: {
      'fields': _encFields({
        'uid': id,
        'username': profile.username,
        'userPhoto': profile.photoUrl ?? '',
        'imageUrl': url,
        'createdAt': '__now__',
      })
    });
  }

  Future<void> deleteStory(String storyId) async {
    await _fs('DELETE', '$_fsBase/stories/$storyId');
  }
}

class StoriesBar extends StatefulWidget {
  const StoriesBar({super.key});

  @override
  State<StoriesBar> createState() => _StoriesBarState();
}

class _StoriesBarState extends State<StoriesBar> {
  final _s = Social.instance;
  List<StoryGroup> _groups = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    try {
      final g = await _s.fetchStories();
      if (mounted) setState(() => _groups = g);
    } catch (_) {}
  }

  Future<void> _addStory() async {
    try {
      final bytes = await _pickImage(context, ImageSource.gallery);
      if (bytes == null) return;
      setState(() => _busy = true);
      await _s.createStory(bytes);
      await reload();
    } catch (e) {
      if (mounted) _snack(context, e.toString());
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _open(StoryGroup g) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => StoryViewer(group: g)));
    reload();
  }

  Widget _label(String text) => SizedBox(
        width: 68,
        child: Text(text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 11)),
      );

  Widget _groupBubble(StoryGroup g, {String? text}) {
    return InkWell(
      onTap: () => _open(g),
      borderRadius: BorderRadius.circular(40),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Avatar(url: g.photo, name: g.username, radius: 28, ring: true),
            const SizedBox(height: 4),
            _label(text ?? g.username),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = _s.me;
    final mine = _groups.where((g) => g.uid == _s.uid).toList();
    final others = _groups.where((g) => g.uid != _s.uid).toList();
    return SizedBox(
      height: 100,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        children: [
          InkWell(
            onTap: _busy ? null : _addStory,
            borderRadius: BorderRadius.circular(40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Stack(
                    children: [
                      _Avatar(url: me?.photoUrl, name: me?.username ?? '?', radius: 30)
                          .animate(onPlay: (c) => c.repeat(reverse: true))
                          .scaleXY(begin: 1, end: 1.06, duration: 1200.ms, curve: Curves.easeInOut),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 22,
                          height: 22,
                          decoration: const BoxDecoration(color: _accent, shape: BoxShape.circle),
                          child: _busy
                              ? const Padding(
                                  padding: EdgeInsets.all(4),
                                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.black),
                                )
                              : const Icon(Icons.add, size: 18, color: Colors.black),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  _label('Ta story'),
                ],
              ),
            ),
          ),
          for (final g in mine) _groupBubble(g, text: 'Mes stories'),
          for (final g in others) _groupBubble(g),
        ],
      ),
    );
  }
}

class StoryViewer extends StatefulWidget {
  const StoryViewer({super.key, required this.group});
  final StoryGroup group;

  @override
  State<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends State<StoryViewer> with SingleTickerProviderStateMixin {
  final _s = Social.instance;
  late final AnimationController _anim;
  int _index = 0;

  List<Story> get _stories => widget.group.stories;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(seconds: 5));
    _anim.addStatusListener((status) {
      if (status == AnimationStatus.completed) _next();
    });
    _anim.forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _next() {
    if (_index < _stories.length - 1) {
      setState(() => _index++);
      _anim.reset();
      _anim.forward();
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  void _prev() {
    if (_index > 0) setState(() => _index--);
    _anim.reset();
    _anim.forward();
  }

  Future<void> _delete() async {
    _anim.stop();
    try {
      await _s.deleteStory(_stories[_index].id);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        _snack(context, e.toString());
        _anim.forward();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final story = _stories[_index];
    final mine = story.uid == _s.uid;
    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final w = MediaQuery.of(context).size.width;
          if (d.globalPosition.dx < w / 3) {
            _prev();
          } else {
            _next();
          }
        },
        onLongPressStart: (_) => _anim.stop(),
        onLongPressEnd: (_) => _anim.forward(),
        onVerticalDragEnd: (_) => Navigator.of(context).pop(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              key: ValueKey(story.id),
              imageUrl: story.imageUrl,
              fit: BoxFit.contain,
              placeholder: (context, url) =>
                  const Center(child: CircularProgressIndicator(strokeWidth: 2)),
              errorWidget: (context, url, error) => const Center(
                  child: Icon(Icons.broken_image_outlined, color: Colors.white54, size: 48)),
            ),
            SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                    child: AnimatedBuilder(
                      animation: _anim,
                      builder: (context, child) => Row(
                        children: [
                          for (var i = 0; i < _stories.length; i++)
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: LinearProgressIndicator(
                                  value: i < _index ? 1.0 : (i == _index ? _anim.value : 0.0),
                                  minHeight: 3,
                                  backgroundColor: Colors.white24,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        _Avatar(url: story.userPhoto, name: story.username, radius: 16),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${story.username}  ${_ago(story.createdAt)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                          ),
                        ),
                        if (mine)
                          IconButton(
                            onPressed: _delete,
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                          ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded, color: Colors.white),
                        ),
                      ],
                    ),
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


// ---------------------------------------------------------------------------
// Activité (pas) et classement
// ---------------------------------------------------------------------------
String _dayKey(DateTime d) =>
    '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

String _fmt(int n) =>
    n.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (m) => ' ');

const _kmPerStep = 0.00075;
const _kcalPerStep = 0.04;

class LeaderEntry {
  LeaderEntry({required this.uid, required this.username, required this.photo, required this.steps});
  final String uid;
  final String username;
  final String? photo;
  int steps;
}

/// Compte les pas avec le capteur du téléphone (rien n'est envoyé si le partage est désactivé).
class ActivityTracker {
  ActivityTracker._();
  static final instance = ActivityTracker._();

  final ValueNotifier<int> todaySteps = ValueNotifier<int>(0);
  final ValueNotifier<String?> status = ValueNotifier<String?>(null);
  StreamSubscription<StepCount>? _sub;
  Map<String, int> history = {};
  int goal = 8000;
  bool share = false;
  String _date = '';
  int _baseTotal = 0;
  int _offset = 0;
  int _lastTotal = 0;
  bool _loaded = false;
  bool _started = false;
  DateTime _lastSave = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastSync = DateTime.fromMillisecondsSinceEpoch(0);

  Future<void> _load() async {
    if (_loaded) return;
    final p = await SharedPreferences.getInstance();
    goal = p.getInt('act_goal') ?? 8000;
    share = p.getBool('act_share') ?? false;
    _date = p.getString('act_date') ?? '';
    _baseTotal = p.getInt('act_base') ?? 0;
    _offset = p.getInt('act_offset') ?? 0;
    _lastTotal = p.getInt('act_last') ?? 0;
    final raw = p.getString('act_hist');
    if (raw != null) {
      try {
        history = (jsonDecode(raw) as Map).map((k, v) => MapEntry(k.toString(), (v as num).toInt()));
      } catch (_) {
        history = {};
      }
    }
    if (_date == _dayKey(DateTime.now())) {
      todaySteps.value = _offset + max(0, _lastTotal - _baseTotal);
    }
    _loaded = true;
  }

  Future<void> _save({bool force = false}) async {
    final now = DateTime.now();
    if (!force && now.difference(_lastSave).inSeconds < 5) return;
    _lastSave = now;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('act_date', _date);
      await p.setInt('act_base', _baseTotal);
      await p.setInt('act_offset', _offset);
      await p.setInt('act_last', _lastTotal);
      await p.setString('act_hist', jsonEncode(history));
    } catch (_) {}
  }

  /// Démarre au lancement de l'application si le suivi a déjà été activé.
  Future<void> startIfEnabled() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (p.getBool('act_enabled') != true) return;
      if (!await Permission.activityRecognition.isGranted) return;
      await start();
    } catch (_) {}
  }

  Future<void> start() async {
    if (_started) return;
    await _load();
    final granted = await Permission.activityRecognition.request();
    if (!granted.isGranted) {
      status.value = 'Autorise « Activité physique » dans les permissions pour compter tes pas.';
      return;
    }
    _started = true;
    status.value = null;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('act_enabled', true);
      _sub = Pedometer.stepCountStream.listen(
        _onStep,
        onError: (Object e) => status.value = 'Capteur de pas indisponible sur ce téléphone.',
      );
    } catch (_) {
      status.value = 'Capteur de pas indisponible sur ce téléphone.';
    }
  }

  void _onStep(StepCount e) {
    final total = e.steps.toInt();
    final today = _dayKey(DateTime.now());
    if (_date != today) {
      _date = today;
      _baseTotal = total;
      _offset = 0;
    } else if (total < _lastTotal) {
      // Le téléphone a redémarré : le compteur repart de zéro.
      _offset += max(0, _lastTotal - _baseTotal);
      _baseTotal = 0;
    }
    _lastTotal = total;
    final int steps = _offset + max(0, total - _baseTotal);
    history[today] = steps;
    if (history.length > 60) {
      final keys = history.keys.toList()..sort();
      for (final k in keys.take(history.length - 60)) {
        history.remove(k);
      }
    }
    todaySteps.value = steps;
    Gamification.instance.claim(steps, goal);
    _save();
    _maybeSync();
  }

  int get streak {
    var d = DateTime.now();
    if ((history[_dayKey(d)] ?? 0) < goal) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while ((history[_dayKey(d)] ?? 0) >= goal && n < 400) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  Future<void> setGoal(int value) async {
    goal = value;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('act_goal', value);
    } catch (_) {}
  }

  Future<void> setShare(bool value) async {
    share = value;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool('act_share', value);
    } catch (_) {}
    final social = Social.instance;
    try {
      if (value) {
        await syncNow();
      } else {
        await social.deleteDaily(_dayKey(DateTime.now()));
      }
    } catch (_) {}
  }

  Future<void> syncNow() async {
    if (!share || !Social.instance.signedIn) return;
    _lastSync = DateTime.now();
    await Social.instance.syncDaily(_dayKey(DateTime.now()), todaySteps.value);
  }

  void _maybeSync() {
    if (!share || !Social.instance.signedIn) return;
    if (DateTime.now().difference(_lastSync).inSeconds < 90) return;
    syncNow().catchError((Object _) {});
  }
}

extension SocialActivity on Social {
  Future<void> syncDaily(String dayKey, int steps) async {
    final id = uid;
    final profile = me;
    if (id == null || profile == null) return;
    final fields = <String, dynamic>{
      'uid': id,
      'date': dayKey,
      'steps': steps,
      'username': profile.username,
      'photoUrl': profile.photoUrl ?? '',
    };
    final mask = fields.keys.map((k) => 'updateMask.fieldPaths=$k').join('&');
    await _fs('PATCH', '$_fsBase/daily/${id}_$dayKey?$mask', body: {'fields': _encFields(fields)});
  }

  Future<void> deleteDaily(String dayKey) async {
    final id = uid;
    if (id == null) return;
    await _fs('DELETE', '$_fsBase/daily/${id}_$dayKey', allow404: true);
  }

  Future<List<LeaderEntry>> fetchLeaderboard({required bool week}) async {
    final now = DateTime.now();
    final startKey = week ? _dayKey(now.subtract(const Duration(days: 6))) : _dayKey(now);
    final d = await _fs('POST', '$_fsBase:runQuery', body: {
      'structuredQuery': {
        'from': [
          {'collectionId': 'daily'}
        ],
        'where': {
          'fieldFilter': {
            'field': {'fieldPath': 'date'},
            'op': 'GREATER_THAN_OR_EQUAL',
            'value': {'stringValue': startKey}
          }
        },
        'limit': 500,
      }
    });
    final totals = <String, LeaderEntry>{};
    if (d is List) {
      for (final row in d) {
        if (row is Map && row['document'] is Map) {
          final f = _decFields((row['document'] as Map)['fields'] as Map?);
          final u = (f['uid'] as String?) ?? '';
          if (u.isEmpty) continue;
          final photo = f['photoUrl'] as String?;
          final entry = totals.putIfAbsent(
            u,
            () => LeaderEntry(
              uid: u,
              username: (f['username'] as String?) ?? 'utilisateur',
              photo: (photo == null || photo.isEmpty) ? null : photo,
              steps: 0,
            ),
          );
          entry.steps += (f['steps'] as int?) ?? 0;
        }
      }
    }
    final list = totals.values.toList();
    list.sort((a, b) => b.steps.compareTo(a.steps));
    return list.take(30).toList();
  }
}

class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  final _t = ActivityTracker.instance;
  final _s = Social.instance;
  bool _week = false;
  bool _boardLoading = true;
  String? _boardError;
  List<LeaderEntry> _board = [];

  @override
  void initState() {
    super.initState();
    _t.start();
    _loadBoard();
  }

  Future<void> _loadBoard() async {
    try {
      final b = await _s.fetchLeaderboard(week: _week);
      if (!mounted) return;
      setState(() {
        _board = b;
        _boardError = null;
        _boardLoading = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _boardError = e.toString();
          _boardLoading = false;
        });
      }
    }
  }

  Future<void> _editGoal() async {
    var value = _t.goal.toDouble();
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Objectif quotidien'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${_fmt(value.round())} pas'),
              Slider(
                min: 3000,
                max: 20000,
                divisions: 34,
                value: value,
                onChanged: (v) => setLocal(() => value = v),
              ),
            ],
          ),
          actions: [
            FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
          ],
        ),
      ),
    );
    await _t.setGoal(value.round());
    if (mounted) setState(() {});
  }

  Future<void> _toggleShare(bool v) async {
    await _t.setShare(v);
    if (mounted) setState(() {});
    await _loadBoard();
  }

  Widget _stat(IconData icon, String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: _accent),
          const SizedBox(height: 4),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
        ],
      ),
    );
  }

  Widget _todayCard(int steps) {
    final progress = (steps / _t.goal).clamp(0.0, 1.0).toDouble();
    return Card(
      color: _surface,
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                const Text('Aujourd\'hui', style: TextStyle(fontWeight: FontWeight.w700)),
                const Spacer(),
                TextButton.icon(
                  onPressed: _editGoal,
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: Text('Objectif ${_fmt(_t.goal)}'),
                ),
              ],
            ),
            SizedBox(
              width: 190,
              height: 190,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  const SizedBox.expand(
                    child: CircularProgressIndicator(value: 1, strokeWidth: 12, color: Colors.white12),
                  ),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: progress),
                    duration: 700.ms,
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: value,
                        strokeWidth: 12,
                        color: _accent,
                        backgroundColor: Colors.transparent,
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: steps.toDouble()),
                        duration: 700.ms,
                        curve: Curves.easeOutCubic,
                        builder: (context, value, _) => Text(_fmt(value.round()),
                            style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800)),
                      ),
                      Text('${(progress * 100).round()} % de l\'objectif',
                          style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _stat(Icons.route_rounded, (steps * _kmPerStep).toStringAsFixed(2), 'km'),
                _stat(Icons.local_fire_department_rounded, (steps * _kcalPerStep).round().toString(), 'kcal'),
                _stat(Icons.bolt_rounded, '${_t.streak}', 'jours de série'),
              ],
            ),
            ValueListenableBuilder<String?>(
              valueListenable: _t.status,
              builder: (context, msg, _) => msg == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(msg,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.orangeAccent, fontSize: 12)),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _challengesCard(int steps) {
    final g = Gamification.instance;
    return ValueListenableBuilder<int>(
      valueListenable: g.points,
      builder: (context, pts, _) {
        final list = g.challenges(steps, _t.goal);
        return Card(
          color: _surface,
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('Défis du jour', style: TextStyle(fontWeight: FontWeight.w700)),
                    const Spacer(),
                    const Icon(Icons.star_rounded, color: Colors.amber, size: 18),
                    const SizedBox(width: 4),
                    Text('$pts pts G.A', style: const TextStyle(fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 10),
                for (final c in list)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              c.claimed
                                  ? Icons.check_circle_rounded
                                  : Icons.radio_button_unchecked_rounded,
                              size: 18,
                              color: c.claimed ? _accent : Colors.white38,
                            ),
                            const SizedBox(width: 8),
                            Expanded(child: Text(c.title)),
                            Text('+${c.reward}',
                                style: const TextStyle(color: _accent, fontWeight: FontWeight.w700)),
                          ],
                        ),
                        const SizedBox(height: 6),
                        LinearProgressIndicator(
                          value: c.progress,
                          minHeight: 4,
                          color: _accent,
                          backgroundColor: Colors.white12,
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 6),
                const Text(
                  'Les points G.A sont un jeu entre membres : ce ne sont pas des Sweatcoins.',
                  style: TextStyle(color: Colors.white38, fontSize: 11),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _weekCard() {
    final now = DateTime.now();
    final days = [for (var i = 6; i >= 0; i--) now.subtract(Duration(days: i))];
    final values = [for (final d in days) _t.history[_dayKey(d)] ?? 0];
    final top = max(_t.goal, values.fold<int>(0, max));
    const letters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    return Card(
      color: _surface,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Cette semaine', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            SizedBox(
              height: 130,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < days.length; i++)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Container(
                            width: 14,
                            height: 100 * values[i] / top + 2,
                            decoration: BoxDecoration(
                              color: values[i] >= _t.goal ? _accent : _accent.withValues(alpha: 0.45),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(letters[days[i].weekday - 1],
                              style: const TextStyle(color: Colors.white54, fontSize: 11)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _podium(List<LeaderEntry> top) {
    Widget column(LeaderEntry? e, int rank, double h) {
      if (e == null) return const Expanded(child: SizedBox());
      final mine = e.uid == _s.uid;
      final medal = rank == 1 ? Colors.amber : (rank == 2 ? Colors.blueGrey.shade200 : Colors.brown.shade300);
      return Expanded(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Stack(
              alignment: Alignment.topRight,
              children: [
                _Avatar(url: e.photo, name: e.username, radius: rank == 1 ? 34 : 26, ring: true)
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .scaleXY(
                      begin: 1,
                      end: rank == 1 ? 1.05 : 1.0,
                      duration: 1300.ms,
                      curve: Curves.easeInOut,
                    ),
                CircleAvatar(
                  radius: 10,
                  backgroundColor: medal,
                  child: Text('$rank',
                      style: const TextStyle(
                          fontSize: 11, color: Colors.black, fontWeight: FontWeight.w800)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(mine ? 'Toi' : e.username,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${_fmt(e.steps)} pas', style: const TextStyle(color: _accent, fontSize: 12)),
            Container(
              height: h,
              margin: const EdgeInsets.only(top: 8, left: 6, right: 6),
              decoration: BoxDecoration(
                color: _accent.withValues(alpha: 0.15),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              ),
            ),
          ],
        ),
      ).animate(delay: Duration(milliseconds: rank * 120))
          .fadeIn(duration: 350.ms)
          .slideY(begin: 0.18, end: 0, curve: Curves.easeOut);
    }

    return SizedBox(
      height: 230,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          column(top.length > 1 ? top[1] : null, 2, 40),
          column(top.isNotEmpty ? top[0] : null, 1, 70),
          column(top.length > 2 ? top[2] : null, 3, 24),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _loadBoard,
      child: ListView(
        children: [
          ValueListenableBuilder<int>(
            valueListenable: _t.todaySteps,
            builder: (context, steps, _) => Column(
              children: [_todayCard(steps), _challengesCard(steps)],
            ),
          ),
          _weekCard(),
          SwitchListTile(
            value: _t.share,
            onChanged: _toggleShare,
            title: const Text('Apparaître dans le classement'),
            subtitle: const Text(
                'Ton nombre de pas du jour devient visible des membres connectés. Désactivé par défaut.'),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                const Text('Classement', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                const Spacer(),
                ChoiceChip(
                  label: const Text('Aujourd\'hui'),
                  selected: !_week,
                  onSelected: (_) {
                    setState(() {
                      _week = false;
                      _boardLoading = true;
                    });
                    _loadBoard();
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('7 jours'),
                  selected: _week,
                  onSelected: (_) {
                    setState(() {
                      _week = true;
                      _boardLoading = true;
                    });
                    _loadBoard();
                  },
                ),
              ],
            ),
          ),
          if (_boardLoading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_boardError != null)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Text(_boardError!,
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.redAccent)),
            )
          else if (_board.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Personne dans le classement pour le moment.\nActive le partage pour apparaître le premier !',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white54),
              ),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: _podium(_board.take(3).toList()),
            ),
            for (var i = 3; i < _board.length; i++)
              ListTile(
                dense: true,
                leading: SizedBox(
                  width: 70,
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text('${i + 1}', style: const TextStyle(color: Colors.white54)),
                      ),
                      _Avatar(url: _board[i].photo, name: _board[i].username, radius: 16),
                    ],
                  ),
                ),
                title: Text(_board[i].uid == _s.uid ? 'Toi' : _board[i].username),
                trailing: Text('${_fmt(_board[i].steps)} pas',
                    style: const TextStyle(color: _accent, fontWeight: FontWeight.w700)),
              ).animate(delay: Duration(milliseconds: ((i - 3).clamp(0, 10)) * 50)).fadeIn(duration: 220.ms),
          ],
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Les pas viennent du capteur de ton téléphone et sont comptés à partir de la première ouverture de l\'application chaque jour. Le classement est un jeu entre membres : aucune récompense en Sweatcoin n\'est donnée par cette application.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white38, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}


// ---------------------------------------------------------------------------
// Abonnements
// ---------------------------------------------------------------------------
extension SocialFollow on Social {
  Future<void> refreshMe() async {
    final id = uid;
    if (id == null) return;
    me = await loadProfile(id);
  }

  Future<bool> isFollowing(String target) async {
    final id = uid;
    if (id == null) return false;
    final d = await _fs('GET', '$_fsBase/follows/${id}_$target', allow404: true);
    return d != null;
  }

  Future<void> setFollow(String target, bool follow) async {
    final id = uid;
    if (id == null) throw SocialException('Connexion requise.');
    if (id == target) return;
    final followName = '$_docsRoot/follows/${id}_$target';
    final writes = <Map<String, dynamic>>[
      if (follow)
        {
          'update': {
            'name': followName,
            'fields': _encFields({'follower': id, 'target': target, 'createdAt': '__now__'})
          },
          'currentDocument': {'exists': false},
        }
      else
        {
          'delete': followName,
          'currentDocument': {'exists': true},
        },
      {
        'transform': {
          'document': '$_docsRoot/profiles/$target',
          'fieldTransforms': [
            {
              'fieldPath': 'followersCount',
              'increment': {'integerValue': follow ? '1' : '-1'}
            }
          ]
        }
      },
      {
        'transform': {
          'document': '$_docsRoot/profiles/$id',
          'fieldTransforms': [
            {
              'fieldPath': 'followingCount',
              'increment': {'integerValue': follow ? '1' : '-1'}
            }
          ]
        }
      },
    ];
    await _fs('POST', '$_fsBase:commit', body: {'writes': writes});
  }

  Future<List<String>> fetchFollowingIds() async {
    final id = uid;
    if (id == null) return [];
    final d = await _fs('POST', '$_fsBase:runQuery', body: {
      'structuredQuery': {
        'from': [
          {'collectionId': 'follows'}
        ],
        'where': {
          'fieldFilter': {
            'field': {'fieldPath': 'follower'},
            'op': 'EQUAL',
            'value': {'stringValue': id}
          }
        },
        'limit': 100,
      }
    });
    final out = <String>[];
    if (d is List) {
      for (final row in d) {
        if (row is Map && row['document'] is Map) {
          final f = _decFields((row['document'] as Map)['fields'] as Map?);
          final t = f['target'] as String?;
          if (t != null && t.isNotEmpty) out.add(t);
        }
      }
    }
    return out;
  }

  /// Dernières publications des personnes suivies (5 par personne, 15 personnes max).
  Future<List<Post>> fetchFollowingPosts() async {
    final ids = (await fetchFollowingIds()).take(15).toList();
    final all = <Post>[];
    for (final userId in ids) {
      final d = await _fs('POST', '$_fsBase:runQuery', body: {
        'structuredQuery': {
          'from': [
            {'collectionId': 'posts'}
          ],
          'where': {
            'fieldFilter': {
              'field': {'fieldPath': 'uid'},
              'op': 'EQUAL',
              'value': {'stringValue': userId}
            }
          },
          'limit': 20,
        }
      });
      final posts = _postsFromQuery(d);
      posts.sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
      all.addAll(posts.take(5));
    }
    all.sort((a, b) => (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000)));
    final out = all.take(40).toList();
    await _loadLikes(out);
    return out;
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.posts, required this.followers, required this.following});
  final int posts;
  final int followers;
  final int following;

  Widget _cell(String value, String label) {
    return Expanded(
      child: Column(
        children: [
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
          Text(label, style: const TextStyle(color: Colors.white54, fontSize: 11)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _cell('$posts', 'publications'),
        _cell('$followers', 'abonnés'),
        _cell('$following', 'abonnements'),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Points G.A, défis du jour et badges (jeu local entre membres)
// ---------------------------------------------------------------------------
class Challenge {
  Challenge(this.id, this.title, this.progress, this.reward, this.done, this.claimed);
  final String id;
  final String title;
  final double progress;
  final int reward;
  final bool done;
  final bool claimed;
}

class Gamification {
  Gamification._();
  static final instance = Gamification._();

  final ValueNotifier<int> points = ValueNotifier<int>(0);
  String _date = '';
  bool _posted = false;
  bool _messaged = false;
  Set<String> _claimed = <String>{};
  bool _loaded = false;

  void _rollDay() {
    final today = _dayKey(DateTime.now());
    if (_date != today) {
      _date = today;
      _posted = false;
      _messaged = false;
      _claimed = <String>{};
    }
  }

  Future<void> load() async {
    if (_loaded) return;
    try {
      final p = await SharedPreferences.getInstance();
      points.value = p.getInt('g_points') ?? 0;
      _date = p.getString('g_date') ?? '';
      _posted = p.getBool('g_posted') ?? false;
      _messaged = p.getBool('g_msg') ?? false;
      _claimed = (p.getStringList('g_claimed') ?? <String>[]).toSet();
    } catch (_) {}
    _rollDay();
    _loaded = true;
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('g_points', points.value);
      await p.setString('g_date', _date);
      await p.setBool('g_posted', _posted);
      await p.setBool('g_msg', _messaged);
      await p.setStringList('g_claimed', _claimed.toList());
    } catch (_) {}
  }

  Future<void> markPosted() async {
    await load();
    _rollDay();
    _posted = true;
    await _save();
  }

  Future<void> markMessaged() async {
    await load();
    _rollDay();
    _messaged = true;
    await _save();
  }

  List<Challenge> challenges(int steps, int goal) {
    _rollDay();
    Challenge make(String id, String title, double ratio, int reward) {
      final done = ratio >= 1.0;
      return Challenge(id, title, ratio.clamp(0.0, 1.0).toDouble(), reward, done, _claimed.contains(id));
    }

    return [
      make('walk5k', 'Marcher 5 000 pas', steps / 5000, 20),
      make('goal', 'Atteindre ton objectif de pas', steps / goal, 30),
      make('post', 'Publier une photo', _posted ? 1.0 : 0.0, 15),
      make('msg', 'Écrire à un membre', _messaged ? 1.0 : 0.0, 10),
    ];
  }

  /// Ajoute les points des défis terminés (une seule fois par défi et par jour).
  Future<void> claim(int steps, int goal) async {
    await load();
    var gained = 0;
    for (final c in challenges(steps, goal)) {
      if (c.done && !c.claimed) {
        _claimed.add(c.id);
        gained += c.reward;
      }
    }
    if (gained > 0) {
      points.value += gained;
      await _save();
    }
  }
}

class BadgeInfo {
  const BadgeInfo(this.icon, this.label, this.unlocked);
  final IconData icon;
  final String label;
  final bool unlocked;
}

List<BadgeInfo> computeBadges({required int followers, required int posts}) {
  final t = ActivityTracker.instance;
  var maxSteps = 0;
  for (final v in t.history.values) {
    if (v > maxSteps) maxSteps = v;
  }
  return [
    BadgeInfo(Icons.directions_walk_rounded, 'Premiers pas', maxSteps >= 1000),
    BadgeInfo(Icons.emoji_events_rounded, '10 000 pas', maxSteps >= 10000),
    BadgeInfo(Icons.bolt_rounded, 'Série de 3 jours', t.streak >= 3),
    BadgeInfo(Icons.local_fire_department_rounded, 'Série de 7 jours', t.streak >= 7),
    BadgeInfo(Icons.photo_camera_rounded, 'Photographe', posts >= 1),
    BadgeInfo(Icons.groups_rounded, '10 abonnés', followers >= 10),
    BadgeInfo(Icons.star_rounded, '100 points G.A', Gamification.instance.points.value >= 100),
  ];
}

Widget _badgesWrap(List<BadgeInfo> badges) {
  return Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final b in badges)
        Chip(
          avatar: Icon(b.icon, size: 18, color: b.unlocked ? _accent : Colors.white24),
          label: Text(b.label,
              style: TextStyle(fontSize: 12, color: b.unlocked ? null : Colors.white38)),
          side: BorderSide(color: b.unlocked ? _accent : Colors.white12),
          visualDensity: VisualDensity.compact,
        ),
    ],
  );
}
