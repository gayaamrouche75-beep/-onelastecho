# agent-server (Rust)

Serveur optionnel de l'agent IA. La clé Anthropic reste sur le serveur ; l'application
envoie seulement le jeton de connexion de l'admin. Firestore est appelé avec CE jeton :
les règles Firestore (admin = document /admins/{uid}) restent la barrière de sécurité.

## Variables d'environnement
- ANTHROPIC_API_KEY  (obligatoire, secret)
- FIREBASE_API_KEY   (obligatoire : la clé "apiKey" de la config Firebase du site)
- FIREBASE_PROJECT_ID (défaut : studio-5553771360-90dbe)
- MODEL (défaut : claude-sonnet-5-5), PORT (défaut : 8080)

## Tester en local
    cargo test
    ANTHROPIC_API_KEY=sk-ant-... FIREBASE_API_KEY=AIza... cargo run --release
    curl http://localhost:8080/health

## Déployer sur Google Cloud Run (facturation Google Cloud requise, palier gratuit large)
    gcloud run deploy agent-server --source . --region europe-west1 --allow-unauthenticated \
      --set-env-vars FIREBASE_API_KEY=AIza...,FIREBASE_PROJECT_ID=studio-5553771360-90dbe \
      --set-secrets ANTHROPIC_API_KEY=ANTHROPIC_API_KEY:latest

(--allow-unauthenticated est normal : l'accès est protégé par le jeton Firebase admin.)
Puis, dans l'application : Agent IA → icône clé → « URL du serveur » = l'adresse https://… donnée par Cloud Run.

## API
POST /agent   Authorization: Bearer <jeton Firebase>   {"messages":[{"role":"user","content":"..."}]}
→ {"reply":"...", "actions":["✔ list_documents testimonials", ...]}
