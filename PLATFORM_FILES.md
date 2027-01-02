The Android platform files are checked in. To add another Flutter platform,
run `flutter create .` from the repository root. Firebase configuration is not
required by this app.
The repository intentionally does not include generated Firebase identifiers or secrets.


## v6.5 Phase 2 — Reels
- Dépendance `video_player` ajoutée.
- Le flux Reels vertical utilise `videoUrl` dans Firestore `reels`.
- Vérifier le support Android/iOS et les codecs avec des vidéos de test.
