// Shared page behaviour: scrollbar visibility, copy buttons, drag and
// select-all guards, and scroll-spy for guide/API navigation.
(function () {
  "use strict";

  var root = document.documentElement;

  // Whole-page scrollbar: hidden while at the top, shown once the page moves.
  function markTop() {
    root.classList.toggle("at-top", window.scrollY === 0);
  }
  window.addEventListener("scroll", markTop, { passive: true });
  markTop();

  // No ghost dragging of images, icons, links, or decorative marks.
  document.addEventListener("dragstart", function (event) {
    var target = event.target;
    if (target && target.closest && target.closest("img, svg, canvas, a")) {
      event.preventDefault();
    }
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
      var old = button.textContent;
      var done = function () {
        button.textContent = "COPIED";
        setTimeout(function () { button.textContent = old; }, 1300);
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
    var observer = new IntersectionObserver(function (entries) {
      for (var k = 0; k < entries.length; k++) {
        if (entries[k].isIntersecting) {
          var link = map[entries[k].target.id];
          if (!link) continue;
          var all = document.querySelectorAll(".guide-route a.is-active, .api-group li a.is-active");
          for (var m = 0; m < all.length; m++) all[m].classList.remove("is-active");
          link.classList.add("is-active");
        }
      }
    }, { rootMargin: "-96px 0px -68% 0px", threshold: 0 });
    for (var n = 0; n < targets.length; n++) observer.observe(targets[n]);
  }
})();
