//! Serveur de l'agent IA (Rust / Axum).
//! L'application Flutter envoie les messages + le jeton Firebase de l'admin.
//! La clé Anthropic reste ICI, jamais sur le téléphone.

mod agent;
mod firestore;

use std::{sync::Arc, time::Duration};

use axum::{
    extract::State,
    http::{HeaderMap, StatusCode},
    routing::{get, post},
    Json, Router,
};
use serde::Deserialize;
use serde_json::{json, Value};
use tokio::sync::Semaphore;

#[derive(Clone)]
struct AppState {
    http: reqwest::Client,
    anthropic_key: String,
    firebase_key: String,
    project: String,
    model: String,
    permits: Arc<Semaphore>,
}

#[derive(Deserialize)]
struct Msg {
    role: String,
    content: String,
}

#[derive(Deserialize)]
struct AgentReq {
    messages: Vec<Msg>,
}

fn env(name: &str) -> String {
    std::env::var(name).unwrap_or_else(|_| panic!("variable d'environnement manquante : {name}"))
}

fn err(code: StatusCode, msg: &str) -> (StatusCode, Json<Value>) {
    (code, Json(json!({ "error": msg })))
}

fn bearer(h: &HeaderMap) -> Option<String> {
    h.get("authorization")?
        .to_str()
        .ok()?
        .strip_prefix("Bearer ")
        .map(|s| s.to_string())
}

/// Vérifie le jeton auprès de Firebase et retourne l'UID.
async fn lookup_uid(st: &AppState, token: &str) -> Result<String, String> {
    let url = format!(
        "https://identitytoolkit.googleapis.com/v1/accounts:lookup?key={}",
        st.firebase_key
    );
    let res = st
        .http
        .post(url)
        .json(&json!({ "idToken": token }))
        .send()
        .await
        .map_err(|e| e.to_string())?;
    if !res.status().is_success() {
        return Err("jeton refusé".to_string());
    }
    let data: Value = res.json().await.map_err(|e| e.to_string())?;
    data.pointer("/users/0/localId")
        .and_then(|v| v.as_str())
        .map(|s| s.to_string())
        .ok_or_else(|| "uid introuvable".to_string())
}

/// Admin = le document /admins/{uid} existe (lu avec le jeton de l'utilisateur).
async fn is_admin(st: &AppState, token: &str, uid: &str) -> bool {
    if !firestore::valid_segment(uid) {
        return false;
    }
    let url = format!(
        "https://firestore.googleapis.com/v1/projects/{}/databases/(default)/documents/admins/{}",
        st.project, uid
    );
    match st.http.get(url).bearer_auth(token).send().await {
        Ok(r) => r.status().is_success(),
        Err(_) => false,
    }
}

async fn health() -> &'static str {
    "ok"
}

async fn agent_route(
    State(st): State<AppState>,
    headers: HeaderMap,
    Json(req): Json<AgentReq>,
) -> (StatusCode, Json<Value>) {
    let _permit = match st.permits.try_acquire() {
        Ok(p) => p,
        Err(_) => return err(StatusCode::TOO_MANY_REQUESTS, "Trop de requêtes, réessaie."),
    };

    let token = match bearer(&headers) {
        Some(t) => t,
        None => return err(StatusCode::UNAUTHORIZED, "Connexion requise"),
    };
    let uid = match lookup_uid(&st, &token).await {
        Ok(u) => u,
        Err(_) => return err(StatusCode::UNAUTHORIZED, "Session invalide"),
    };
    if !is_admin(&st, &token, &uid).await {
        return err(StatusCode::FORBIDDEN, "Réservé aux admins");
    }

    if req.messages.is_empty() || req.messages.len() > 30 {
        return err(StatusCode::BAD_REQUEST, "Messages invalides");
    }
    let mut history: Vec<(String, String)> = Vec::new();
    for m in &req.messages {
        let role_ok = m.role == "user" || m.role == "assistant";
        if !role_ok || m.content.is_empty() || m.content.chars().count() > 4000 {
            return err(StatusCode::BAD_REQUEST, "Message invalide");
        }
        history.push((m.role.clone(), m.content.clone()));
    }
    if history.last().map(|m| m.0.as_str()) != Some("user") {
        return err(StatusCode::BAD_REQUEST, "Le dernier message doit venir de l'utilisateur");
    }

    let agent = agent::Agent {
        http: st.http.clone(),
        token,
        project: st.project.clone(),
        anthropic_key: st.anthropic_key.clone(),
        model: st.model.clone(),
    };
    match agent.run(history).await {
        Ok((reply, actions)) => (StatusCode::OK, Json(json!({ "reply": reply, "actions": actions }))),
        Err(e) => err(StatusCode::BAD_GATEWAY, &e),
    }
}

#[tokio::main]
async fn main() {
    let state = AppState {
        http: reqwest::Client::builder()
            .timeout(Duration::from_secs(120))
            .build()
            .expect("client HTTP"),
        anthropic_key: env("ANTHROPIC_API_KEY"),
        firebase_key: env("FIREBASE_API_KEY"),
        project: std::env::var("FIREBASE_PROJECT_ID")
            .unwrap_or_else(|_| "studio-5553771360-90dbe".to_string()),
        model: std::env::var("MODEL").unwrap_or_else(|_| "claude-sonnet-5-5".to_string()),
        permits: Arc::new(Semaphore::new(4)),
    };

    let app = Router::new()
        .route("/health", get(health))
        .route("/agent", post(agent_route))
        .with_state(state);

    let port = std::env::var("PORT").unwrap_or_else(|_| "8080".to_string());
    let listener = tokio::net::TcpListener::bind(format!("0.0.0.0:{port}"))
        .await
        .expect("impossible d'ouvrir le port");
    println!("agent-server prêt sur le port {port}");
    axum::serve(listener, app).await.expect("serveur arrêté");
}
