// Behaviour of the recorded demo only. The app itself does not load this file.
const home = document.body.dataset.demoHome;

const bar = document.createElement("p");
bar.className = "demo-bar";
bar.innerHTML = `Recorded demo: these pages were saved from the real app, and calls are simulated.
  <a href="${home}">Switch account</a>
  <a href="https://github.com/harshagarwalnyu/Dial-Delegate">Code on GitHub</a>`;
document.body.prepend(bar);

function explain() {
  let note = document.querySelector(".demo-note");
  if (!note) {
    note = document.createElement("p");
    note.className = "demo-note";
    note.setAttribute("role", "status");
    document.body.append(note);
  }
  note.textContent = "This button is off in the recorded demo. Run the app on your computer to use it.";
  clearTimeout(explain.timer);
  explain.timer = setTimeout(() => note.remove(), 5000);
}

document.addEventListener("submit", (event) => {
  event.preventDefault();
  const next = event.target.dataset.demoNext;
  if (next) location.href = next;
  else explain();
});

document.addEventListener("click", (event) => {
  if (!event.target.closest("[data-demo-off]")) return;
  event.preventDefault();
  explain();
});

const feed = document.querySelector("[data-demo-lines]");
if (feed) {
  for (const { speaker_label: speaker, text } of JSON.parse(feed.dataset.demoLines)) {
    await new Promise((resolve) => setTimeout(resolve, 1500));
    feed.querySelector("[data-transcript-waiting]")?.remove();
    const line = document.createElement("p");
    line.setAttribute("data-transcript-segment", "");
    line.textContent = `${speaker}: ${text}`;
    feed.append(line);
  }
  const done = document.createElement("p");
  done.innerHTML = `Call ended. <a href="${feed.dataset.demoNext}">See the finished request</a>`;
  feed.append(done);
}
