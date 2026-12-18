// Live demos for mooni18n. Every selection, plural category and formatted
// string below is computed by the library compiled to docs/engine/mooni18n.js;
// this module only supplies demo inputs (headers, tags, sample catalogs and
// message patterns) and paints the returned JSON.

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

function flashTip(el, message, ms) {
  if (!el) return;
  el.textContent = message;
  clearTimeout(el._tipTimer);
  el._tipTimer = setTimeout(() => {
    if (el.textContent === message) el.textContent = "";
  }, ms || 2400);
}

// ------------------------------------------------------------ locale helpers
const RTL_LANGUAGES = ["ar", "he", "fa", "ur"];

function isRtlTag(tag) {
  const lang = String(tag || "").toLowerCase().split("-")[0];
  return RTL_LANGUAGES.indexOf(lang) !== -1;
}

function applyDirection(el, tag) {
  if (!el) return;
  const rtl = isRtlTag(tag);
  el.setAttribute("dir", rtl ? "rtl" : "ltr");
  if (tag) el.setAttribute("lang", tag);
}

const PLURAL_NAMES = ["zero", "one", "two", "few", "many", "other"];

const MESSAGE_PATTERNS = {
  en: "{name}: {count, plural, one{# file} other{# files}}",
  ja: "{name}：{count, plural, other{# 件のファイル}}",
  ko: "{name}: {count, plural, other{#개의 파일}}",
  fr: "{name} : {count, plural, one{# fichier} other{# fichiers}}",
  de: "{name}: {count, plural, one{# Datei} other{# Dateien}}",
  es: "{name}: {count, plural, one{# archivo} other{# archivos}}",
  pt: "{name}: {count, plural, one{# arquivo} other{# arquivos}}",
  it: "{name}: {count, plural, one{# file} other{# file}}",
  nl: "{name}: {count, plural, one{# bestand} other{# bestanden}}",
  ar: "{name}: {count, plural, zero{لا ملفات} one{ملف واحد} two{ملفان} few{# ملفات} many{# ملفًا} other{# ملف}}",
  ru: "{name}: {count, plural, one{# файл} few{# файла} many{# файлов} other{# файла}}",
  pl: "{name}: {count, plural, one{# plik} few{# pliki} many{# plików} other{# pliku}}",
  cs: "{name}: {count, plural, one{# soubor} few{# soubory} other{# souborů}}",
  cy: "{name}: {count, plural, zero{dim ffeiliau} one{# ffeil} two{# ffeil} few{# ffeil} many{# ffeil} other{# ffeil}}",
  hi: "{name}: {count, plural, one{# फ़ाइल} other{# फ़ाइलें}}",
  tr: "{name}: {count, plural, one{# dosya} other{# dosya}}",
};

function messagePatternFor(tag) {
  const lowered = String(tag || "").toLowerCase();
  if (lowered.indexOf("zh") === 0) {
    return /hant|tw|hk|mo/.test(lowered)
      ? "{name}：{count, plural, other{# 個檔案}}"
      : "{name}：{count, plural, other{# 个文件}}";
  }
  const lang = lowered.split("-")[0];
  return MESSAGE_PATTERNS[lang] || MESSAGE_PATTERNS.en;
}

// Find one representative count for every CLDR category of a locale by asking
// the compiled library. Results are cached per locale tag.
const pluralSampleCache = new Map();

function pluralSamples(locale) {
  const tag = String(locale || "").trim();
  if (!tag || !engine) return null;
  const key = tag.toLowerCase();
  if (pluralSampleCache.has(key)) return pluralSampleCache.get(key);
  const found = {};
  PLURAL_NAMES.forEach((name) => {
    found[name] = null;
  });
  let remaining = PLURAL_NAMES.length;
  for (let n = 0; n <= 200 && remaining > 0; n++) {
    const result = JSON.parse(engine.browser_plural(tag, n));
    if (!result.ok) {
      pluralSampleCache.set(key, null);
      return null;
    }
    if (PLURAL_NAMES.indexOf(result.cardinal) !== -1 && found[result.cardinal] == null) {
      found[result.cardinal] = n;
      remaining -= 1;
    }
  }
  pluralSampleCache.set(key, found);
  return found;
}

function availableCategories(samples) {
  return PLURAL_NAMES.filter((name) => samples && samples[name] != null).join(", ");
}

