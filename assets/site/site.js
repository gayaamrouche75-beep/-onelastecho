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

const inviteUrl = window.location.protocol === "file:"
  ? "https://studio-5553771360-90dbe.web.app/"
  : new URL("index.html", window.location.href).href;
const inviteMessage = "Rejoins la communauté de Gaya Amrouche et découvre Sweatcoin !";
const encodedInviteText = encodeURIComponent(`${inviteMessage} ${inviteUrl}`);
document.querySelectorAll("[data-invite-share]").forEach((button) => {
  button.addEventListener("click", async () => {
    try {
      if (window.AppActions?.postMessage) {
        window.AppActions.postMessage("shareInvite");
      } else if (navigator.share) {
        await navigator.share({
          title: "Gaya Amrouche — Sweatcoin",
          text: inviteMessage,
          url: inviteUrl,
        });
      } else {
        window.location.href = `mailto:?subject=${encodeURIComponent("Rejoins la communauté Gaya Amrouche")}&body=${encodedInviteText}`;
      }
    } catch (error) {
      if (error.name !== "AbortError") {
        const status = button.closest(".invite-panel")?.querySelector("[role=status]");
        if (status) status.textContent = "Le partage est indisponible sur cet appareil.";
      }
    }
  });
});
document.querySelectorAll("[data-invite-whatsapp]").forEach((link) => {
  link.href = `https://wa.me/?text=${encodedInviteText}`;
});
document.querySelectorAll("[data-invite-facebook]").forEach((link) => {
  link.href = `https://www.facebook.com/sharer/sharer.php?u=${encodeURIComponent(inviteUrl)}`;
});
document.querySelectorAll("[data-invite-copy]").forEach((button) => {
  button.addEventListener("click", async () => {
    const status = button.closest(".invite-panel")?.querySelector("[role=status]");
    try {
      await navigator.clipboard.writeText(inviteUrl);
      if (status) status.textContent = "Lien d’invitation copié.";
    } catch {
      if (status) status.textContent = "Copie indisponible. Utilise le bouton de partage.";
    }
  });
});

