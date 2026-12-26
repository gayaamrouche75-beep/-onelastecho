## v5.2 — Design animé + règles corrigées
- `firestore.rules` est maintenant la version corrigée (admin ne peut pas se créer de droits sur
  `admins/*`, plus la collection `follows` avec l'exception de compteur sur `/profiles/{uid}`).
- Mouvement ajouté avec `flutter_animate` : titre qui scintille, publications du fil qui entrent en
  fondu/glissement en cascade, anneau et compteur de pas animés en douceur, podium et classement qui
  apparaissent en cascade, pulsation sur le bouton « Ta story », bulles de l'agent admin qui glissent
  à l'apparition.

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

## v3.0 — Activité et classement
Onglet « Activité » de la communauté : pas du jour (anneau d'objectif), distance, calories,
série de jours, graphique de la semaine, classement du jour / des 7 derniers jours
(partage facultatif, désactivé par défaut). Nouvelle règle Firestore : `daily`.
Nouvelle permission Android : Activité physique (capteur de pas).

## v2.3 — Gaya Club
Nouveau nom : **Gaya Club**. Inscription renforcée (confirmation du mot de passe,
nom d'utilisateur unique, conditions, e-mail de vérification, œil pour voir le mot de
passe). Messages : photos, messages non lus (pastille + badge), suppression d'un message
(appui long), « vu ». Règles Firestore mises à jour (`firestore.rules`).

## v2.2
Stories (24 h) en haut du fil, scroll infini, images en cache, transitions façon iOS,
glisser vers le bas pour actualiser les pages du site. Nouvelle règle Firestore : `stories`.

## v2.0 / v2.1 — Communauté (comme Instagram)
Onglet « Communauté » : inscription / connexion, profil avec photo, fil de photos,
likes (double-tap), commentaires, partage. Code : `lib/social.dart`.

À faire une seule fois :
1. Firebase → Authentication → Méthode de connexion → activer **E-mail/Mot de passe**.
2. `lib/social.dart` : renseigner `_cloudName` et `_uploadPreset` (Cloudinary, cherche
   « CLOUDINARY » dans le fichier chat.html de ton site). Le preset doit être « unsigned ».
3. Déployer les règles : `firebase deploy --only firestore:rules` (fichier `firestore.rules`).
Messages privés, recherche de personnes et profils des autres : inclus (v2.1).
Les messages sont actualisés toutes les 4 secondes (pas de temps réel en REST).

## v1.9 — look Instagram
Barre du haut (recherche, ♡ enregistrer, messages), barre du bas en icônes (retoucher l'onglet actif = haut de page), profil et « À la une » dans le menu.

## Agent IA admin (menu « Plus » → Administration)
Connexion e-mail/mot de passe Firebase, puis deux modes :
1. **Clé API Anthropic** saisie dans l'app (chiffrée sur le téléphone) — aucun serveur.
2. **URL du serveur Rust** — la clé reste sur le serveur (recommandé).
L'agent lit/crée/modifie/supprime dans Firestore avec TON jeton : les règles font foi.

## Compiler l'APK
`git push origin main` puis GitHub → Actions → « Build APK » → télécharger l'artefact.
