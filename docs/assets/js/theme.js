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
  function clockParts(zoneName) {
    var hour = 0;
    var minute = 0;
    try {
      var parts = new Intl.DateTimeFormat("en-US", {
        timeZone: zoneName,
        hour: "2-digit",
        minute: "2-digit",
        hour12: false
      }).formatToParts(new Date());
      for (var i = 0; i < parts.length; i++) {
        if (parts[i].type === "hour") hour = parseInt(parts[i].value, 10);
        if (parts[i].type === "minute") minute = parseInt(parts[i].value, 10);
      }
    } catch (e) {
      var now = new Date();
      hour = now.getHours();
      minute = now.getMinutes();
    }
    if (hour === 24) hour = 0;
    if (!isFinite(hour)) hour = 0;
    if (!isFinite(minute)) minute = 0;
    return { hour: hour, minute: minute };
  }
  function hourIn(zoneName) {
    return clockParts(zoneName).hour;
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

  function pad2(n) {
    return (n < 10 ? "0" : "") + n;
  }
  function updateClock() {
    var parts = clockParts(zone());
    var text = pad2(parts.hour) + ":" + pad2(parts.minute);
    var clocks = document.querySelectorAll("[data-tz-clock]");
    for (var i = 0; i < clocks.length; i++) clocks[i].textContent = text;
    var pct = ((parts.hour * 60 + parts.minute) / 1440) * 100;
    var marks = document.querySelectorAll("[data-tz-now]");
    for (var j = 0; j < marks.length; j++) {
      marks[j].style.left = pct.toFixed(2) + "%";
    }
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
    var zoneValues = document.querySelectorAll("[data-tz-value]");
    for (var z = 0; z < zoneValues.length; z++) {
      zoneValues[z].textContent = tz ? tz : "Local · " + localTz();
    }
    var options = document.querySelectorAll("[data-tz]");
    for (var m = 0; m < options.length; m++) {
      var active = options[m].getAttribute("data-tz") === tz;
      options[m].classList.toggle("is-active", active);
      options[m].setAttribute("aria-selected", String(active));
    }
    updateClock();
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

  function closeList(restoreFocus) {
    var list = document.getElementById("tz-list");
    var btn = document.getElementById("tz-btn");
    if (list) list.hidden = true;
    if (btn) {
      btn.setAttribute("aria-expanded", "false");
      if (restoreFocus) btn.focus();
    }
  }
  function closePanel(restoreFocus) {
    var panel = document.getElementById("lighting-panel");
    var btn = document.getElementById("lighting-btn");
    if (panel) {
      var inside = panel.contains(document.activeElement);
      panel.hidden = true;
      if ((restoreFocus || inside) && btn) btn.focus();
    }
    if (btn) btn.setAttribute("aria-expanded", "false");
    closeList(false);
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
        if (next) {
          updateClock();
        } else {
          closeList(false);
        }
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
    var opts = tzList ? Array.prototype.slice.call(tzList.querySelectorAll(".tz-option")) : [];
    function openList(focusOption) {
      if (!tzList) return;
      tzList.hidden = false;
      if (tzBtn) tzBtn.setAttribute("aria-expanded", "true");
      if (focusOption) {
        var activeOption = tzList.querySelector(".tz-option.is-active") || opts[0];
        if (activeOption) activeOption.focus();
      }
    }
    if (tzBtn && tzList) {
      tzBtn.addEventListener("click", function (event) {
        event.stopPropagation();
        if (tzList.hidden) openList(false);
        else closeList(false);
      });
      tzBtn.addEventListener("keydown", function (event) {
        if (event.key === "ArrowDown") {
          event.preventDefault();
          openList(true);
        }
      });
      for (var j = 0; j < opts.length; j++) {
        opts[j].addEventListener("click", function (event) {
          event.stopPropagation();
          setTz(this.getAttribute("data-tz"));
          closeList(true);
        });
      }
      tzList.addEventListener("keydown", function (event) {
        var index = opts.indexOf(document.activeElement);
        if (index === -1) return;
        if (event.key === "ArrowDown" || event.key === "ArrowUp") {
          event.preventDefault();
          var step = event.key === "ArrowDown" ? 1 : -1;
          opts[(index + step + opts.length) % opts.length].focus();
        } else if (event.key === "Home") {
          event.preventDefault();
          opts[0].focus();
        } else if (event.key === "End") {
          event.preventDefault();
          opts[opts.length - 1].focus();
        } else if (event.key === "Escape") {
          event.preventDefault();
          closeList(true);
        }
      });
    }

    var custom = document.getElementById("tz-custom");
    var apply = document.getElementById("tz-apply");
    var error = document.getElementById("tz-error");
    function clearCustomError() {
      if (error) error.textContent = "";
      if (custom) {
        custom.classList.remove("has-error");
        custom.removeAttribute("aria-invalid");
      }
    }
    function showCustomError(message) {
      if (error) error.textContent = message;
      if (custom) {
        custom.classList.add("has-error");
        custom.setAttribute("aria-invalid", "true");
      }
    }
    function applyCustom() {
      if (!custom) return;
      var value = custom.value.trim();
      if (!value) {
        showCustomError("Enter an IANA zone, for example Europe/Paris.");
        return;
      }
      if (!validTz(value)) {
        showCustomError("Unknown IANA time zone: " + value);
        return;
      }
      setTz(value);
      clearCustomError();
      custom.value = "";
      closeList(false);
    }
    if (apply) apply.addEventListener("click", applyCustom);
    if (custom) {
      custom.addEventListener("keydown", function (event) {
        if (event.key === "Enter") {
          event.preventDefault();
          applyCustom();
        }
      });
      custom.addEventListener("input", clearCustomError);
    }

    document.addEventListener("click", function () {
      closePanel(false);
    });
    document.addEventListener("keydown", function (event) {
      if (event.key !== "Escape") return;
      var list = document.getElementById("tz-list");
      if (list && !list.hidden) {
        closeList(true);
        return;
      }
      var openPanelEl = document.getElementById("lighting-panel");
      if (openPanelEl && !openPanelEl.hidden) closePanel(true);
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
  setInterval(function () {
    if (mode === "scheduled") syncControls();
    else updateClock();
  }, 20000);
  document.addEventListener("visibilitychange", function () {
    if (!document.hidden) {
      if (mode === "scheduled") syncControls();
      else updateClock();
    }
  });

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", wire, { once: true });
  } else {
    wire();
  }
})();
