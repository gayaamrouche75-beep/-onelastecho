# G.A Community v6.5 — Phase 2 : G.A Reels

## Nouveautés de cette phase
- Ajout d'un onglet Reels dans la navigation principale.
- Flux vidéo vertical avec lecture en boucle et pause/reprise au toucher.
- Chargement des vidéos depuis la collection Firestore `reels`.
- Formulaire de publication par URL HTTPS de vidéo MP4 ou Cloudinary.
- Contrôle de création/édition/suppression propriétaire dans `firestore.rules`.

## Format Firestore `reels`
Chaque document contient `uid`, `username`, `videoUrl`, `caption` et `createdAt`.
Les règles Firestore doivent être déployées pour autoriser la lecture aux utilisateurs connectés et la création par le propriétaire.

## Limites connues
- Cette phase ne contient pas encore d'upload vidéo depuis la galerie : la publication se fait par URL HTTPS hébergée.
- Le flux ne comporte pas encore de likes, commentaires, partage, signalement ou recommandations.
- La lecture vidéo dépend de l'accessibilité et du format de l'URL fournie.
- Flutter SDK n'était pas disponible dans l'environnement de préparation : exécuter `flutter pub get`, `flutter analyze` et un build Android avant déploiement.

## Installation / vérification
```bash
flutter pub get
flutter analyze
flutter build apk --debug
```

Avant publication, tester avec deux comptes et vérifier les règles dans le projet Firebase de test.


## Phase 3 — interactions Reels

- Ajout/retrait d'un J'aime par utilisateur dans `reels/{reelId}/likes/{uid}`.
- Commentaires dans `reels/{reelId}/comments/{commentId}` avec validation Firestore.
- Partage natif du lien vidéo via `share_plus`.
- Suivre/ne plus suivre le créateur via la collection `follows` existante.
- Les règles Firestore ajoutent des permissions dédiées aux sous-collections likes et comments des Reels. Les règles globales des Reels restent inchangées.

Déployer `firestore.rules` dans Firebase avant de tester ces interactions. Les compteurs affichés dans l'interface sont calculés localement pour cette phase ; aucun compteur global dénormalisé n'est modifié. Les notifications push et l'upload vidéo natif restent à intégrer dans une phase ultérieure.
