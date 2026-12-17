// Theme and lighting controls for the mooni18n docs.
// Four modes: system (default), light, dark, scheduled (day 07:00-19:00).
// Manual picks live in sessionStorage for the visit; a reload returns to system.
(function () {
  "use strict";

  var root = document.documentElement;
  var THEME_KEY = "mooni18n-theme";
  var TZ_KEY = "mooni18n-tz";
  var MODES = ["system", "light", "dark", "scheduled"];

  function read(key) {
    try { return sessionStorage.getItem(key); } catch (e) { return null; }
  }
  function write(key, value) {
    try { sessionStorage.setItem(key, value); } catch (e) { /* storage off */ }
  }
  function erase(key) {
    try { sessionStorage.removeItem(key); } catch (e) { /* storage off */ }
  }
  function isReload() {
    try {
      var entries = performance.getEntriesByType("navigation");
      if (entries && entries[0] && entries[0].type === "reload") return true;
    } catch (e) { /* old browser */ }
    try {
      if (performance.navigation && performance.navigation.type === 1) return true;
    } catch (e) { /* old browser */ }
    return false;
  }

  if (isReload()) erase(THEME_KEY);

  var mode = read(THEME_KEY);
  if (MODES.indexOf(mode) === -1) mode = "system";
  var tz = read(TZ_KEY) || "";
  var media = window.matchMedia ? window.matchMedia("(prefers-color-scheme: dark)") : null;

  function localTz() {
    try {
      return Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC";
    } catch (e) {
      return "UTC";
    }
  }
  function zone() { return tz || localTz(); }
  function validTz(name) {
    if (!name) return false;
    try {
      new Intl.DateTimeFormat("en-US", { timeZone: name });
      return true;
    } catch (e) {
      return false;
    }
  }
  function hourIn(zoneName) {
    try {
      var parts = new Intl.DateTimeFormat("en-US", {
        timeZone: zoneName,
        hour: "2-digit",
        hour12: false
      }).formatToParts(new Date());
      var hourPart = null;
      for (var i = 0; i < parts.length; i++) {
        if (parts[i].type === "hour") hourPart = parts[i];
      }
      var n = hourPart ? parseInt(hourPart.value, 10) : new Date().getHours();
      if (n === 24) n = 0;
      return n;
    } catch (e) {
      return new Date().getHours();
    }
  }
  function resolve() {
    if (mode === "light") return "light";
    if (mode === "dark") return "dark";
    if (mode === "scheduled") {
      var h = hourIn(zone());
      return h >= 7 && h < 19 ? "light" : "dark";
    }
    return media && media.matches ? "dark" : "light";
  }

  function syncControls() {
    var resolved = resolve();
    root.setAttribute("data-theme", resolved);
    root.setAttribute("data-theme-mode", mode);
    root.style.colorScheme = resolved;
    var modes = document.querySelectorAll("[data-theme-mode]");
    for (var i = 0; i < modes.length; i++) {
      var on = modes[i].getAttribute("data-theme-mode") === mode;
      modes[i].classList.toggle("is-active", on);
      modes[i].setAttribute("aria-pressed", String(on));
    }
    var labels = document.querySelectorAll("[data-theme-label]");
    for (var j = 0; j < labels.length; j++) {
      labels[j].textContent = resolved === "dark" ? "NIGHT" : "DAY";
    }
    var names = document.querySelectorAll("[data-theme-name]");
    var modeName = mode === "scheduled" ? "SCHEDULED" : mode.toUpperCase();
    for (var k = 0; k < names.length; k++) {
      names[k].textContent = modeName + " · " + zone();
    }
    var zoneValue = document.querySelector("[data-tz-value]");
    if (zoneValue) {
      zoneValue.textContent = tz ? tz : "Local · " + localTz();
    }
    var options = document.querySelectorAll("[data-tz]");
    for (var m = 0; m < options.length; m++) {
      var active = options[m].getAttribute("data-tz") === tz;
      options[m].classList.toggle("is-active", active);
      options[m].setAttribute("aria-selected", String(active));
    }
  }

  function setMode(next) {
    if (MODES.indexOf(next) === -1) next = "system";
    mode = next;
    write(THEME_KEY, next);
    syncControls();
  }

  function setTz(name) {
    if (name === "" || name === null) {
      tz = "";
      erase(TZ_KEY);
      syncControls();
      return true;
    }
    if (!validTz(name)) return false;
    tz = name;
    write(TZ_KEY, name);
    syncControls();
    return true;
  }

  function closeList() {
    var list = document.getElementById("tz-list");
    var btn = document.getElementById("tz-btn");
    if (list) list.hidden = true;
    if (btn) btn.setAttribute("aria-expanded", "false");
  }
  function closePanel() {
    var panel = document.getElementById("lighting-panel");
    var btn = document.getElementById("lighting-btn");
    if (panel) panel.hidden = true;
    if (btn) btn.setAttribute("aria-expanded", "false");
    closeList();
  }

  function wire() {
    syncControls();

    var panel = document.getElementById("lighting-panel");
    var openBtn = document.getElementById("lighting-btn");
    if (panel && openBtn) {
      openBtn.addEventListener("click", function (event) {
        event.stopPropagation();
        var next = panel.hidden;
        panel.hidden = !next;
        openBtn.setAttribute("aria-expanded", String(next));
        if (!next) closeList();
      });
      panel.addEventListener("click", function (event) { event.stopPropagation(); });
    }

    var modeButtons = document.querySelectorAll(".lp-mode[data-theme-mode]");
    for (var i = 0; i < modeButtons.length; i++) {
      modeButtons[i].addEventListener("click", function () {
        setMode(this.getAttribute("data-theme-mode"));
      });
    }

    var tzBtn = document.getElementById("tz-btn");
    var tzList = document.getElementById("tz-list");
    if (tzBtn && tzList) {
      tzBtn.addEventListener("click", function (event) {
        event.stopPropagation();
        var next = tzList.hidden;
        tzList.hidden = !next;
        tzBtn.setAttribute("aria-expanded", String(next));
      });
      var opts = tzList.querySelectorAll(".tz-option");
      for (var j = 0; j < opts.length; j++) {
        opts[j].addEventListener("click", function (event) {
          event.stopPropagation();
          setTz(this.getAttribute("data-tz"));
          closeList();
        });
      }
    }

    var custom = document.getElementById("tz-custom");
    var apply = document.getElementById("tz-apply");
    var error = document.getElementById("tz-error");
    function applyCustom() {
      if (!custom) return;
      var value = custom.value.trim();
      if (!value) {
        if (error) error.textContent = "Enter an IANA zone, for example Europe/Paris.";
        return;
      }
      if (!validTz(value)) {
        if (error) error.textContent = "Unknown IANA time zone: " + value;
        return;
      }
      setTz(value);
      if (error) error.textContent = "";
      custom.value = "";
      closeList();
    }
    if (apply) apply.addEventListener("click", applyCustom);
    if (custom) {
      custom.addEventListener("keydown", function (event) {
        if (event.key === "Enter") {
          event.preventDefault();
          applyCustom();
        }
      });
    }

    document.addEventListener("click", function () {
      var list = document.getElementById("tz-list");
      if (list && !list.hidden) closeList();
    });
    document.addEventListener("keydown", function (event) {
      if (event.key === "Escape") closePanel();
    });
  }

  window.Mooni18nLighting = {
    get mode() { return mode; },
    get timezone() { return zone(); },
    get resolved() { return resolve(); },
    setMode: setMode,
    setTz: setTz,
    validTz: validTz,
    localTz: localTz
  };

  syncControls();
  if (media) {
    var onMedia = function () { if (mode === "system") syncControls(); };
    if (media.addEventListener) media.addEventListener("change", onMedia);
    else if (media.addListener) media.addListener(onMedia);
  }
  setInterval(function () { if (mode === "scheduled") syncControls(); }, 30000);
  document.addEventListener("visibilitychange", function () {
    if (!document.hidden && mode === "scheduled") syncControls();
  });

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", wire, { once: true });
  } else {
    wire();
  }
})();