const chatForm = document.querySelector("#chatForm");
if (chatForm) {
  const log = document.querySelector("#chatLog");
  const status = document.querySelector("#chatStatus");
  const key = "gaya-community-chat-demo";
  const reactions = ["❤️", "🔥", "👏"];
  let storage;
  let messages = [];
  try {
    storage = window.localStorage;
    const storedMessages = JSON.parse(storage.getItem(key) || "[]");
    messages = Array.isArray(storedMessages)
      ? storedMessages.filter((message) =>
        message && typeof message.name === "string" && typeof message.text === "string")
      : [];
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
      const heading = document.createElement("div");
      heading.className = "chat-message-heading";
      const author = document.createElement("strong");
      author.textContent = message.name;
      const timestamp = document.createElement("time");
      const createdAt = Date.parse(message.createdAt || "");
      timestamp.textContent = Number.isFinite(createdAt)
        ? new Date(createdAt).toLocaleTimeString("fr-FR", { hour: "2-digit", minute: "2-digit" })
        : "";
      heading.append(author, timestamp);
      const body = document.createElement("p");
      body.className = "chat-message-body";
      body.textContent = message.text;
      const actions = document.createElement("div");
      actions.className = "chat-message-actions";
      const reply = document.createElement("button");
      reply.type = "button";
      reply.className = "chat-reply";
      reply.textContent = "Répondre";
      reply.addEventListener("click", () => {
        chatForm.elements.message.value = `@${message.name} `;
        chatForm.elements.message.focus();
      });
      actions.append(reply);
      for (const emoji of reactions) {
        const reactedBy = Array.isArray(message.reactions?.[emoji])
          ? message.reactions[emoji]
          : [];
        const reaction = document.createElement("button");
        reaction.type = "button";
        reaction.className = "chat-reaction";
        reaction.setAttribute("aria-pressed", String(reactedBy.includes(
          chatForm.elements.name.value.trim() || "Visiteur",
        )));
        reaction.textContent = `${emoji} ${reactedBy.length || ""}`;
        reaction.addEventListener("click", () => {
          if (!storage) {
            status.textContent = "Le stockage local est indisponible sur cet appareil.";
            return;
          }
          const currentName = chatForm.elements.name.value.trim().slice(0, 20) || "Visiteur";
          const users = Array.isArray(message.reactions?.[emoji])
            ? [...message.reactions[emoji]]
            : [];
          const existingIndex = users.indexOf(currentName);
          if (existingIndex >= 0) users.splice(existingIndex, 1);
          else users.push(currentName);
          message.reactions = { ...message.reactions, [emoji]: users };
          try {
            storage.setItem(key, JSON.stringify(messages));
            status.textContent = "";
            render();
          } catch {
            status.textContent = "Le stockage local est indisponible sur cet appareil.";
          }
        });
        actions.append(reaction);
      }
      item.append(heading, body, actions);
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
    if (!storage) {
      status.textContent = "Le stockage local est indisponible sur cet appareil.";
      return;
    }
    if (localStore.get(CHAT_LOCK_KEY, false) === true) {
      status.textContent = "Le chat local est temporairement verrouillé.";
      return;
    }
    let blocked = [];
    try {
      blocked = JSON.parse(storage?.getItem("gaya-community-hidden-pseudos") || "[]");
    } catch {
      blocked = [];
    }
    if (Array.isArray(blocked) && blocked.some((entry) => typeof entry === "string" && entry.toLowerCase() === name.toLowerCase())) {
      status.textContent = "Ce pseudo ne peut pas publier dans cette démonstration locale.";
      return;
    }
    const updatedMessages = [
      ...messages,
      {
        id: `${Date.now()}-${Math.random().toString(36).slice(2, 8)}`,
        name,
        text,
        createdAt: new Date().toISOString(),
        reactions: {},
      },
    ].slice(-50);
    try {
      storage.setItem(key, JSON.stringify(updatedMessages));
    } catch {
      status.textContent = "Le stockage local est indisponible sur cet appareil.";
      return;
    }
    messages = updatedMessages;
    chatForm.elements.message.value = "";
    status.textContent = "";
    render();
  });
  document.querySelectorAll("[data-chat-emoji]").forEach((button) => {
    button.addEventListener("click", () => {
      const input = chatForm.elements.message;
      const emoji = button.dataset.chatEmoji;
      input.value = `${input.value}${emoji}`;
      input.focus();
    });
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
const CHAT_LOCK_KEY = "gaya-community-chat-locked";
const defaultSettings = {
  goal: 1000,
  members: 0,
  referral: "https://swcapp.com/i/gayaamrouche76006351605",
  instagram: "https://www.instagram.com/amrouche_gaya",
  tiktok: "https://www.tiktok.com/@gayaamrouche23",
  youtube: "https://www.youtube.com/@GayaAmrouche",
  theme: "green",
};

function applySiteSettings(settings) {
  document.documentElement.dataset.theme = ["green", "gold", "blue"].includes(settings.theme)
    ? settings.theme
    : "green";
  const linkOverrides = [
    [defaultSettings.referral, settings.referral || defaultSettings.referral],
    [defaultSettings.instagram, settings.instagram || defaultSettings.instagram],
    [defaultSettings.tiktok, settings.tiktok || defaultSettings.tiktok],
    [defaultSettings.youtube, settings.youtube || defaultSettings.youtube],
  ];
  document.querySelectorAll("a[href]").forEach((link) => {
    const replacement = linkOverrides.find(([original]) => link.href === original);
    if (replacement) link.href = replacement[1];
  });
}

function validWebUrl(value) {
  try {
    const url = new URL(value);
    return url.protocol === "https:";
  } catch {
    return false;
  }
}

async function compressImage(file, { maxDimension = 1200, maxBytes = 700 * 1024 } = {}) {
  const bitmap = await createImageBitmap(file);
  const scale = Math.min(1, maxDimension / Math.max(bitmap.width, bitmap.height));
  const canvas = document.createElement("canvas");
  canvas.width = Math.max(1, Math.round(bitmap.width * scale));
  canvas.height = Math.max(1, Math.round(bitmap.height * scale));
  const context = canvas.getContext("2d");
  if (!context) {
    bitmap.close();
    throw new Error("IMAGE_PROCESSING_FAILED");
  }
  context.drawImage(bitmap, 0, 0, canvas.width, canvas.height);
  bitmap.close();
  const dataUrl = canvas.toDataURL("image/jpeg", 0.78);
  if (dataUrl.length > maxBytes) throw new Error("IMAGE_TOO_LARGE");
  return dataUrl;
}

function updateGoalDisplay(settingsValue) {
  const goal = Math.max(1, Number(settingsValue.goal) || defaultSettings.goal);
  const members = Math.max(0, Number(settingsValue.members) || 0);
  const progress = Math.min(100, Math.round((members / goal) * 100));
  const target = document.querySelector("#goalTarget");
  if (target) target.textContent = `${goal.toLocaleString("fr-FR")} membres`;
  const memberCount = document.querySelector("#memberCount");
  if (memberCount) memberCount.textContent = members.toLocaleString("fr-FR");
  const percent = document.querySelector("#goalPercent");
  if (percent) percent.textContent = `${progress} %`;
  const bar = document.querySelector("#goalProgress");
  if (bar) bar.style.width = `${progress}%`;
}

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
    const allItems = contents();
    const search = document.querySelector("#adminContentSearch").value.trim().toLowerCase();
    const category = document.querySelector("#adminCategoryFilter").value;
    const items = allItems.filter((item) =>
      (!category || item.category === category) &&
      (!search || `${item.title} ${item.description} ${item.category || ""}`.toLowerCase().includes(search)));
    document.querySelector("#adminContentCount").textContent = String(allItems.filter((item) => item.published !== false).length);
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
      summary.textContent = `${item.category || "Autre"} · ${item.published === false ? "Masqué" : "Publié localement"} · ${item.description || ""}`;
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
        form.elements.category.value = item.category || "Marche";
        form.elements.icon.value = item.icon || "✨";
        form.elements.image.value = item.image || "";
        form.elements.featured.checked = Boolean(item.featured);
        form.elements.published.checked = item.published !== false;
        form.elements.removeImage.checked = false;
        form.elements.imageFile.value = "";
        document.querySelector("#adminImagePreviewWrap").classList.toggle("hidden", !item.image);
        if (item.image) document.querySelector("#adminImagePreview").src = item.image;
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
  const imageFileInput = contentForm.elements.imageFile;
  const imagePreviewWrap = document.querySelector("#adminImagePreviewWrap");
  const imagePreview = document.querySelector("#adminImagePreview");
  let previewObjectUrl;
  imageFileInput.addEventListener("change", () => {
    const file = imageFileInput.files?.[0];
    if (!file) return;
    if (!file.type.startsWith("image/") || file.size > 12 * 1024 * 1024) {
      document.querySelector("#contentStatus").textContent = "Choisis une image valide de moins de 12 Mo.";
      imageFileInput.value = "";
      return;
    }
    if (previewObjectUrl) URL.revokeObjectURL(previewObjectUrl);
    previewObjectUrl = URL.createObjectURL(file);
    imagePreview.src = previewObjectUrl;
    imagePreviewWrap.classList.remove("hidden");
    contentForm.elements.image.value = "";
    contentForm.elements.removeImage.checked = false;
  });
  contentForm.elements.image.addEventListener("input", () => {
    const value = contentForm.elements.image.value.trim();
    if (value && validWebUrl(value)) {
      imagePreview.src = value;
      imagePreviewWrap.classList.remove("hidden");
      imageFileInput.value = "";
      contentForm.elements.removeImage.checked = false;
    } else if (!value && !imageFileInput.files?.length) {
      imagePreviewWrap.classList.add("hidden");
    }
  });
  document.querySelector("#clearAdminImage").addEventListener("click", () => {
    contentForm.elements.image.value = "";
    imageFileInput.value = "";
    contentForm.elements.removeImage.checked = true;
    if (previewObjectUrl) URL.revokeObjectURL(previewObjectUrl);
    previewObjectUrl = null;
    imagePreview.removeAttribute("src");
    imagePreviewWrap.classList.add("hidden");
  });

  contentForm.addEventListener("submit", async (event) => {
    event.preventDefault();
    const values = new FormData(contentForm);
    const imageUrl = String(values.get("image") || "").trim();
    if (imageUrl && !validWebUrl(imageUrl)) {
      document.querySelector("#contentStatus").textContent = "L’image doit utiliser une adresse HTTPS valide.";
      return;
    }
    const file = imageFileInput.files?.[0];
    let image = imageUrl;
    if (file) {
      try {
        image = await compressImage(file);
      } catch (error) {
        document.querySelector("#contentStatus").textContent =
          error.message === "IMAGE_TOO_LARGE"
            ? "Image trop lourde après compression. Choisis une image plus petite."
            : "Impossible de traiter cette image sur cet appareil.";
        return;
      }
    } else if (values.get("id") && values.get("removeImage") !== "on") {
      image = contents().find((item) => item.id === values.get("id"))?.image || imageUrl;
    }
    const item = {
      id: String(values.get("id") || `${Date.now()}-${Math.random().toString(36).slice(2, 8)}`),
      title: String(values.get("title") || "").trim(),
      description: String(values.get("description") || "").trim(),
      category: String(values.get("category") || "Autre"),
      icon: String(values.get("icon") || "✨"),
      image,
      featured: values.get("featured") === "on",
      published: values.get("published") === "on",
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
      imagePreviewWrap.classList.add("hidden");
      imagePreview.removeAttribute("src");
      if (previewObjectUrl) URL.revokeObjectURL(previewObjectUrl);
      previewObjectUrl = null;
      renderAdminContents();
    }
  });
  contentForm.addEventListener("reset", () => {
    contentForm.elements.id.value = "";
    if (previewObjectUrl) URL.revokeObjectURL(previewObjectUrl);
    previewObjectUrl = null;
    imagePreviewWrap.classList.add("hidden");
    imagePreview.removeAttribute("src");
  });
  document.querySelector("#adminContentSearch").addEventListener("input", renderAdminContents);
  document.querySelector("#adminCategoryFilter").addEventListener("change", renderAdminContents);

  const settingsForm = document.querySelector("#settingsForm");
  const settings = { ...defaultSettings, ...localStore.get(SETTINGS_KEY, {}) };
  settingsForm.elements.goal.value = String(settings.goal);
  settingsForm.elements.referral.value = settings.referral;
  settingsForm.elements.instagram.value = settings.instagram;
  settingsForm.elements.tiktok.value = settings.tiktok;
  settingsForm.elements.youtube.value = settings.youtube;
  settingsForm.elements.members.value = String(settings.members);
  settingsForm.elements.theme.value = settings.theme;
  settingsForm.addEventListener("submit", (event) => {
    event.preventDefault();
    const data = Object.fromEntries(new FormData(settingsForm));
    for (const [label, value] of [
      ["Lien Sweatcoin", data.referral],
      ["Instagram", data.instagram],
      ["TikTok", data.tiktok],
      ["YouTube", data.youtube],
    ]) {
      if (value && !validWebUrl(value)) {
        document.querySelector("#settingsStatus").textContent = `${label} doit être une adresse HTTPS valide.`;
        return;
      }
    }
    const value = {
      goal: Math.max(1, Math.min(10000000, Number(data.goal) || defaultSettings.goal)),
      members: Math.max(0, Math.min(10000000, Number(data.members) || 0)),
      referral: data.referral,
      instagram: data.instagram,
      tiktok: data.tiktok || defaultSettings.tiktok,
      youtube: data.youtube || defaultSettings.youtube,
      theme: ["green", "gold", "blue"].includes(data.theme) ? data.theme : "green",
    };
    const status = document.querySelector("#settingsStatus");
    status.textContent = localStore.set(SETTINGS_KEY, value)
      ? "Paramètres enregistrés sur cet appareil."
      : "Impossible d’enregistrer les paramètres.";
    document.querySelector("#adminGoal").textContent = value.goal.toLocaleString("fr-FR");
    applySiteSettings(value);
    updateGoalDisplay(value);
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
      messages: localStore.get(CHAT_KEY, []),
      hiddenPseudos: localStore.get(BANS_KEY, []),
    };
    const link = document.createElement("a");
    link.href = URL.createObjectURL(new Blob([JSON.stringify(backup, null, 2)], { type: "application/json" }));
    link.download = "gaya-site-backup.json";
    link.click();
    setTimeout(() => URL.revokeObjectURL(link.href), 1000);
  });
  document.querySelector("#importAdminData").addEventListener("change", async (event) => {
    const input = event.currentTarget;
    const file = input.files?.[0];
    if (!file) return;
    const status = document.querySelector("#exportStatus");
    try {
      if (file.size > 5 * 1024 * 1024) throw new Error("Fichier supérieur à 5 Mo.");
      const backup = JSON.parse(await file.text());
      if (!backup || !Array.isArray(backup.contents) || !backup.settings || typeof backup.settings !== "object") {
        throw new Error("Le fichier ne contient pas une sauvegarde reconnue.");
      }
      const importedContents = backup.contents.filter((item) =>
        item && typeof item.title === "string" && typeof item.description === "string" &&
        (typeof item.image === "string" || item.image == null));
      const importedSettings = {
        goal: Math.max(1, Math.min(10000000, Number(backup.settings.goal) || defaultSettings.goal)),
        members: Math.max(0, Math.min(10000000, Number(backup.settings.members) || 0)),
        referral: validWebUrl(backup.settings.referral) ? backup.settings.referral : defaultSettings.referral,
        instagram: validWebUrl(backup.settings.instagram) ? backup.settings.instagram : defaultSettings.instagram,
        tiktok: validWebUrl(backup.settings.tiktok) ? backup.settings.tiktok : defaultSettings.tiktok,
        youtube: validWebUrl(backup.settings.youtube) ? backup.settings.youtube : defaultSettings.youtube,
        theme: ["green", "gold", "blue"].includes(backup.settings.theme) ? backup.settings.theme : "green",
      };
      if (!localStore.set(CONTENT_KEY, importedContents) || !localStore.set(SETTINGS_KEY, importedSettings)) {
        throw new Error("Espace de stockage local insuffisant.");
      }
      if (backup.announcement && typeof backup.announcement.text === "string") {
        localStore.set(ANNOUNCEMENT_KEY, {
          text: backup.announcement.text.slice(0, 240),
          enabled: Boolean(backup.announcement.enabled),
        });
      } else {
        localStore.remove(ANNOUNCEMENT_KEY);
      }
      if (Array.isArray(backup.messages)) localStore.set(CHAT_KEY, backup.messages.slice(-50));
      if (Array.isArray(backup.hiddenPseudos)) localStore.set(BANS_KEY, backup.hiddenPseudos.filter((name) => typeof name === "string"));
      status.textContent = "Sauvegarde importée. Actualisation…";
      window.location.reload();
    } catch (error) {
      status.textContent = `Import impossible : ${error.message}`;
    } finally {
      input.value = "";
    }
  });
  document.querySelector("#resetAdminData").addEventListener("click", () => {
    if (!window.confirm("Réinitialiser les contenus et réglages locaux de cet appareil ?")) return;
    [CONTENT_KEY, SETTINGS_KEY, ANNOUNCEMENT_KEY, CHAT_KEY, BANS_KEY, CHAT_LOCK_KEY].forEach((key) => localStore.remove(key));
    window.location.reload();
  });
}

