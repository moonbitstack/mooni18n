// Shared page behaviour: scrollbar visibility, route progress, copy buttons,
// drag and selection guards, and scroll-spy for guide and API navigation.
(function () {
  "use strict";

  var root = document.documentElement;

  // Whole-page scrollbar: hidden while at the top, plus a thin route progress
  // rail under the sticky signboard.
  function markScroll() {
    root.classList.toggle("at-top", window.scrollY === 0);
    var max = document.documentElement.scrollHeight - window.innerHeight;
    var pct = max > 0 ? Math.min(100, Math.max(0, (window.scrollY / max) * 100)) : 0;
    root.style.setProperty("--scroll-progress", pct.toFixed(2) + "%");
  }
  window.addEventListener("scroll", markScroll, { passive: true });
  window.addEventListener("resize", markScroll, { passive: true });
  markScroll();

  // No ghost dragging of images, icons, links, or decorative marks.
  document.addEventListener("dragstart", function (event) {
    var target = event.target;
    if (target && target.closest && target.closest("img, svg, canvas, a")) {
      event.preventDefault();
    }
  });

  // Keep selection out of every non-interactive region, including drag
  // selection started outside the explicitly selectable fields.
  document.addEventListener("selectstart", function (event) {
    var target = event.target;
    if (!target || !target.closest) return;
    if (!target.closest("pre, code, input, textarea")) event.preventDefault();
  });

  // Ctrl/Cmd+A outside inputs: never select the whole page. Inside a code
  // block, select just that block.
  document.addEventListener("keydown", function (event) {
    if (!(event.key === "a" || event.key === "A")) return;
    if (!(event.ctrlKey || event.metaKey) || event.altKey) return;
    var active = document.activeElement;
    if (active && (
      active.tagName === "INPUT" ||
      active.tagName === "TEXTAREA" ||
      active.isContentEditable
    )) {
      return;
    }
    event.preventDefault();
    var selection = window.getSelection ? window.getSelection() : null;
    if (!selection || selection.rangeCount === 0) return;
    var node = selection.anchorNode;
    while (node && node !== document.body) {
      if (node.nodeType === 1 && node.tagName === "PRE") {
        var range = document.createRange();
        range.selectNodeContents(node);
        selection.removeAllRanges();
        selection.addRange(range);
        return;
      }
      node = node.parentNode;
    }
  });

  // Copy buttons on code panels.
  var copyButtons = document.querySelectorAll(".copy-btn");
  for (var i = 0; i < copyButtons.length; i++) {
    copyButtons[i].addEventListener("click", function () {
      var panel = this.closest(".code-panel") || this.closest(".code-wrap");
      var code = panel ? panel.querySelector("pre") : null;
      if (!code) return;
      var button = this;
      var old = button.getAttribute("data-label") || button.textContent;
      button.setAttribute("data-label", old);
      clearTimeout(button._copyTimer);
      var done = function () {
        button.textContent = "COPIED";
        button.classList.add("is-copied");
        button._copyTimer = setTimeout(function () {
          button.textContent = old;
          button.classList.remove("is-copied");
        }, 1400);
      };
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(code.innerText).then(done, function () {
          fallbackCopy(code.innerText);
          done();
        });
      } else {
        fallbackCopy(code.innerText);
        done();
      }
    });
  }
  // Copy-to-clipboard command plates (for example the install command).
  var copyPlates = document.querySelectorAll("[data-copy-text]");
  for (var p = 0; p < copyPlates.length; p++) {
    copyPlates[p].addEventListener("click", function () {
      var plate = this;
      var text = plate.getAttribute("data-copy-text") || "";
      var badge = plate.querySelector(".install-copy");
      var original = badge ? badge.textContent : "COPY";
      var finish = function () {
        plate.classList.add("is-copied");
        if (badge) badge.textContent = "COPIED";
        clearTimeout(plate._copyTimer);
        plate._copyTimer = setTimeout(function () {
          plate.classList.remove("is-copied");
          if (badge) badge.textContent = original;
        }, 1400);
      };
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(text).then(finish, function () {
          fallbackCopy(text);
          finish();
        });
      } else {
        fallbackCopy(text);
        finish();
      }
    });
  }

  function fallbackCopy(text) {
    var area = document.createElement("textarea");
    area.value = text;
    area.setAttribute("readonly", "");
    area.style.position = "fixed";
    area.style.left = "-9999px";
    document.body.appendChild(area);
    area.select();
    try { document.execCommand("copy"); } catch (e) { /* ignore */ }
    document.body.removeChild(area);
  }

  // Scroll-spy for guide route and API index links.
  var links = document.querySelectorAll(".guide-route a[href^='#'], .api-group li a[href^='#']");
  if (links.length && "IntersectionObserver" in window) {
    var map = {};
    var targets = [];
    for (var j = 0; j < links.length; j++) {
      var id = links[j].getAttribute("href").slice(1);
      var el = document.getElementById(id);
      if (!el) continue;
      map[id] = links[j];
      targets.push(el);
    }
    var setActive = function (link) {
      if (!link) return;
      var all = document.querySelectorAll(".guide-route a.is-active, .api-group li a.is-active");
      for (var m = 0; m < all.length; m++) {
        all[m].classList.remove("is-active");
        all[m].removeAttribute("aria-current");
      }
      link.classList.add("is-active");
      link.setAttribute("aria-current", "location");
      var groups = document.querySelectorAll(".api-group.is-current");
      for (var g = 0; g < groups.length; g++) groups[g].classList.remove("is-current");
      var group = link.closest ? link.closest(".api-group") : null;
      if (group) group.classList.add("is-current");
    };
    var observer = new IntersectionObserver(function (entries) {
      for (var k = 0; k < entries.length; k++) {
        if (entries[k].isIntersecting) setActive(map[entries[k].target.id]);
      }
    }, { rootMargin: "-96px 0px -66% 0px", threshold: 0 });
    for (var n = 0; n < targets.length; n++) observer.observe(targets[n]);
    if (!document.querySelector(".api-group.is-current")) {
      var firstGroup = document.querySelector(".api-group");
      if (firstGroup) firstGroup.classList.add("is-current");
    }
  }
})();
