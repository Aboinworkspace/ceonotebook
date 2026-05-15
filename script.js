const STORAGE_KEY = "executive-notepad-tasks";
const priorityRank = { Critical: 0, High: 1, Medium: 2, Low: 3 };

const today = new Date();
const todayKey = toDateKey(today);

const elements = {
  form: document.querySelector("#taskForm"),
  title: document.querySelector("#taskTitle"),
  date: document.querySelector("#taskDate"),
  time: document.querySelector("#taskTime"),
  category: document.querySelector("#taskCategory"),
  priority: document.querySelector("#taskPriority"),
  owner: document.querySelector("#taskOwner"),
  notes: document.querySelector("#taskNotes"),
  list: document.querySelector("#taskList"),
  template: document.querySelector("#taskTemplate"),
  empty: document.querySelector("#emptyState"),
  todayLabel: document.querySelector("#todayLabel"),
  todayCount: document.querySelector("#todayCount"),
  upcomingCount: document.querySelector("#upcomingCount"),
  decisionCount: document.querySelector("#decisionCount"),
  search: document.querySelector("#searchTasks"),
  sort: document.querySelector("#sortTasks"),
  tabs: document.querySelectorAll(".tab"),
  agendaSubhead: document.querySelector("#agendaSubhead")
};

let activeFilter = "today";
let tasks = loadTasks();
elements.date.value = todayKey;
elements.time.value = roundedTime(today);
elements.todayLabel.textContent = new Intl.DateTimeFormat("en", {
  weekday: "long",
  month: "long",
  day: "numeric",
  year: "numeric"
}).format(today);

elements.form.addEventListener("submit", (event) => {
  event.preventDefault();

  const task = {
    id: createId(),
    title: elements.title.value.trim(),
    date: elements.date.value,
    time: elements.time.value,
    category: elements.category.value,
    priority: elements.priority.value,
    owner: elements.owner.value.trim(),
    notes: elements.notes.value.trim(),
    done: false,
    createdAt: new Date().toISOString()
  };

  tasks.push(task);
  saveTasks();
  elements.form.reset();
  elements.date.value = todayKey;
  elements.time.value = roundedTime(new Date());
  elements.priority.value = "Critical";
  render();
});

elements.search.addEventListener("input", render);
elements.sort.addEventListener("change", render);

elements.tabs.forEach((tab) => {
  tab.addEventListener("click", () => {
    activeFilter = tab.dataset.filter;
    elements.tabs.forEach((button) => button.classList.toggle("active", button === tab));
    render();
  });
});

elements.list.addEventListener("change", (event) => {
  if (!event.target.classList.contains("complete-toggle")) return;
  const task = tasks.find((item) => item.id === event.target.closest(".task-item").dataset.id);
  task.done = event.target.checked;
  saveTasks();
  render();
});

elements.list.addEventListener("click", (event) => {
  if (!event.target.classList.contains("delete-task")) return;
  const id = event.target.closest(".task-item").dataset.id;
  tasks = tasks.filter((task) => task.id !== id);
  saveTasks();
  render();
});

function render() {
  const searchTerm = elements.search.value.trim().toLowerCase();
  const visibleTasks = tasks
    .filter(matchesFilter)
    .filter((task) => {
      const haystack = [task.title, task.category, task.priority, task.owner, task.notes].join(" ").toLowerCase();
      return haystack.includes(searchTerm);
    })
    .sort(sortTasks);

  elements.list.replaceChildren();
  visibleTasks.forEach((task) => elements.list.appendChild(renderTask(task)));
  elements.empty.classList.toggle("hidden", visibleTasks.length > 0);
  updateMetrics();
  updateSubhead();
}

