// Shows the Impressum address after a real click. Declines for automated browsers.
// This is friction, not security: a disguised bot can still get through.
(function () {
  var BOTS = /bot\b|crawl|spider|scrap|headless|phantom|puppeteer|playwright|selenium|ChatGPT-User|Claude-User|Perplexity-User|Google-Extended|GoogleOther|Meta-External|Bytespider/i;

  function isAutomated(event) {
    return !event.isTrusted || navigator.webdriver === true || BOTS.test(navigator.userAgent);
  }

  function decode(text) {
    var bytes = Uint8Array.from(atob(text.trim()), function (c) { return c.charCodeAt(0); });
    return new TextDecoder().decode(bytes);
  }

  document.querySelectorAll(".show-address").forEach(function (box) {
    var button = box.querySelector("button");
    var message = box.querySelector(".show-address-message");
    button.hidden = false;

    button.addEventListener("click", function (event) {
      message.textContent = "";
      if (isAutomated(event)) {
        message.textContent = message.dataset.error;
        return;
      }
      fetch(box.dataset.src)
        .then(function (r) {
          if (!r.ok) throw new Error(r.status);
          return r.text();
        })
        .then(function (text) {
          var address = document.createElement("address");
          address.tabIndex = -1;
          decode(text).split("|").concat(box.dataset.country).forEach(function (line, i) {
            if (i) address.appendChild(document.createElement("br"));
            address.appendChild(document.createTextNode(line));
          });
          button.replaceWith(address);
          address.focus();
        })
        .catch(function () { message.textContent = message.dataset.error; });
    });
  });
})();
