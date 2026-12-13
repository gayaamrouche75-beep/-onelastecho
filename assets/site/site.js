const toggle = document.querySelector(".menu-toggle");
const nav = document.querySelector(".nav-links");
toggle?.addEventListener("click", () => {
  const isOpen = nav.classList.toggle("open");
  toggle.setAttribute("aria-expanded", String(isOpen));
});

document.querySelectorAll("[data-local-form]").forEach((form) => {
  form.addEventListener("submit", (event) => {
    event.preventDefault();
    const status = form.querySelector("[role=status]");
    if (status) status.textContent = "Merci ! Cette démonstration n’envoie pas de données.";
    form.reset();
  });
});

const chatForm = document.querySelector("#chatForm");
if (chatForm) {
  const log = document.querySelector("#chatLog");
  const status = document.querySelector("#chatStatus");
  const key = "gaya-community-chat-demo";
  let storage;
  let messages = [];
  try {
    storage = window.localStorage;
    messages = JSON.parse(storage.getItem(key) || "[]");
    if (!Array.isArray(messages)) messages = [];
  } catch {
    storage = null;
    messages = [];
  }
  const render = () => {
    log.replaceChildren();
    if (!messages.length) {
      const empty = document.createElement("p");
      empty.className = "muted";
      empty.textContent = "Aucun message pour le moment.";
      log.append(empty);
    }
    for (const message of messages.slice(-50)) {
      const item = document.createElement("div");
      item.className = "chat-message";
      const author = document.createElement("strong");
      author.textContent = `${message.name}: `;
      item.append(author, document.createTextNode(message.text));
      log.append(item);
    }
    log.scrollTop = log.scrollHeight;
  };
  render();
  chatForm.addEventListener("submit", (event) => {
    event.preventDefault();
    const name = chatForm.elements.name.value.trim().slice(0, 20);
    const text = chatForm.elements.message.value.trim().slice(0, 500);
    if (!name || !text) return;
    let blocked = [];
    try {
      blocked = JSON.parse(storage?.getItem("gaya-community-hidden-pseudos") || "[]");
    } catch {
      blocked = [];
    }
    if (Array.isArray(blocked) && blocked.some((entry) => entry.toLowerCase() === name.toLowerCase())) {
      status.textContent = "Ce pseudo ne peut pas publier dans cette démonstration locale.";
      return;
    }
    messages.push({ name, text });
    messages = messages.slice(-50);
    try {
      storage?.setItem(key, JSON.stringify(messages));
    } catch {
      status.textContent = "Le stockage local est indisponible sur cet appareil.";
    }
    chatForm.elements.message.value = "";
    render();
  });
}

const localStore = {
  get(key, fallback) {
    try {
      const value = window.localStorage.getItem(key);
      return value === null ? fallback : JSON.parse(value);
    } catch {
      return fallback;
    }
  },
  set(key, value) {
    try {
      window.localStorage.setItem(key, JSON.stringify(value));
      return true;
    } catch {
      return false;
    }
  },
  remove(key) {
    try {
      window.localStorage.removeItem(key);
      return true;
    } catch {
      return false;
    }
  },
};

const CONTENT_KEY = "gaya-site-content";
const SETTINGS_KEY = "gaya-site-settings";
const ANNOUNCEMENT_KEY = "gaya-site-announcement";
const CHAT_KEY = "gaya-community-chat-demo";
const BANS_KEY = "gaya-community-hidden-pseudos";
const defaultSettings = {
  goal: 1000,
  referral: "https://swcapp.com/i/gayaamrouche76006351605",
  instagram: "https://www.instagram.com/amrouche_gaya",
};

