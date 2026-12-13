# Gaya Amrouche — Sweatcoin

Flutter landing app for Gaya Amrouche's Sweatcoin community. It includes a
responsive home page, community sections, FAQ, social links, and a switchable
holiday color theme.

## Run

Requires Flutter and Dart. From the repository root, run:

```sh
flutter pub get
flutter run
```

External links use the platform's installed browser or app. Community counts
and review publishing are not connected to a backend.

## Static website

The matching static site lives in `assets/site/` and includes the home page, about,
content, community demo, 404, and private admin/data placeholder pages. Firebase
Hosting publishes this same directory, which is also bundled in the Android app:
Open the globe icon or choose a page from the app menu to browse it in-app.

```sh
npx firebase-tools deploy --only hosting
```

The community page and the admin content/moderation tools are local
demonstrations; their data is stored only on the current device and is not
published to other visitors. Shared administration and chat require a properly
authorized backend. No visitor location, fingerprint, or IP tracking is enabled.
