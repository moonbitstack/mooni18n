// Live demos for mooni18n. Every number and string below comes from the
// library compiled to docs/engine/mooni18n.js; this module only reads JSON
// from the compiled exports and paints the boards.
let engine = null;
try {
  engine = await import("../../engine/mooni18n.js");
} catch (error) {
  engine = null;
}

const engineNotes = document.querySelectorAll("[data-engine-status]");
engineNotes.forEach((el) => {
  if (engine) {
    el.classList.remove("missing");
    el.classList.add("online");
    const strong = el.querySelector("b");
    if (strong) strong.textContent = "ENGINE ONLINE";
    const span = el.querySelector("span");
    if (span) span.textContent = "compiled from MoonBit";
  } else {
    el.classList.remove("online");
    el.classList.add("missing");
    const strong = el.querySelector("b");
    if (strong) strong.textContent = "ENGINE NOT BUILT";
    const span = el.querySelector("span");
    if (span) span.textContent = "run `moon build --target js src/examples/browser`";
  }
});

function esc(value) {
  return String(value == null ? "" : value).replace(/[&<>"]/g, (ch) => {
    if (ch === "&") return "&amp;";
    if (ch === "<") return "&lt;";
    if (ch === ">") return "&gt;";
    return "&quot;";
  });
}

function parseCount(value) {
  const n = Number.parseInt(String(value), 10);
  if (!Number.isFinite(n)) return 0;
  return Math.max(-999999, Math.min(999999, n));
}

function setText(el, value) {
  if (!el) return;
  const text = String(value);
  if (el.textContent !== text) {
    el.textContent = text;
    el.classList.remove("is-pulsing");
    void el.offsetWidth;
    el.classList.add("is-pulsing");
  }
}

function setHTML(el, html) {
  if (!el) return;
  if (el.innerHTML !== html) el.innerHTML = html;
}

function setFlaps(container, active) {
  if (!container) return;
  const previous = container.getAttribute("data-active") || "";
  const next = active || "";
  const flaps = container.querySelectorAll("[data-cat]");
  flaps.forEach((flap) => {
    const isOn = flap.getAttribute("data-cat") === next;
    flap.classList.toggle("on", isOn);
    if (isOn && next !== previous) {
      flap.classList.remove("is-flipping");
      void flap.offsetWidth;
      flap.classList.add("is-flipping");
    }
  });
  container.setAttribute("data-active", next);
}

const HOME_PATTERN = "Found {name}: {count, plural, one{# file} other{# files}}";
const HOME_PRESETS = {
  default: {
    accept: "es-ES;q=0.4, zh-CN;q=0.9, en;q=0.8",
    supported: "en-GB, zh-Hans, fr-FR",
    count: "3",
  },
  ar: {
    accept: "ar-EG;q=0.9, en;q=0.4",
    supported: "en-GB, ar, zh-Hans",
    count: "3",
  },
  fallback: {
    accept: "ja;q=0.9, ko;q=0.7",
    supported: "en-GB, zh-Hans, fr-FR",
    count: "12",
  },
};

// ------------------------------------------------------------ home board
const homeAccept = document.getElementById("home-accept");
if (homeAccept) {
  const homeSupported = document.getElementById("home-supported");
  const homeCount = document.getElementById("home-count");
  const homeSelected = document.getElementById("home-selected");
  const homeFlag = document.getElementById("home-flag");
  const homeFlaps = document.getElementById("home-flaps");
  const homeMessage = document.getElementById("home-message");
  const homePrefs = document.getElementById("home-prefs");
  const homePresets = Array.from(document.querySelectorAll("[data-home-preset]"));

  const syncPresets = () => {
    homePresets.forEach((button) => {
      const preset = HOME_PRESETS[button.getAttribute("data-home-preset")];
      const active =
        preset &&
        homeAccept.value === preset.accept &&
        homeSupported.value === preset.supported &&
        homeCount.value === preset.count;
      button.classList.toggle("is-active", !!active);
      button.setAttribute("aria-pressed", String(!!active));
    });
  };

  const runHome = () => {
    syncPresets();
    if (!engine) {
      setText(homeSelected, "—");
      setText(homeMessage, "Build the browser demo to run the live board.");
      return;
    }
    const count = parseCount(homeCount.value);
    const result = JSON.parse(
      engine.browser_negotiate(
        homeAccept.value,
        homeSupported.value,
        "en-GB"
      )
    );
    if (!result.ok) {
      setText(homeSelected, "—");
      setText(homeFlag, "INPUT ERROR");
      homeFlag.classList.remove("fallback");
      setText(homeMessage, result.error);
      setHTML(homePrefs, "");
      setFlaps(homeFlaps, "");
      return;
    }
    setText(homeSelected, result.selected);
    setText(homeFlag, result.usedFallback ? "FALLBACK USED" : "DIRECT MATCH");
    homeFlag.classList.toggle("fallback", result.usedFallback);
    setHTML(
      homePrefs,
      result.prefs
        .map(
          (pref) =>
            `<span class="db-pref ${esc(pref.state)}">${esc(pref.raw)} · q ${esc(pref.q)}</span>`
        )
        .join("")
    );

    const plural = JSON.parse(engine.browser_plural(result.selected, count));
    setFlaps(homeFlaps, plural.ok ? plural.cardinal : "");

    const formatted = JSON.parse(
      engine.browser_format(result.selected, HOME_PATTERN, count, "Leo")
    );
    setText(homeMessage, formatted.ok ? formatted.output : formatted.error);
  };

  [homeAccept, homeSupported, homeCount].forEach((el) => {
    el.addEventListener("input", runHome);
  });
  homePresets.forEach((button) => {
    button.addEventListener("click", () => {
      const preset = HOME_PRESETS[button.getAttribute("data-home-preset")];
      if (!preset) return;
      homeAccept.value = preset.accept;
      homeSupported.value = preset.supported;
      homeCount.value = preset.count;
      runHome();
    });
  });
  runHome();
}

