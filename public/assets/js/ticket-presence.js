/* TicketFlow v1.4.0 — Ticket presence FIX15.
   Registration and viewer refresh happen automatically without page reload.
   The server remains the source of truth and enforces ticket permissions. */
(() => {
  'use strict';
  const number = window.TICKETFLOW_TICKET_NUMBER;
  const csrf = window.TICKETFLOW_PRESENCE_CSRF;
  if (!number || !csrf || !window.crypto?.getRandomValues) return;

  const bytes = new Uint8Array(16);
  window.crypto.getRandomValues(bytes);
  const tabToken = Array.from(bytes, b => b.toString(16).padStart(2, '0')).join('');
  const endpoint = 'api/ticket-presence.php';
  const english = (document.documentElement.lang || 'fr').toLowerCase().startsWith('en');
  const intervalMs = 3500;
  let inFlight = false;
  let registered = false;
  let previousState = '';
  let lastPanel = null;
  let disposed = false;

  const activePanel = () => document.querySelector('[data-ticket-presence]');
  const draw = (viewers) => {
    const panel = activePanel();
    if (!panel) return;
    const container = panel.querySelector('[data-presence-list]');
    if (!container) return;
    const safeViewers = viewers.filter(person => person && typeof person.name === 'string').slice(0, 50);
    const signature = JSON.stringify(safeViewers);
    if (signature === previousState && panel === lastPanel) return;
    previousState = signature;
    lastPanel = panel;
    container.replaceChildren();

    if (safeViewers.length === 0) {
      const empty = document.createElement('span');
      empty.className = 'tf-presence-muted';
      empty.textContent = english ? 'No other viewers right now.' : 'Aucune autre personne en ce moment.';
      container.appendChild(empty);
      return;
    }
    for (const person of safeViewers) {
      const chip = document.createElement('span');
      chip.className = 'tf-presence-person';
      const dot = document.createElement('span');
      dot.className = 'tf-presence-dot';
      dot.setAttribute('aria-hidden', 'true');
      const name = document.createElement('strong');
      name.textContent = person.name;
      const role = document.createElement('span');
      role.className = 'tf-presence-role';
      role.textContent = String(person.role || '');
      chip.append(dot, name, role);
      container.appendChild(chip);
    }
  };

  const body = (action) => new URLSearchParams({
    number: String(number), csrf_token: String(csrf),
    tab_token: tabToken, action
  });

  async function heartbeat() {
    if (disposed || inFlight || document.hidden) return;
    inFlight = true;
    try {
      const response = await fetch(endpoint, {
        method: 'POST',
        credentials: 'same-origin',
        cache: 'no-store',
        headers: {
          'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8',
          Accept: 'application/json'
        },
        body: body('heartbeat')
      });
      if (!response.ok) return;
      const data = await response.json();
      if (data.ok && Array.isArray(data.viewers)) {
        registered = true;
        draw(data.viewers);
      }
    } catch (_) {
      // Network problems must not prevent use of the ticket.
    } finally { inFlight = false; }
  }

  function leave() {
    if (!registered) return;
    registered = false;
    try {
      const payload = body('leave');
      // Keepalive works when navigating away, but a fresh heartbeat
      // automatically re-registers the current tab on focus.
      fetch(endpoint, {
        method: 'POST', credentials: 'same-origin',
        cache: 'no-store', keepalive: true,
        headers: { 'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8' },
        body: payload
      }).catch(() => {});
    } catch (_) {}
  }

  document.addEventListener('visibilitychange', () => {
    if (document.hidden) leave(); else heartbeat();
  });
  window.addEventListener('focus', heartbeat, { passive: true });
  window.addEventListener('pageshow', heartbeat, { passive: true });
  window.addEventListener('pagehide', () => {
    disposed = true;
    leave();
  });

  // live-ticket.js swaps the page fragment in place. Refresh immediately
  // after the new panel is inserted; do not make users reload manually.
  const ticketRoot = document.getElementById('live-ticket-root');
  if (ticketRoot) {
    new MutationObserver(() => {
      if (activePanel() !== lastPanel) {
        previousState = '';
        heartbeat();
      }
    }).observe(ticketRoot.parentElement || document.body, { childList: true });
  }

  heartbeat();
  window.setInterval(heartbeat, intervalMs);
})();