// ------------------------------------------------------------ accept helpers
function parseWeight(raw) {
  const match = /;\s*q=([0-9.]+)/i.exec(raw);
  if (!match) return 1;
  const value = Number.parseFloat(match[1]);
  return Number.isFinite(value) ? value : 1;
}

function formatWeight(value) {
  if (value >= 1) return "1";
  if (value <= 0) return "0";
  return String(Math.round(value * 1000) / 1000);
}

function boostAccept(accept, targetTag) {
  const items = String(accept || "")
    .split(",")
    .map((part) => part.trim())
    .filter(Boolean)
    .map((item) => ({
      tag: item.split(";")[0].trim(),
      q: parseWeight(item),
    }));
  const index = items.findIndex(
    (item) => item.tag.toLowerCase() === String(targetTag).toLowerCase()
  );
  if (index < 0) return accept;
  const target = items.splice(index, 1)[0];
  target.q = 1;
  items.unshift(target);
  return items.map((item) => item.tag + ";q=" + formatWeight(item.q)).join(", ");
}

// ------------------------------------------------------------ flap board helper
function setFlaps(container, active, locale, samples) {
  if (!container) return;
  const previous = container.getAttribute("data-active") || "";
  const next = active || "";
  const flaps = container.querySelectorAll("[data-cat]");
  flaps.forEach((flap) => {
    const cat = flap.getAttribute("data-cat");
    const isOn = cat === next;
    flap.classList.toggle("on", isOn);
    if (isOn && next !== previous) {
      flap.classList.remove("is-flipping");
      void flap.offsetWidth;
      flap.classList.add("is-flipping");
    }
    const sample = samples ? samples[cat] : null;
    const absent = !!(samples && sample == null);
    flap.classList.toggle("is-empty", absent && !isOn);
    if (flap.tagName === "BUTTON") {
      flap.setAttribute("aria-pressed", String(isOn));
      const hint = flap.querySelector(".hint");
      if (samples && hint) hint.textContent = absent ? "\u2014" : String(sample);
      if (samples) {
        flap.title = absent
          ? locale + ' has no "' + cat + '" plural category'
          : "Set count to " + sample + " \u2192 " + cat + " in " + locale;
      }
    }
  });
  container.setAttribute("data-active", next);
}

function wireFlapPicker(container, getLocale, setCount, tip) {
  if (!container) return;
  container.addEventListener("click", (event) => {
    const flap = event.target.closest ? event.target.closest("[data-cat]") : null;
    if (!flap || !engine) return;
    const locale = getLocale();
    if (!locale) return;
    const cat = flap.getAttribute("data-cat");
    const samples = pluralSamples(locale);
    if (!samples) return;
    const sample = samples[cat];
    if (sample == null) {
      flap.classList.remove("is-refused");
      void flap.offsetWidth;
      flap.classList.add("is-refused");
      clearTimeout(flap._refuseTimer);
      flap._refuseTimer = setTimeout(() => flap.classList.remove("is-refused"), 460);
      flashTip(
        tip,
        locale + ' has no "' + cat + '" category; it uses ' + availableCategories(samples) + "."
      );
      return;
    }
    setCount(sample);
    flashTip(tip, "Count " + sample + " \u2192 " + cat + " in " + locale + ".");
  });
}

// ------------------------------------------------------------ home board
const HOME_SUPPORTED = "en-GB, ja-JP, zh-Hans, ar-EG, ru-RU, fr-FR, pl-PL, cy-GB";
const HOME_PRESETS = {
  ja: {
    accept: "ja-JP;q=0.9, en;q=0.6",
    supported: HOME_SUPPORTED,
    count: "3",
  },
  zh: {
    accept: "zh-CN;q=0.9, en;q=0.7",
    supported: HOME_SUPPORTED,
    count: "3",
  },
  hant: {
    accept: "zh-TW;q=0.9, en;q=0.5",
    supported: "en-GB, zh-Hant, ja-JP, ar-EG",
    count: "3",
  },
  ar: {
    accept: "ar-EG;q=0.9, en;q=0.4",
    supported: HOME_SUPPORTED,
    count: "3",
  },
  ru: {
    accept: "ru-RU;q=0.9, en;q=0.5",
    supported: HOME_SUPPORTED,
    count: "2",
  },
  pl: {
    accept: "pl-PL;q=0.9, de;q=0.5",
    supported: HOME_SUPPORTED,
    count: "3",
  },
  cy: {
    accept: "cy-GB;q=0.9, en;q=0.5",
    supported: HOME_SUPPORTED,
    count: "6",
  },
  fallback: {
    accept: "ko;q=0.9, th;q=0.7",
    supported: "en-GB, ja-JP, zh-Hans, fr-FR",
    count: "12",
  },
};