const contentGrid = document.querySelector("#contentGrid");
if (contentGrid) {
  const search = document.querySelector("#gallerySearch");
  const categoryFilter = document.querySelector("#galleryCategory");
  const likesKey = "gaya-site-content-likes";
  const renderGallery = () => {
    const saved = localStore.get(CONTENT_KEY, []);
    const entries = Array.isArray(saved) ? saved.filter((entry) => entry?.published !== false) : [];
    const query = search?.value.trim().toLowerCase() || "";
    const category = categoryFilter?.value || "";
    const filtered = entries.filter((entry) =>
      (!category || entry.category === category) &&
      (!query || `${entry.title} ${entry.description} ${entry.category || ""}`.toLowerCase().includes(query)));
    contentGrid.replaceChildren();
    if (!filtered.length) {
      const empty = document.createElement("div");
      empty.className = "card muted";
      empty.textContent = entries.length ? "Aucun contenu ne correspond à ta recherche." : "Les prochains contenus arrivent bientôt.";
      contentGrid.append(empty);
      return;
    }
    const likes = localStore.get(likesKey, {});
    for (const entry of filtered) {
      const card = document.createElement("article");
      card.className = "card";
      if (typeof entry.image === "string" &&
          (entry.image.startsWith("https://") || entry.image.startsWith("data:image/jpeg;base64,"))) {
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
      const categoryLabel = document.createElement("span");
      categoryLabel.className = "eyebrow";
      categoryLabel.textContent = entry.category || "Contenu";
      const title = document.createElement("h2");
      title.textContent = entry.title;
      const description = document.createElement("p");
      description.className = "muted";
      description.textContent = entry.description || "";
      const likeRow = document.createElement("div");
      likeRow.className = "content-like";
      const count = document.createElement("span");
      count.textContent = `${Number(likes[entry.id]) || 0} appréciation(s) locale(s)`;
      const like = document.createElement("button");
      like.type = "button";
      like.classList.toggle("liked", Boolean(likes[`${entry.id}:liked`]));
      like.textContent = like.classList.contains("liked") ? "♥ Aimé" : "♡ J’aime";
      like.addEventListener("click", () => {
        const current = localStore.get(likesKey, {});
        const state = current && typeof current === "object" ? current : {};
        const wasLiked = Boolean(state[`${entry.id}:liked`]);
        state[entry.id] = Math.max(0, (Number(state[entry.id]) || 0) + (wasLiked ? -1 : 1));
        state[`${entry.id}:liked`] = !wasLiked;
        if (localStore.set(likesKey, state)) renderGallery();
      });
      likeRow.append(count, like);
      card.append(categoryLabel, title, description, likeRow);
      contentGrid.append(card);
    }
  };
  search?.addEventListener("input", renderGallery);
  categoryFilter?.addEventListener("change", renderGallery);
  renderGallery();
}

const homeContentGrid = document.querySelector("#homeContentGrid");
if (homeContentGrid) {
  const saved = localStore.get(CONTENT_KEY, []);
  const featured = Array.isArray(saved)
    ? saved.filter((item) => item?.featured && item.published !== false).slice(0, 3)
    : [];
  if (featured.length) {
    homeContentGrid.replaceChildren();
    featured.forEach((item) => {
      const card = document.createElement("article");
      card.className = "card";
      const art = document.createElement("div");
      art.className = "gallery-art";
      if (typeof item.image === "string" &&
          (item.image.startsWith("https://") || item.image.startsWith("data:image/jpeg;base64,"))) {
        const image = document.createElement("img");
        image.className = "content-image";
        image.src = item.image;
        image.alt = "";
        card.append(image);
      } else {
        art.textContent = item.icon || "✦";
        card.append(art);
      }
      const title = document.createElement("h3");
      title.textContent = item.title;
      const description = document.createElement("p");
      description.textContent = item.description || "";
      card.append(title, description);
      homeContentGrid.append(card);
    });
  }
}

const storedSettings = { ...defaultSettings, ...localStore.get(SETTINGS_KEY, {}) };
applySiteSettings(storedSettings);
updateGoalDisplay(storedSettings);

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
  const savedMessages = localStore.get(CHAT_KEY, []);
  let messages = Array.isArray(savedMessages)
    ? savedMessages.filter((message) => message && typeof message.name === "string" && typeof message.text === "string")
    : [];
  const status = document.querySelector("#moderationStatus");
  const search = document.querySelector("#moderationSearch");
  const filter = document.querySelector("#moderationFilter");
  const lockButton = document.querySelector("#toggleChatLock");
  const renderBans = () => {
    const list = document.querySelector("#banList");
    const storedBlocked = localStore.get(BANS_KEY, []);
    const blocked = Array.isArray(storedBlocked) ? storedBlocked.filter((name) => typeof name === "string") : [];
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
    const blockedNames = localStore.get(BANS_KEY, []);
    const blocked = Array.isArray(blockedNames) ? blockedNames.filter((name) => typeof name === "string") : [];
    const query = search.value.trim().toLowerCase();
    const mode = filter.value;
    const matchingMessages = messages.map((message, index) => ({ message, index })).filter(({ message }) => {
      const authorName = typeof message.name === "string" ? message.name : "Anonyme";
      const isBlocked = blocked.some((name) => name.toLowerCase() === authorName.toLowerCase());
      const matchesMode = mode === "all" || (mode === "blocked" ? isBlocked : !isBlocked);
      return matchesMode && (!query || `${authorName} ${message.text || ""}`.toLowerCase().includes(query));
    });
    if (messages.length && !matchingMessages.length) {
      const empty = document.createElement("p");
      empty.className = "muted";
      empty.textContent = "Aucun message ne correspond à ces filtres.";
      chatAdminList.append(empty);
    }
    matchingMessages.forEach(({ message, index }) => {
      const row = document.createElement("div");
      row.className = "admin-row";
      const text = document.createElement("div");
      const author = document.createElement("strong");
      author.textContent = message.name || "Anonyme";
      const body = document.createElement("p");
      body.textContent = message.text || "";
      const timestamp = document.createElement("span");
      timestamp.className = "message-time";
      const createdAt = Date.parse(message.createdAt || "");
      timestamp.textContent = Number.isFinite(createdAt)
        ? new Date(createdAt).toLocaleString("fr-FR")
        : "Date inconnue";
      text.append(author, body, timestamp);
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
    if (!updated.some((entry) => typeof entry === "string" && entry.toLowerCase() === name.toLowerCase())) updated.push(name);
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
  const updateLockButton = () => {
    const locked = localStore.get(CHAT_LOCK_KEY, false) === true;
    lockButton.textContent = locked ? "Déverrouiller le chat local" : "Verrouiller le chat local";
    lockButton.classList.toggle("primary", locked);
  };
  lockButton.addEventListener("click", () => {
    const locked = localStore.get(CHAT_LOCK_KEY, false) !== true;
    if (!localStore.set(CHAT_LOCK_KEY, locked)) {
      status.textContent = "Impossible d’enregistrer ce réglage local.";
      return;
    }
    status.textContent = locked ? "Chat local verrouillé." : "Chat local déverrouillé.";
    updateLockButton();
  });
  search.addEventListener("input", render);
  filter.addEventListener("change", render);
  render();
  renderBans();
  updateLockButton();
}