// ------------------------------------------------------------ workbench: negotiation
const wbAccept = document.getElementById("wb-accept");
if (wbAccept) {
  const wbSupported = document.getElementById("wb-supported");
  const wbFallback = document.getElementById("wb-fallback");
  const wbSelected = document.getElementById("wb-selected");
  const wbFlag = document.getElementById("wb-flag");
  const wbSupportedList = document.getElementById("wb-supported-list");
  const wbPrefs = document.getElementById("wb-prefs");

  const runNegotiation = () => {
    if (!engine) {
      setText(wbSelected, "—");
      setHTML(wbPrefs, '<div class="wb-empty">Engine not built. See the strip above.</div>');
      return;
    }
    const result = JSON.parse(
      engine.browser_negotiate(
        wbAccept.value,
        wbSupported.value,
        wbFallback.value
      )
    );
    if (!result.ok) {
      setText(wbSelected, "—");
      setText(wbFlag, "INPUT ERROR");
      wbFlag.classList.remove("used");
      setHTML(
        wbSupportedList,
        `<span class="tag-chip invalid">${esc(result.error)}</span>`
      );
      setHTML(wbPrefs, "");
      return;
    }
    setText(wbSelected, result.selected);
    setText(wbFlag, result.usedFallback ? "FALLBACK USED" : "DIRECT MATCH");
    wbFlag.classList.toggle("used", result.usedFallback);
    setHTML(
      wbSupportedList,
      result.supported.length
        ? result.supported
            .map((item) => {
              if (!item.ok) {
                return `<span class="tag-chip invalid">${esc(item.raw)} <small>invalid</small></span>`;
              }
              const canonical =
                item.tag !== item.raw ? ` <small>→ ${esc(item.tag)}</small>` : "";
              return `<span class="tag-chip">${esc(item.raw)}${canonical}</span>`;
            })
            .join("")
        : '<span class="tag-chip invalid">no supported tags</span>'
    );
    setHTML(
      wbPrefs,
      result.prefs.length
        ? result.prefs
            .map((pref) => {
              const match =
                pref.state === "dropped"
                  ? "q=0 · dropped"
                  : pref.state === "fallback"
                    ? "falls through to fallback"
                    : `matches ${esc(pref.matched)}`;
              return (
                `<div class="pref-row">` +
                `<div class="pref-main"><div class="pref-tag">${esc(pref.raw)}</div>` +
                `<div class="pref-sub">q ${esc(pref.q)} · ${match}</div></div>` +
                `<span class="pref-state ${esc(pref.state)}">${esc(pref.state)}</span>` +
                `</div>`
              );
            })
            .join("")
        : '<div class="wb-empty">Enter an Accept-Language value to trace the chain.</div>'
    );
  };

  [wbAccept, wbSupported, wbFallback].forEach((el) => {
    el.addEventListener("input", runNegotiation);
  });
  runNegotiation();
}

// ------------------------------------------------------------ workbench: plural board
const wbLocale = document.getElementById("wb-locale");
if (wbLocale) {
  const wbCount = document.getElementById("wb-count");
  const wbFlaps = document.getElementById("wb-flaps");
  const wbCardinal = document.getElementById("wb-cardinal");
  const wbOrdinal = document.getElementById("wb-ordinal");
  const wbLocaleTag = document.getElementById("wb-locale-tag");
  const wbTable = document.getElementById("wb-table");

  const runPlural = () => {
    if (!engine) {
      setText(wbCardinal, "—");
      setText(wbOrdinal, "—");
      return;
    }
    const count = parseCount(wbCount.value);
    const result = JSON.parse(engine.browser_plural(wbLocale.value, count));
    if (!result.ok) {
      setText(wbLocaleTag, "INVALID");
      setText(wbCardinal, "—");
      setText(wbOrdinal, "—");
      setHTML(
        wbTable,
        `<div class="wb-empty">${esc(result.error)}</div>`
      );
      setFlaps(wbFlaps, "");
      return;
    }
    setText(wbLocaleTag, result.locale);
    setText(wbCardinal, result.cardinal);
    setText(wbOrdinal, result.ordinal);
    setFlaps(wbFlaps, result.cardinal);
    setHTML(
      wbTable,
      result.table
        .map((row) => {
          const active = row.n === result.count ? " on" : "";
          return `<div class="count-cell${active}"><b>${row.n}</b>${esc(row.category)}</div>`;
        })
        .join("")
    );
  };

  [wbLocale, wbCount].forEach((el) => {
    el.addEventListener("input", runPlural);
  });
  runPlural();
}

