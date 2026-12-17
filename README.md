# Gaya Amrouche — application Android

**Flutter + Dart** (application) et **Rust** (serveur de l'agent IA, optionnel).

## Structure
- `lib/` — application Flutter/Dart : WebView du site, barre du bas, favoris, pubs AdMob,
  consentement RGPD, agent IA admin.
- `rust/agent-server/` — serveur Rust (Axum) : l'agent IA tourne côté serveur, la clé
  Anthropic ne quitte jamais le serveur. Voir `rust/agent-server/README.md`.
- `firestore.rules` — règles Firestore (admin = document `/admins/{UID}`).
- `app-ads.txt` — à publier aussi à la racine du site web.
- `.github/workflows/build.yml` — compile l'APK (arm64, léger).
- `.github/workflows/rust.yml` — teste et compile le serveur Rust (indépendant de l'APK).

## Agent IA admin (menu « Plus » → Administration)
Connexion e-mail/mot de passe Firebase, puis deux modes :
1. **Clé API Anthropic** saisie dans l'app (chiffrée sur le téléphone) — aucun serveur.
2. **URL du serveur Rust** — la clé reste sur le serveur (recommandé).
L'agent lit/crée/modifie/supprime dans Firestore avec TON jeton : les règles font foi.

## Compiler l'APK
`git push origin main` puis GitHub → Actions → « Build APK » → télécharger l'artefact.