const adminTabs = document.querySelectorAll("[data-admin-tab]");
if (adminTabs.length) {
  const views = document.querySelectorAll("[data-admin-view]");
  const openTab = (name) => {
    adminTabs.forEach((tab) => tab.classList.toggle("active", tab.dataset.adminTab === name));
    views.forEach((view) => view.classList.toggle("hidden", view.dataset.adminView !== name));
  };
  adminTabs.forEach((tab) => tab.addEventListener("click", () => openTab(tab.dataset.adminTab)));
  document.querySelectorAll("[data-open-tab]").forEach((button) => {
    button.addEventListener("click", () => openTab(button.dataset.openTab));
  });

  const contents = () => {
    const stored = localStore.get(CONTENT_KEY, []);
    return Array.isArray(stored) ? stored.filter((item) => item && typeof item.title === "string") : [];
  };
  const renderAdminContents = () => {
    const list = document.querySelector("#contentList");
    const items = contents();
    document.querySelector("#adminContentCount").textContent = String(items.length);
    list.replaceChildren();
    if (!items.length) {
      const empty = document.createElement("p");
      empty.className = "muted";
      empty.textContent = "Aucun contenu ajouté.";
      list.append(empty);
    }
    for (const item of items) {
      const row = document.createElement("div");
      row.className = "admin-row";
      const description = document.createElement("div");
      const title = document.createElement("strong");
      title.textContent = `${item.icon || "✦"} ${item.title}`;
      const summary = document.createElement("p");
      summary.textContent = item.description || "";
      description.append(title, summary);
      const actions = document.createElement("div");
      actions.className = "admin-row-actions";
      const edit = document.createElement("button");
      edit.type = "button";
      edit.textContent = "Modifier";
      edit.addEventListener("click", () => {
        const form = document.querySelector("#contentForm");
        form.elements.id.value = item.id;
        form.elements.title.value = item.title;
        form.elements.description.value = item.description || "";
        form.elements.icon.value = item.icon || "✨";
        form.elements.image.value = item.image || "";
        form.scrollIntoView({ behavior: "smooth" });
      });
      const remove = document.createElement("button");
      remove.type = "button";
      remove.className = "danger";
      remove.textContent = "Supprimer";
      remove.addEventListener("click", () => {
        if (!window.confirm(`Supprimer « ${item.title} » de cet appareil ?`)) return;
        if (!localStore.set(CONTENT_KEY, contents().filter((entry) => entry.id !== item.id))) {
          document.querySelector("#contentStatus").textContent = "Stockage local indisponible.";
          return;
        }
        renderAdminContents();
      });
      actions.append(edit, remove);
      row.append(description, actions);
      list.append(row);
    }
  };

  const contentForm = document.querySelector("#contentForm");
  contentForm.addEventListener("submit", (event) => {
    event.preventDefault();
    const values = new FormData(contentForm);
    const image = String(values.get("image") || "").trim();
    if (image) {
      try {
        if (new URL(image).protocol !== "https:") throw new Error("https required");
      } catch {
        document.querySelector("#contentStatus").textContent = "L’image doit utiliser une adresse HTTPS valide.";
        return;
      }
    }
    const item = {
      id: String(values.get("id") || `${Date.now()}-${Math.random().toString(36).slice(2, 8)}`),
      title: String(values.get("title") || "").trim(),
      description: String(values.get("description") || "").trim(),
      icon: String(values.get("icon") || "✨"),
      image,
    };
    const items = contents().filter((entry) => entry.id !== item.id);
    items.unshift(item);
    const status = document.querySelector("#contentStatus");
    status.textContent = localStore.set(CONTENT_KEY, items)
      ? "Contenu enregistré sur cet appareil."
      : "Impossible d’enregistrer : stockage local indisponible.";
    if (status.textContent.startsWith("Contenu")) {
      contentForm.reset();
      contentForm.elements.id.value = "";
      renderAdminContents();
    }
  });
  contentForm.addEventListener("reset", () => { contentForm.elements.id.value = ""; });

  const settingsForm = document.querySelector("#settingsForm");
  const settings = { ...defaultSettings, ...localStore.get(SETTINGS_KEY, {}) };
  settingsForm.elements.goal.value = String(settings.goal);
  settingsForm.elements.referral.value = settings.referral;
  settingsForm.elements.instagram.value = settings.instagram;
  settingsForm.addEventListener("submit", (event) => {
    event.preventDefault();
    const data = Object.fromEntries(new FormData(settingsForm));
    const value = {
      goal: Math.max(1, Math.min(10000000, Number(data.goal) || defaultSettings.goal)),
      referral: data.referral,
      instagram: data.instagram,
    };
    const status = document.querySelector("#settingsStatus");
    status.textContent = localStore.set(SETTINGS_KEY, value)
      ? "Paramètres enregistrés sur cet appareil."
      : "Impossible d’enregistrer les paramètres.";
    document.querySelector("#adminGoal").textContent = value.goal.toLocaleString("fr-FR");
  });

  const announcementForm = document.querySelector("#announcementForm");
  const announcement = localStore.get(ANNOUNCEMENT_KEY, { text: "", enabled: false });
  announcementForm.elements.text.value = announcement.text || "";
  announcementForm.elements.enabled.checked = Boolean(announcement.enabled);
  announcementForm.addEventListener("submit", (event) => {
    event.preventDefault();
    const value = {
      text: announcementForm.elements.text.value.trim(),
      enabled: announcementForm.elements.enabled.checked,
    };
    document.querySelector("#announcementStatus").textContent = localStore.set(ANNOUNCEMENT_KEY, value)
      ? "Annonce enregistrée sur cet appareil."
      : "Impossible d’enregistrer l’annonce.";
  });
  document.querySelector("#clearAnnouncement").addEventListener("click", () => {
    localStore.remove(ANNOUNCEMENT_KEY);
    announcementForm.reset();
    document.querySelector("#announcementStatus").textContent = "Annonce retirée de cet appareil.";
  });

  const messages = localStore.get(CHAT_KEY, []);
  document.querySelector("#adminMessageCount").textContent = String(Array.isArray(messages) ? messages.length : 0);
  document.querySelector("#adminGoal").textContent = Number(settings.goal).toLocaleString("fr-FR");
  renderAdminContents();
  document.querySelector("#exportAdminData").addEventListener("click", () => {
    const backup = {
      exportedAt: new Date().toISOString(),
      contents: contents(),
      settings: localStore.get(SETTINGS_KEY, defaultSettings),
      announcement: localStore.get(ANNOUNCEMENT_KEY, null),
    };
    const link = document.createElement("a");
    link.href = URL.createObjectURL(new Blob([JSON.stringify(backup, null, 2)], { type: "application/json" }));
    link.download = "gaya-site-backup.json";
    link.click();
    setTimeout(() => URL.revokeObjectURL(link.href), 1000);
  });
  document.querySelector("#resetAdminData").addEventListener("click", () => {
    if (!window.confirm("Réinitialiser les contenus et réglages locaux de cet appareil ?")) return;
    [CONTENT_KEY, SETTINGS_KEY, ANNOUNCEMENT_KEY].forEach((key) => localStore.remove(key));
    window.location.reload();
  });
}

