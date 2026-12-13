# Gaya Amrouche — Sweatcoin

Flutter app for Gaya Amrouche's Sweatcoin community. It opens the bundled,
responsive website in an in-app browser, including the home page, content
gallery, community demo, and local administration pages. The Android app uses
a custom G.A launcher icon and branded startup cover.

## Run

Requires Flutter and Dart. From the repository root, run:

```sh
flutter pub get
flutter run
```

External links use the platform's installed browser or app. Community counts
and review publishing are not connected to a backend.

## Static website

The static site lives in `assets/site/` and includes the home page, about,
content, community demo, and local administration pages. Firebase Hosting
publishes this same directory, which is also bundled in the Android app. The
app opens its home page directly; links between bundled pages stay in-app, and
external web links open in the device browser.

```sh
npx firebase-tools deploy --only hosting
```

The community page and admin content/moderation tools are local demonstrations;
their data is stored only on the current device and is not published to other
visitors. Android supports selecting local images for content. Shared
administration and chat require a properly authorized backend. No visitor
location, fingerprint, or IP tracking is enabled.

The original vector artwork for the app icon and startup cover is in
`assets/brand/`; Android launcher icon sizes are in
`android/app/src/main/res/mipmap-*`.
