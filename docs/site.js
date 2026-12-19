const seat = document.querySelector(".seat");
const calm = matchMedia("(prefers-reduced-motion: reduce)");

// The demonstration: the toggle and the button of the window do the same thing, as in the app.
const toggle = seat.querySelector(".control");
const [firewall, vpn, supabase, ports] = seat.querySelectorAll(".rows li");
const frame = [toggle, seat.querySelector(".state"), seat.querySelector(".foot")];
let timers = [];

function show(row, on) {
  if (row.classList.contains("on") === on) return;
  row.classList.toggle("on", on);
  if (!calm.matches) row.animate({ opacity: [0.2, 1], transform: ["translateY(4px)", "none"] }, { duration: 280, easing: "cubic-bezier(.2, .7, .2, 1)" });
}

function flip() {
  const on = !toggle.classList.contains("on");
  timers.forEach(clearTimeout);
  timers = [];
  frame.forEach((part) => part.classList.toggle("on", on));
  toggle.setAttribute("aria-checked", on);
  seat.querySelector("[role=status]").textContent = on ? seat.dataset.on : seat.dataset.off;
  if (on) {
    [firewall, supabase, vpn, ports].forEach((row, step) => {
      if (calm.matches) show(row, true);
      else timers.push(setTimeout(show, step * 400, row, true));
    });
  } else {
    // Like the app: only the firewall goes back. Supabase stays stopped and the VPN stays open.
    show(firewall, false);
    show(ports, false);
  }
}
toggle.addEventListener("click", flip);
seat.querySelector(".foot button").addEventListener("click", flip);

// The landscape only rolls while it is on screen.
new IntersectionObserver(([entry]) => seat.classList.toggle("still", !entry.isIntersecting)).observe(seat);

// The notification arrives once, when its section is reached.
const note = document.querySelector(".note");
note.classList.add("waiting");
new IntersectionObserver(([entry], observer) => {
  if (!entry.isIntersecting) return;
  note.classList.remove("waiting");
  observer.disconnect();
}, { threshold: 0.6 }).observe(note.parentElement);
