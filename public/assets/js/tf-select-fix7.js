
/* TICKETFLOW_FIX7_SELECT_START */
(() => {
  'use strict';
  const place = (wrapper) => {
    if (!wrapper?.classList.contains('is-open')) return;
    const button = wrapper.querySelector('.tf-select-button');
    const menu = wrapper.querySelector('.tf-select-menu');
    if (!button || !menu) return;
    const rect = button.getBoundingClientRect();
    const availableBelow = window.innerHeight - rect.bottom - 12;
    const availableAbove = rect.top - 12;
    const height = Math.min(300, Math.max(120, availableBelow >= 160 ? availableBelow : Math.max(availableAbove, 120)));
    const above = availableBelow < 160 && availableAbove > availableBelow;
    const width = Math.max(rect.width, 160);
    const left = Math.max(8, Math.min(rect.left, window.innerWidth - width - 8));
    menu.style.position = 'fixed';
    menu.style.left = `${left}px`;
    menu.style.right = 'auto';
    menu.style.top = above ? 'auto' : `${rect.bottom + 5}px`;
    menu.style.bottom = above ? `${window.innerHeight - rect.top + 5}px` : 'auto';
    menu.style.width = `${Math.min(width, window.innerWidth - 16)}px`;
    menu.style.maxHeight = `${height}px`;
    menu.style.zIndex = '12001';
  };
  // Capture + deferred placement: allow the original custom-selects handler to open first.
  document.addEventListener('click', (event) => {
    const button = event.target.closest?.('.tf-select-button');
    if (button) {
      const wrapper = button.closest('.tf-select');
      setTimeout(() => place(wrapper), 0);
    }
  }, true);
  document.addEventListener('keydown', (event) => {
    if (event.key === 'Enter' || event.key === ' ' || event.key === 'ArrowDown') {
      const wrapper = event.target.closest?.('.tf-select');
      if (wrapper) setTimeout(() => place(wrapper), 0);
    }
  }, true);
  const refresh = () => document.querySelectorAll('.tf-select.is-open').forEach(place);
  window.addEventListener('resize', refresh, {passive: true});
  window.addEventListener('scroll', refresh, {capture: true, passive: true});
})();
/* TICKETFLOW_FIX7_SELECT_END */