const contentGrid = document.querySelector("#contentGrid");
if (contentGrid) {
  const entries = localStore.get(CONTENT_KEY, []);
  if (Array.isArray(entries) && entries.length) {
    contentGrid.replaceChildren();
    for (const entry of entries) {
      const card = document.createElement("article");
      card.className = "card";
      if (typeof entry.image === "string" && entry.image.startsWith("https://")) {
        const image = document.createElement("img");
        image.className = "content-image";
        image.src = entry.image;
        image.alt = "";
        image.loading = "lazy";
        card.append(image);
      } else {
        const art = document.createElement("div");
        art.className = "gallery-art";
        art.textContent = entry.icon || "✦";
        card.append(art);
      }
      const title = document.createElement("h2");
      title.textContent = entry.title;
      const description = document.createElement("p");
      description.className = "muted";
      description.textContent = entry.description || "";
      card.append(title, description);
      contentGrid.append(card);
    }
  }
}

const announcementHost = document.querySelector("#siteAnnouncement");
if (announcementHost) {
  const current = localStore.get(ANNOUNCEMENT_KEY, null);
  if (current?.enabled && typeof current.text === "string" && current.text.trim()) {
    const announcement = document.createElement("aside");
    announcement.className = "announcement wrap";
    announcement.textContent = current.text;
    announcementHost.append(announcement);
  }
}

