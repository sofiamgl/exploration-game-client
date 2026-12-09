// The light/dark button of the authoring guides. Loaded in <head>, so a
// remembered choice applies before the page is drawn (no flash of the other
// theme). Without a choice, the page follows the system (guide.css).
(function () {
  var KEY = "guide-theme";
  var root = document.documentElement;
  var system = window.matchMedia("(prefers-color-scheme: dark)");

  try {
    var saved = localStorage.getItem(KEY);
    if (saved === "dark" || saved === "light") root.dataset.theme = saved;
  } catch (e) { /* storage off: follow the system */ }

  function shown() {
    return root.dataset.theme || (system.matches ? "dark" : "light");
  }

  document.addEventListener("DOMContentLoaded", function () {
    var button = document.createElement("button");
    button.type = "button";
    button.className = "theme-toggle";
    function label() {
      var dark = shown() === "dark";
      button.textContent = dark ? "☀ Light" : "☾ Dark";
      button.setAttribute("aria-label", dark ? "Switch to light mode" : "Switch to dark mode");
    }
    button.addEventListener("click", function () {
      root.dataset.theme = shown() === "dark" ? "light" : "dark";
      try { localStorage.setItem(KEY, root.dataset.theme); } catch (e) { /* not remembered */ }
      label();
    });
    system.addEventListener("change", label);
    label();
    document.body.appendChild(button);
  });
})();