function renderTask(task) {
  const node = elements.template.content.firstElementChild.cloneNode(true);
  node.dataset.id = task.id;
  node.classList.toggle("done", task.done);
  node.querySelector(".complete-toggle").checked = task.done;
  node.querySelector("h3").textContent = task.title;

  const pill = node.querySelector(".priority-pill");
  pill.textContent = task.priority;
  pill.classList.toggle("critical", task.priority === "Critical");
  pill.classList.toggle("high", task.priority === "High");

  const dateText = new Intl.DateTimeFormat("en", {
    weekday: "short",
    month: "short",
    day: "numeric"
  }).format(parseLocalDate(task.date));
  const owner = task.owner ? ` - ${task.owner}` : "";
  node.querySelector(".task-meta").textContent = `${dateText} at ${formatTime(task.time)} - ${task.category}${owner}`;
  node.querySelector(".task-notes").textContent = task.notes || "No notes added.";
  return node;
}

function matchesFilter(task) {
  if (activeFilter === "today") return task.date === todayKey;
  if (activeFilter === "upcoming") return task.date > todayKey;
  return true;
}

function sortTasks(a, b) {
  if (elements.sort.value === "priority") {
    return priorityRank[a.priority] - priorityRank[b.priority] || a.date.localeCompare(b.date) || a.time.localeCompare(b.time);
  }
  if (elements.sort.value === "category") {
    return a.category.localeCompare(b.category) || a.date.localeCompare(b.date) || a.time.localeCompare(b.time);
  }
  return a.date.localeCompare(b.date) || a.time.localeCompare(b.time);
}

function updateMetrics() {
  elements.todayCount.textContent = tasks.filter((task) => task.date === todayKey && !task.done).length;
  elements.upcomingCount.textContent = tasks.filter((task) => task.date > todayKey && !task.done).length;
  elements.decisionCount.textContent = tasks.filter((task) => task.category === "Decision" && !task.done).length;
}

function updateSubhead() {
  const labels = {
    today: "Tasks due today are shown first.",
    upcoming: "Upcoming priorities across the leadership calendar.",
    all: "Complete executive task ledger, including finished items."
  };
  elements.agendaSubhead.textContent = labels[activeFilter];
}

function loadTasks() {
  const saved = localStorage.getItem(STORAGE_KEY);
  if (saved) {
    try {
      return JSON.parse(saved);
    } catch {
      localStorage.removeItem(STORAGE_KEY);
    }
  }

  return [
    {
      id: createId(),
      title: "Review investor update and runway narrative",
      date: todayKey,
      time: "09:30",
      category: "Investor",
      priority: "Critical",
      owner: "CEO",
      notes: "Confirm metrics, market story, and hiring plan before sending.",
      done: false,
      createdAt: new Date().toISOString()
    },
    {
      id: createId(),
      title: "Decide Q3 leadership hiring scorecard",
      date: todayKey,
      time: "14:00",
      category: "Decision",
      priority: "High",
      owner: "Founder + COO",
      notes: "Align must-have traits and interview ownership.",
      done: false,
      createdAt: new Date().toISOString()
    }
  ];
}

function saveTasks() {
  localStorage.setItem(STORAGE_KEY, JSON.stringify(tasks));
}

function createId() {
  if (typeof crypto !== "undefined" && crypto.randomUUID) return crypto.randomUUID();
  return `task-${Date.now()}-${Math.random().toString(16).slice(2)}`;
}

function toDateKey(date) {
  const local = new Date(date.getTime() - date.getTimezoneOffset() * 60000);
  return local.toISOString().slice(0, 10);
}

function parseLocalDate(value) {
  const [year, month, day] = value.split("-").map(Number);
  return new Date(year, month - 1, day);
}

function roundedTime(date) {
  const copy = new Date(date);
  copy.setMinutes(Math.ceil(copy.getMinutes() / 15) * 15, 0, 0);
  return copy.toTimeString().slice(0, 5);
}

function formatTime(value) {
  const [hour, minute] = value.split(":").map(Number);
  return new Intl.DateTimeFormat("en", {
    hour: "numeric",
    minute: "2-digit"
  }).format(new Date(2024, 0, 1, hour, minute));
}

render();
