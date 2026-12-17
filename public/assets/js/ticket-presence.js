(() => {
  'use strict';
  const panel = document.querySelector('[data-ticket-presence]');
  const number = window.TICKETFLOW_TICKET_NUMBER;
  const csrf = window.TICKETFLOW_PRESENCE_CSRF;
  if (!panel || !number || !csrf || !window.crypto?.getRandomValues) return;

  const tokenBytes = new Uint8Array(16);
  crypto.getRandomValues(tokenBytes);
  const tabToken = Array.from(tokenBytes, v => v.toString(16).padStart(2, '0')).join('');
  const endpoint = 'api/ticket-presence.php';
  const isEnglish = (document.documentElement.lang || 'fr').toLowerCase().startsWith('en');
  let busy = false;
  let active = false;

  const draw = (viewers) => {
    // Le fragment de ticket peut être remplacé par live-ticket.js : rechercher le panneau à chaque rendu.
    const el = document.querySelector('[data-ticket-presence]');
    if (!el) return;
    const list = el.querySelector('[data-presence-list]');
    if (!list) return;
    list.replaceChildren();
    if (!viewers.length) {
      const message = document.createElement('span');
      message.className = 'tf-presence-muted';
      message.textContent = isEnglish ? 'No other viewers right now.' : 'Aucune autre personne en ce moment.';
      list.appendChild(message);
      return;
    }
    for (const person of viewers) {
      const chip = document.createElement('span');
      chip.className = 'tf-presence-person';
      const dot = document.createElement('span');
      dot.className = 'tf-presence-dot';
      dot.setAttribute('aria-hidden', 'true');
      const strong = document.createElement('strong');
      strong.textContent = String(person.name || '');
      const role = document.createElement('span');
      role.className = 'tf-presence-role';
      role.textContent = String(person.role || '');
      chip.append(dot, strong, role);
      list.appendChild(chip);
    }
  };

  const payload = (action) => new URLSearchParams({number: String(number), csrf_token: String(csrf), tab_token: tabToken, action});
  const heartbeat = async () => {
    if (busy || document.hidden) return;
    busy = true;
    try {
      const response = await fetch(endpoint, {
        method: 'POST', credentials: 'same-origin', cache: 'no-store',
        headers: {'Content-Type':'application/x-www-form-urlencoded; charset=UTF-8', Accept:'application/json'},
        body: payload('heartbeat')
      });
      if (!response.ok) return;
      const data = await response.json();
      if (data.ok && Array.isArray(data.viewers)) {
        active = true;
        draw(data.viewers);
      }
    } catch (_) {
      // Une coupure réseau n'affecte pas les tickets.
    } finally { busy = false; }
  };

  const leave = () => {
    if (!active) return;
    active = false;
    // keepalive favorise le nettoyage à la fermeture de l'onglet.
    fetch(endpoint, {
      method: 'POST', credentials: 'same-origin', keepalive: true,
      headers: {'Content-Type':'application/x-www-form-urlencoded; charset=UTF-8'},
      body: payload('leave')
    }).catch(() => {});
  };

  document.addEventListener('visibilitychange', () => {
    if (document.hidden) leave();
    else heartbeat();
  });
  window.addEventListener('pagehide', leave);
  heartbeat();
  setInterval(heartbeat, 12000);
})();
