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
  const key = "gaya-community-chat-demo";
  let messages = [];
  try {
    messages = JSON.parse(localStorage.getItem(key) || "[]");
    if (!Array.isArray(messages)) messages = [];
  } catch {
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
    messages.push({ name, text });
    messages = messages.slice(-50);
    localStorage.setItem(key, JSON.stringify(messages));
    chatForm.elements.message.value = "";
    render();
  });
}