const chatAdminList = document.querySelector("#moderationList");
if (chatAdminList) {
  let messages = localStore.get(CHAT_KEY, []);
  if (!Array.isArray(messages)) messages = [];
  const status = document.querySelector("#moderationStatus");
  const renderBans = () => {
    const list = document.querySelector("#banList");
    const blocked = localStore.get(BANS_KEY, []);
    list.replaceChildren();
    (Array.isArray(blocked) ? blocked : []).forEach((name, index) => {
      const row = document.createElement("div");
      row.className = "admin-row";
      const label = document.createElement("strong");
      label.textContent = name;
      const remove = document.createElement("button");
      remove.className = "danger";
      remove.textContent = "Débloquer";
      remove.addEventListener("click", () => {
        blocked.splice(index, 1);
        localStore.set(BANS_KEY, blocked);
        renderBans();
      });
      row.append(label, remove);
      list.append(row);
    });
  };
  const render = () => {
    chatAdminList.replaceChildren();
    document.querySelector("#moderationCount").textContent = `${messages.length} message(s) local(aux)`;
    if (!messages.length) {
      const empty = document.createElement("p");
      empty.className = "muted";
      empty.textContent = "Aucun message enregistré sur cet appareil.";
      chatAdminList.append(empty);
    }
    messages.forEach((message, index) => {
      const row = document.createElement("div");
      row.className = "admin-row";
      const text = document.createElement("div");
      const author = document.createElement("strong");
      author.textContent = message.name || "Anonyme";
      const body = document.createElement("p");
      body.textContent = message.text || "";
      text.append(author, body);
      const actions = document.createElement("div");
      actions.className = "admin-row-actions";
      const hide = document.createElement("button");
      hide.textContent = "Masquer pseudo";
      hide.addEventListener("click", () => {
        const blocked = localStore.get(BANS_KEY, []);
        const updated = Array.isArray(blocked) ? blocked : [];
        if (!updated.some((name) => name.toLowerCase() === String(message.name).toLowerCase())) {
          updated.push(String(message.name));
          localStore.set(BANS_KEY, updated);
          renderBans();
          status.textContent = "Pseudo masqué sur cet appareil.";
        }
      });
      const remove = document.createElement("button");
      remove.className = "danger";
      remove.textContent = "Supprimer";
      remove.addEventListener("click", () => {
        messages.splice(index, 1);
        localStore.set(CHAT_KEY, messages);
        render();
      });
      actions.append(hide, remove);
      row.append(text, actions);
      chatAdminList.append(row);
    });
  };
  document.querySelector("#banForm").addEventListener("submit", (event) => {
    event.preventDefault();
    const name = String(new FormData(event.currentTarget).get("name") || "").trim();
    const blocked = localStore.get(BANS_KEY, []);
    const updated = Array.isArray(blocked) ? blocked : [];
    if (!updated.some((entry) => entry.toLowerCase() === name.toLowerCase())) updated.push(name);
    status.textContent = localStore.set(BANS_KEY, updated) ? "Pseudo masqué localement." : "Impossible d’enregistrer.";
    event.currentTarget.reset();
    renderBans();
  });
  document.querySelector("#clearChat").addEventListener("click", () => {
    if (!window.confirm("Effacer tous les messages locaux de démonstration ?")) return;
    messages = [];
    localStore.set(CHAT_KEY, messages);
    render();
  });
  document.querySelector("#exportChat").addEventListener("click", () => {
    const link = document.createElement("a");
    link.href = URL.createObjectURL(new Blob([JSON.stringify(messages, null, 2)], { type: "application/json" }));
    link.download = "gaya-chat-demo.json";
    link.click();
    setTimeout(() => URL.revokeObjectURL(link.href), 1000);
  });
  render();
  renderBans();
}

const activeSettings = { ...defaultSettings, ...localStore.get(SETTINGS_KEY, {}) };
document.querySelectorAll(`a[href="${defaultSettings.referral}"]`).forEach((link) => {
  link.href = activeSettings.referral;
});
document.querySelectorAll(`a[href="${defaultSettings.instagram}"]`).forEach((link) => {
  link.href = activeSettings.instagram;
});
