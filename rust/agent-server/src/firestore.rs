//! Conversion JSON <-> format Firestore REST, et validation des chemins.

use serde_json::{json, Map, Value};

pub fn valid_segment(s: &str) -> bool {
    !s.is_empty()
        && s.len() <= 100
        && s.chars().all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-')
}

pub fn valid_field(k: &str) -> bool {
    let mut chars = k.chars();
    match chars.next() {
        Some(c) if c.is_ascii_alphabetic() || c == '_' => {
            chars.all(|c| c.is_ascii_alphanumeric() || c == '_')
        }
        _ => false,
    }
}

/// `doc = true` : le chemin doit désigner un document (nombre pair de segments),
/// sinon une collection (nombre impair).
pub fn check_path(path: &str, doc: bool) -> Result<String, String> {
    let p = path.trim_matches('/');
    let parts: Vec<&str> = p.split('/').collect();
    if parts.iter().any(|s| !valid_segment(s)) {
        return Err(format!("chemin invalide : {path}"));
    }
    let odd = parts.len() % 2 == 1;
    if doc && odd {
        return Err(format!("\"{path}\" est une collection, pas un document"));
    }
    if !doc && !odd {
        return Err(format!("\"{path}\" est un document, pas une collection"));
    }
    Ok(p.to_string())
}

fn now_iso() -> String {
    chrono::Utc::now().to_rfc3339_opts(chrono::SecondsFormat::Millis, true)
}

pub fn to_fs(v: &Value) -> Value {
    match v {
        Value::Null => json!({ "nullValue": null }),
        Value::Bool(b) => json!({ "booleanValue": b }),
        Value::Number(n) => {
            if let Some(i) = n.as_i64() {
                json!({ "integerValue": i.to_string() })
            } else {
                json!({ "doubleValue": n.as_f64().unwrap_or(0.0) })
            }
        }
        Value::String(s) => {
            if s == "__now__" {
                json!({ "timestampValue": now_iso() })
            } else {
                json!({ "stringValue": s })
            }
        }
        Value::Array(a) => {
            let values: Vec<Value> = a.iter().map(to_fs).collect();
            json!({ "arrayValue": { "values": values } })
        }
        Value::Object(o) => json!({ "mapValue": { "fields": fields_to_fs(o) } }),
    }
}

pub fn fields_to_fs(o: &Map<String, Value>) -> Value {
    let mut m = Map::new();
    for (k, v) in o {
        m.insert(k.clone(), to_fs(v));
    }
    Value::Object(m)
}

pub fn from_fs(v: &Value) -> Value {
    let o = match v.as_object() {
        Some(o) => o,
        None => return Value::Null,
    };
    if let Some(s) = o.get("stringValue") {
        return s.clone();
    }
    if let Some(i) = o.get("integerValue") {
        return i
            .as_str()
            .and_then(|s| s.parse::<i64>().ok())
            .map(Value::from)
            .unwrap_or(Value::Null);
    }
    for k in ["doubleValue", "booleanValue", "timestampValue", "referenceValue"] {
        if let Some(x) = o.get(k) {
            return x.clone();
        }
    }
    if let Some(a) = o.get("arrayValue") {
        let vals = a
            .get("values")
            .and_then(|x| x.as_array())
            .cloned()
            .unwrap_or_default();
        return Value::Array(vals.iter().map(from_fs).collect());
    }
    if let Some(m) = o.get("mapValue") {
        let fields = m
            .get("fields")
            .and_then(|x| x.as_object())
            .cloned()
            .unwrap_or_default();
        return fields_from_fs(&fields);
    }
    Value::Null
}

pub fn fields_from_fs(f: &Map<String, Value>) -> Value {
    let mut m = Map::new();
    for (k, v) in f {
        m.insert(k.clone(), from_fs(v));
    }
    Value::Object(m)
}

/// Document Firestore -> { "path": "...", champs... }
pub fn decode_doc(d: &Value) -> Value {
    let name = d.get("name").and_then(|n| n.as_str()).unwrap_or("");
    let path = name.split("/documents/").last().unwrap_or("").to_string();
    let mut out = Map::new();
    out.insert("path".to_string(), Value::String(path));
    if let Some(f) = d.get("fields").and_then(|f| f.as_object()) {
        if let Value::Object(m) = fields_from_fs(f) {
            for (k, v) in m {
                out.insert(k, v);
            }
        }
    }
    Value::Object(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn chemins_valides_et_invalides() {
        assert_eq!(check_path("content", false).unwrap(), "content");
        assert_eq!(check_path("/chat_groups/g1/messages/", false).unwrap(), "chat_groups/g1/messages");
        assert!(check_path("content/abc", true).is_ok());
        assert!(check_path("content", true).is_err());
        assert!(check_path("content/abc", false).is_err());
        assert!(check_path("../admins", false).is_err());
        assert!(check_path("a b", false).is_err());
        assert!(check_path("", false).is_err());
    }

    #[test]
    fn noms_de_champs() {
        assert!(valid_field("likes"));
        assert!(valid_field("_x1"));
        assert!(!valid_field("1abc"));
        assert!(!valid_field("a.b"));
        assert!(!valid_field(""));
    }

    #[test]
    fn aller_retour_firestore() {
        let v = json!({
            "name": "Gaya",
            "likes": 3,
            "ratio": 1.5,
            "ok": true,
            "tags": ["a", "b"],
            "meta": { "n": 1 },
            "nothing": null
        });
        let fs = to_fs(&v);
        let fields = fs["mapValue"]["fields"].as_object().unwrap().clone();
        assert_eq!(fields["likes"], json!({ "integerValue": "3" }));
        assert_eq!(from_fs(&fs), v);
    }

    #[test]
    fn date_speciale() {
        let fs = to_fs(&json!("__now__"));
        assert!(fs.get("timestampValue").is_some());
    }

    #[test]
    fn decode_document() {
        let d = json!({
            "name": "projects/p/databases/(default)/documents/content/abc",
            "fields": { "title": { "stringValue": "Salut" } }
        });
        let out = decode_doc(&d);
        assert_eq!(out["path"], "content/abc");
        assert_eq!(out["title"], "Salut");
    }
}