// ------------------------------------------------------------ workbench: catalog
const wbCatLocale = document.getElementById("wb-cat-locale");
if (wbCatLocale) {
  const wbCatCount = document.getElementById("wb-cat-count");
  const wbCatName = document.getElementById("wb-cat-name");
  const wbCatKey = document.getElementById("wb-cat-key");
  const wbPoSource = document.getElementById("wb-po-source");
  const wbFtlSource = document.getElementById("wb-ftl-source");
  const wbIcuPattern = document.getElementById("wb-icu-pattern");
  const wbCatStatus = document.getElementById("wb-cat-status");
  const wbCatEntry = document.getElementById("wb-cat-entry");
  const wbCatFormatted = document.getElementById("wb-cat-formatted");
  const tabs = Array.from(document.querySelectorAll(".seg-tab[data-cat-kind]"));
  const kindFields = Array.from(document.querySelectorAll("[data-kind-show]"));
  let kind = "po";

  const setKind = (next) => {
    kind = next;
    tabs.forEach((tab) => {
      const active = tab.getAttribute("data-cat-kind") === kind;
      tab.classList.toggle("is-active", active);
      tab.setAttribute("aria-pressed", String(active));
    });
    kindFields.forEach((field) => {
      const kinds = field.getAttribute("data-kind-show").split(/\s+/);
      field.hidden = !kinds.includes(kind);
    });
    runCatalog();
  };

  const showError = (message) => {
    setText(wbCatStatus, "INPUT ERROR");
    wbCatStatus.classList.add("missing");
    setText(wbCatEntry, message);
    setText(wbCatFormatted, "—");
  };

  const runCatalog = () => {
    if (!engine) {
      setText(wbCatStatus, "ENGINE NOT BUILT");
      setText(wbCatEntry, "—");
      setText(wbCatFormatted, "—");
      return;
    }
    const locale = wbCatLocale.value;
    const count = parseCount(wbCatCount.value);
    const name = wbCatName.value;

    if (kind === "icu") {
      const pattern = wbIcuPattern.value;
      const result = JSON.parse(
        engine.browser_format(locale, pattern, count, name)
      );
      if (!result.ok) {
        showError(result.error);
        return;
      }
      setText(wbCatStatus, `FORMATTED · ${result.cardinal}`);
      wbCatStatus.classList.remove("missing");
      setText(wbCatEntry, pattern);
      setText(wbCatFormatted, result.output);
      return;
    }

    const source = kind === "po" ? wbPoSource.value : wbFtlSource.value;
    const result = JSON.parse(
      engine.browser_catalog(
        locale,
        kind,
        source,
        wbCatKey.value,
        count,
        name
      )
    );
    if (!result.ok) {
      showError(result.error);
      return;
    }
    setText(
      wbCatStatus,
      `${result.found ? "FOUND" : "MISSING"} · ${result.cardinal}`
    );
    wbCatStatus.classList.toggle("missing", !result.found);
    setText(
      wbCatEntry,
      result.found
        ? result.entry
        : `No entry stored for key "${wbCatKey.value}".`
    );
    setText(wbCatFormatted, result.found ? result.formatted : "—");
  };

  tabs.forEach((tab, index) => {
    tab.addEventListener("click", () => {
      setKind(tab.getAttribute("data-cat-kind"));
    });
    tab.addEventListener("keydown", (event) => {
      let nextIndex = null;
      if (event.key === "ArrowRight" || event.key === "ArrowDown") {
        nextIndex = (index + 1) % tabs.length;
      } else if (event.key === "ArrowLeft" || event.key === "ArrowUp") {
        nextIndex = (index - 1 + tabs.length) % tabs.length;
      } else if (event.key === "Home") {
        nextIndex = 0;
      } else if (event.key === "End") {
        nextIndex = tabs.length - 1;
      }
      if (nextIndex === null) return;
      event.preventDefault();
      const nextTab = tabs[nextIndex];
      nextTab.focus();
      setKind(nextTab.getAttribute("data-cat-kind"));
    });
  });
  [
    wbCatLocale,
    wbCatCount,
    wbCatName,
    wbCatKey,
    wbPoSource,
    wbFtlSource,
    wbIcuPattern,
  ].forEach((el) => {
    el.addEventListener("input", runCatalog);
  });
  setKind("po");
}
