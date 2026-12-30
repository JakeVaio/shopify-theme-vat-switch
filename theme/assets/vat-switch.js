(() => {
  const KEY = 'vat-mode';
  const root = document.documentElement;
  const getMode = () => (root.dataset.vat === 'ex' ? 'ex' : 'inc');

  function show(mode) {
    root.dataset.vat = mode;
    for (const element of document.querySelectorAll('vat-switch')) element.sync?.();
    document.dispatchEvent(new CustomEvent('vat:change', { detail: { mode } }));
  }

  function setMode(mode) {
    const next = mode === 'ex' ? 'ex' : 'inc';
    try {
      localStorage.setItem(KEY, next);
    } catch {
      // Storage can be blocked. The switch still works for this page.
    }
    show(next);
  }

  // The same sum as vat-price.liquid, for themes that draw prices in JavaScript.
  function split(cents, rate, pricesIncludeVat = true) {
    const scaled = Math.round(rate * 10000);
    if (!pricesIncludeVat) {
      const vat = Math.floor((cents * scaled * 2 + 1000000) / 2000000);
      return { inc: cents + vat, ex: cents, vat };
    }
    const divisor = 1000000 + scaled;
    const ex = Math.floor((cents * 2000000 + divisor) / (2 * divisor));
    return { inc: cents, ex, vat: cents - ex };
  }

  window.VatSwitch = { getMode, setMode, split };

  // A custom element, so it also works when the theme redraws the header.
  if (!customElements.get('vat-switch')) {
    customElements.define(
      'vat-switch',
      class extends HTMLElement {
        connectedCallback() {
          this.addEventListener('click', this);
          this.sync();
        }

        disconnectedCallback() {
          this.removeEventListener('click', this);
        }

        handleEvent(event) {
          if (event.target.closest('button')) setMode(getMode() === 'inc' ? 'ex' : 'inc');
        }

        sync() {
          this.querySelector('button')?.setAttribute('aria-checked', String(getMode() === 'inc'));
        }
      },
    );
  }

  // Keep other open tabs in step.
  window.addEventListener('storage', ({ key, newValue }) => {
    if (key === KEY && (newValue === 'inc' || newValue === 'ex')) show(newValue);
  });
})();