const homeAccept = document.getElementById("home-accept");
if (homeAccept) {
  const homeSupported = document.getElementById("home-supported");
  const homeCount = document.getElementById("home-count");
  const homeSelected = document.getElementById("home-selected");
  const homeFlag = document.getElementById("home-flag");
  const homeFlaps = document.getElementById("home-flaps");
  const homeMessage = document.getElementById("home-message");
  const homePrefs = document.getElementById("home-prefs");
  const homeTip = document.getElementById("home-tip");
  const homePresets = Array.from(document.querySelectorAll("[data-home-preset]"));

  const syncPresets = () => {
    homePresets.forEach((button) => {
      const preset = HOME_PRESETS[button.getAttribute("data-home-preset")];
      const active =
        !!preset &&
        homeAccept.value === preset.accept &&
        homeSupported.value === preset.supported &&
        homeCount.value === preset.count;
      button.classList.toggle("is-active", active);
      button.setAttribute("aria-pressed", String(active));
    });
  };

  const runHome = () => {
    syncPresets();
    if (homeTip) homeTip.textContent = "";
    if (!engine) {
      setText(homeSelected, "\u2014");
      setText(homeMessage, "Build the browser demo to run the live board.");
      homeFlag.classList.remove("fallback");
      setFlaps(homeFlaps, "", "", null);
      setHTML(homePrefs, "");
      return;
    }
    const count = parseCount(homeCount.value);
    const result = JSON.parse(
      engine.browser_negotiate(homeAccept.value, homeSupported.value, "en-GB")
    );
    if (!result.ok) {
      setText(homeSelected, "\u2014");
      setText(homeFlag, "INPUT ERROR");
      homeFlag.title = result.error;
      homeFlag.classList.remove("fallback");
      setText(homeMessage, result.error);
      applyDirection(homeMessage, "en");
      setHTML(homePrefs, "");
      setFlaps(homeFlaps, "", "", null);
      return;
    }
    setText(homeSelected, result.selected);
    setText(homeFlag, result.usedFallback ? "FALLBACK USED" : "DIRECT MATCH");
    homeFlag.title = result.usedFallback
      ? "No preference matched a supported tag, so the fallback locale was used."
      : "A requested preference matched a supported tag directly.";
    homeFlag.classList.toggle("fallback", result.usedFallback);
    setHTML(
      homePrefs,
      result.prefs
        .map(
          (pref) =>
            `<button type="button" class="db-pref ${esc(pref.state)}" data-boost="${esc(pref.raw)}" title="Boost ${esc(pref.raw)} to top priority">${esc(pref.raw)} \u00b7 q ${esc(pref.q)}</button>`
        )
        .join("")
    );

    const samples = pluralSamples(result.selected);
    const plural = JSON.parse(engine.browser_plural(result.selected, count));
    setFlaps(
      homeFlaps,
      plural.ok ? plural.cardinal : "",
      result.selected,
      samples
    );

    const pattern = messagePatternFor(result.selected);
    const formatted = JSON.parse(
      engine.browser_format(result.selected, pattern, count, "Leo")
    );
    if (formatted.ok) {
      applyDirection(homeMessage, result.selected);
      setText(homeMessage, formatted.output);
    } else {
      applyDirection(homeMessage, "en");
      setText(homeMessage, formatted.error);
    }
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
  homePrefs.addEventListener("click", (event) => {
    const button = event.target.closest ? event.target.closest("[data-boost]") : null;
    if (!button) return;
    homeAccept.value = boostAccept(homeAccept.value, button.getAttribute("data-boost"));
    runHome();
  });
  wireFlapPicker(
    homeFlaps,
    () => {
      const tag = (homeSelected.textContent || "").trim();
      return tag && tag !== "\u2014" ? tag : "";
    },
    (count) => {
      homeCount.value = String(count);
      runHome();
    },
    homeTip
  );
  runHome();
}

// ------------------------------------------------------------ workbench: negotiation
const WB_SUPPORTED = "en-GB, ja-JP, zh-Hans, ar-EG, ru-RU, fr-FR, pl-PL, cy-GB";
const NEGOTIATION_PRESETS = {
  ja: {
    accept: "ja-JP;q=0.9, ru;q=0.6, en;q=0.4",
    supported: WB_SUPPORTED,
    fallback: "en-GB",
  },
  zh: {
    accept: "zh-CN;q=0.9, en;q=0.7",
    supported: WB_SUPPORTED,
    fallback: "en-GB",
  },
  ar: {
    accept: "ar-EG;q=0.9, en;q=0.4",
    supported: WB_SUPPORTED,
    fallback: "en-GB",
  },
  ru: {
    accept: "ru;q=0.9, en;q=0.5",
    supported: WB_SUPPORTED,
    fallback: "en-GB",
  },
  fallback: {
    accept: "ko;q=0.9, th;q=0.7",
    supported: WB_SUPPORTED,
    fallback: "en-GB",
  },
};

const wbAccept = document.getElementById("wb-accept");
if (wbAccept) {
  const wbSupported = document.getElementById("wb-supported");
  const wbFallback = document.getElementById("wb-fallback");
  const wbSelected = document.getElementById("wb-selected");
  const wbFlag = document.getElementById("wb-flag");
  const wbSupportedList = document.getElementById("wb-supported-list");
  const wbPrefs = document.getElementById("wb-prefs");
  const routeButtons = Array.from(document.querySelectorAll("[data-route-preset]"));

  const syncRoutePresets = () => {
    routeButtons.forEach((button) => {
      const preset = NEGOTIATION_PRESETS[button.getAttribute("data-route-preset")];
      const active =
        !!preset &&
        wbAccept.value === preset.accept &&
        wbSupported.value.trim() === preset.supported &&
        wbFallback.value.trim() === preset.fallback;
      button.classList.toggle("is-active", active);
      button.setAttribute("aria-pressed", String(active));
    });
  };

  const runNegotiation = () => {
    syncRoutePresets();
    if (!engine) {
      setText(wbSelected, "\u2014");
      setHTML(wbPrefs, '<div class="wb-empty">Engine not built. See the strip above.</div>');
      setHTML(wbSupportedList, "");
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
      setText(wbSelected, "\u2014");
      setText(wbFlag, "INPUT ERROR");
      wbFlag.title = result.error;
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
    wbFlag.title = result.usedFallback
      ? "No preference matched a supported tag, so the fallback locale was used."
      : "A requested preference matched a supported tag directly.";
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
                item.tag !== item.raw ? ` <small>\u2192 ${esc(item.tag)}</small>` : "";
              const isFallback = item.tag === result.fallback;
              const title = isFallback
                ? `${esc(item.tag)} is the current fallback locale`
                : `Use ${esc(item.tag)} as the fallback locale`;
              return `<button type="button" class="tag-chip${isFallback ? " is-fallback" : ""}" data-use-fallback="${esc(item.tag)}" aria-pressed="${isFallback}" title="${title}">${esc(item.raw)}${canonical}</button>`;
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
                  ? "q=0 \u00b7 dropped"
                  : pref.state === "fallback"
                    ? "falls through to fallback"
                    : `matches ${esc(pref.matched)}`;
              return (
                `<button type="button" class="pref-row" data-boost="${esc(pref.raw)}" title="Boost ${esc(pref.raw)} to top priority">` +
                `<span class="pref-main"><span class="pref-tag">${esc(pref.raw)}</span>` +
                `<span class="pref-sub">q ${esc(pref.q)} \u00b7 ${match}</span></span>` +
                `<span class="pref-state ${esc(pref.state)}">${esc(pref.state)}</span>` +
                `</button>`
              );
            })
            .join("")
        : '<div class="wb-empty">Enter an Accept-Language value to trace the chain.</div>'
    );
  };

  [wbAccept, wbSupported, wbFallback].forEach((el) => {
    el.addEventListener("input", runNegotiation);
  });
  routeButtons.forEach((button) => {
    button.addEventListener("click", () => {
      const preset = NEGOTIATION_PRESETS[button.getAttribute("data-route-preset")];
      if (!preset) return;
      wbAccept.value = preset.accept;
      wbSupported.value = preset.supported;
      wbFallback.value = preset.fallback;
      runNegotiation();
    });
  });
  wbSupportedList.addEventListener("click", (event) => {
    const chip = event.target.closest ? event.target.closest("[data-use-fallback]") : null;
    if (!chip) return;
    wbFallback.value = chip.getAttribute("data-use-fallback");
    runNegotiation();
  });
  wbPrefs.addEventListener("click", (event) => {
    const row = event.target.closest ? event.target.closest("[data-boost]") : null;
    if (!row) return;
    wbAccept.value = boostAccept(wbAccept.value, row.getAttribute("data-boost"));
    runNegotiation();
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
  const wbPluralTip = document.getElementById("wb-plural-tip");
  const pluralChips = Array.from(
    document.querySelectorAll('[data-locale-target="wb-locale"]')
  );

  const syncChips = () => {
    const current = wbLocale.value.trim().toLowerCase();
    pluralChips.forEach((chip) => {
      const active = chip.getAttribute("data-locale").toLowerCase() === current;
      chip.classList.toggle("is-active", active);
      chip.setAttribute("aria-pressed", String(active));
    });
  };

  const runPlural = () => {
    syncChips();
    if (wbPluralTip) wbPluralTip.textContent = "";
    if (!engine) {
      setText(wbCardinal, "\u2014");
      setText(wbOrdinal, "\u2014");
      setFlaps(wbFlaps, "", "", null);
      return;
    }
    const count = parseCount(wbCount.value);
    const result = JSON.parse(engine.browser_plural(wbLocale.value, count));
    if (!result.ok) {
      setText(wbLocaleTag, "INVALID");
      setText(wbCardinal, "\u2014");
      setText(wbOrdinal, "\u2014");
      setHTML(
        wbTable,
        `<div class="wb-empty">${esc(result.error)}</div>`
      );
      setFlaps(wbFlaps, "", "", null);
      return;
    }
    setText(wbLocaleTag, result.locale);
    setText(wbCardinal, result.cardinal);
    setText(wbOrdinal, result.ordinal);
    const samples = pluralSamples(result.locale);
    setFlaps(wbFlaps, result.cardinal, result.locale, samples);
    setHTML(
      wbTable,
      result.table
        .map((row) => {
          const active = row.n === result.count;
          return `<button type="button" class="count-cell${active ? " on" : ""}" data-count="${row.n}" aria-pressed="${active}" title="Set count to ${row.n} (${esc(row.category)})"><b>${row.n}</b>${esc(row.category)}</button>`;
        })
        .join("")
    );
  };

  [wbLocale, wbCount].forEach((el) => {
    el.addEventListener("input", runPlural);
  });
  pluralChips.forEach((chip) => {
    chip.addEventListener("click", () => {
      wbLocale.value = chip.getAttribute("data-locale");
      runPlural();
    });
  });
  wbTable.addEventListener("click", (event) => {
    const cell = event.target.closest ? event.target.closest("[data-count]") : null;
    if (!cell) return;
    wbCount.value = cell.getAttribute("data-count");
    runPlural();
  });
  wireFlapPicker(
    wbFlaps,
    () => {
      const tag = (wbLocaleTag.textContent || "").trim();
      return tag && tag !== "\u2014" && tag !== "INVALID" ? tag : "";
    },
    (count) => {
      wbCount.value = String(count);
      runPlural();
    },
    wbPluralTip
  );
  runPlural();
}

// ------------------------------------------------------------ workbench: catalog
const CATALOG_SAMPLES = {
  ja: {
    greeting: "こんにちは、{name}",
    plural: "{count, plural, other{# 件のファイル}}",
    icu: "こんにちは、{name}。{count, plural, other{# 件のアイテム}}",
  },
  "zh-Hans": {
    greeting: "你好，{name}",
    plural: "{count, plural, other{# 个文件}}",
    icu: "{name}，你好：{count, plural, other{# 个项目}}。",
  },
  ar: {
    greeting: "مرحبًا {name}",
    plural:
      "{count, plural, zero{لا ملفات} one{ملف واحد} two{ملفان} few{# ملفات} many{# ملفًا} other{# ملف}}",
    icu: "مرحبًا {name}، {count, plural, zero{لا عناصر} one{عنصر واحد} two{عنصران} few{# عناصر} many{# عنصرًا} other{# عنصر}}.",
  },
  ru: {
    greeting: "Привет, {name}",
    plural:
      "{count, plural, one{# файл} few{# файла} many{# файлов} other{# файла}}",
    icu: "Привет, {name}: {count, plural, one{# элемент} few{# элемента} many{# элементов} other{# элемента}}.",
  },
  pl: {
    greeting: "Cześć, {name}",
    plural:
      "{count, plural, one{# plik} few{# pliki} many{# plików} other{# pliku}}",
    icu: "Cześć, {name}: {count, plural, one{# element} few{# elementy} many{# elementów} other{# elementu}}.",
  },
  cs: {
    greeting: "Ahoj, {name}",
    plural: "{count, plural, one{# soubor} few{# soubory} other{# souborů}}",
    icu: "Ahoj, {name}: {count, plural, one{# soubor} few{# soubory} other{# souborů}}.",
  },
  cy: {
    greeting: "Helo, {name}",
    plural:
      "{count, plural, zero{dim ffeiliau} one{# ffeil} two{# ffeil} few{# ffeil} many{# ffeil} other{# ffeil}}",
    icu: "Helo, {name}: {count, plural, zero{dim eitemau} one{# eitem} two{# eitem} few{# eitem} many{# eitem} other{# eitem}}.",
  },
  fr: {
    greeting: "Bonjour, {name}",
    plural: "{count, plural, one{# fichier} other{# fichiers}}",
    icu: "Bonjour {name}, {count, plural, one{# élément} other{# éléments}} en attente.",
  },
  de: {
    greeting: "Hallo, {name}",
    plural: "{count, plural, one{# Datei} other{# Dateien}}",
    icu: "Hallo {name}, {count, plural, one{# Element} other{# Elemente}} bereit.",
  },
  en: {
    greeting: "Hello, {name}",
    plural: "{count, plural, one{# file} other{# files}}",
    icu: "Hi {name}, {count, plural, one{# item} other{# items}} ready.",
  },
};

function buildCatalogSource(sample, kind) {
  if (kind === "po") {
    return (
      'msgid "hello"\nmsgstr "' +
      sample.greeting +
      '"\n\nmsgid "files"\nmsgstr "' +
      sample.plural +
      '"'
    );
  }
  if (kind === "ftl") {
    const fluentGreeting = sample.greeting.replace("{name}", "{ $name }");
    return "welcome = " + fluentGreeting + "\nfiles = " + sample.plural;
  }
  return sample.icu;
}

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
  const catalogChips = Array.from(
    document.querySelectorAll('[data-locale-target="wb-cat-locale"]')
  );
  let kind = "po";

  const syncCatalogChips = () => {
    const current = wbCatLocale.value.trim().toLowerCase();
    catalogChips.forEach((chip) => {
      const active = chip.getAttribute("data-locale").toLowerCase() === current;
      chip.classList.toggle("is-active", active);
      chip.setAttribute("aria-pressed", String(active));
    });
  };

  const showError = (message) => {
    setText(wbCatStatus, "INPUT ERROR");
    wbCatStatus.classList.add("missing");
    setText(wbCatEntry, message);
    setText(wbCatFormatted, "\u2014");
  };

  const loadCatalogSample = (key) => {
    const sample = CATALOG_SAMPLES[key];
    if (!sample) return;
    wbCatLocale.value = key;
    wbPoSource.value = buildCatalogSource(sample, "po");
    wbFtlSource.value = buildCatalogSource(sample, "ftl");
    wbIcuPattern.value = sample.icu;
    syncCatalogChips();
    runCatalog();
  };

  const runCatalog = () => {
    syncCatalogChips();
    if (!engine) {
      setText(wbCatStatus, "ENGINE NOT BUILT");
      setText(wbCatEntry, "\u2014");
      setText(wbCatFormatted, "\u2014");
      return;
    }
    const locale = wbCatLocale.value;
    const count = parseCount(wbCatCount.value);
    const name = wbCatName.value;
    // Templates stay in source order; only the formatted preview follows RTL.
    wbCatEntry.setAttribute("dir", "ltr");
    wbCatEntry.removeAttribute("lang");
    applyDirection(wbCatFormatted, locale);

    if (kind === "icu") {
      const pattern = wbIcuPattern.value;
      const result = JSON.parse(
        engine.browser_format(locale, pattern, count, name)
      );
      if (!result.ok) {
        showError(result.error);
        return;
      }
      setText(wbCatStatus, `FORMATTED \u00b7 ${result.cardinal}`);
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
      `${result.found ? "FOUND" : "MISSING"} \u00b7 ${result.cardinal}`
    );
    wbCatStatus.classList.toggle("missing", !result.found);
    setText(
      wbCatEntry,
      result.found
        ? result.entry
        : `No entry stored for key "${wbCatKey.value}".`
    );
    setText(wbCatFormatted, result.found ? result.formatted : "\u2014");
  };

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
  catalogChips.forEach((chip) => {
    chip.addEventListener("click", () => {
      loadCatalogSample(chip.getAttribute("data-locale"));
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
