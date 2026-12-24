/* TicketFlow v1.4.0 — accessible select popover (FIX10).
 * Menus are portaled to document.body while open to avoid clipping,
 * stacking-context issues and hover gaps in settings cards.
 * Only one script owns dropdown positioning; no hover-close handlers.
 */
(() => {
    'use strict';

    const SELECTOR = '.app-content select:not([multiple]):not([size])';
    const instances = new Map();
    let opened = null;

    const close = (entry, focusButton = false) => {
        if (!entry || !entry.wrapper.classList.contains('is-open')) return;
        entry.wrapper.classList.remove('is-open');
        entry.button.setAttribute('aria-expanded', 'false');
        entry.menu.classList.remove('tf-select-popover');
        entry.menu.style.removeProperty('position');
        entry.menu.style.removeProperty('left');
        entry.menu.style.removeProperty('top');
        entry.menu.style.removeProperty('bottom');
        entry.menu.style.removeProperty('right');
        entry.menu.style.removeProperty('width');
        entry.menu.style.removeProperty('max-height');
        entry.menu.style.removeProperty('z-index');
        if (entry.menu.parentElement !== entry.wrapper) entry.wrapper.appendChild(entry.menu);
        if (opened === entry) opened = null;
        if (focusButton) entry.button.focus({ preventScroll: true });
    };

    const position = (entry) => {
        if (!entry || !entry.wrapper.classList.contains('is-open')) return;
        if (!entry.button.isConnected) { close(entry); return; }
        const rect = entry.button.getBoundingClientRect();
        const margin = 8;
        const gap = 4;
        const viewportW = window.innerWidth;
        const viewportH = window.innerHeight;
        const spaceBelow = viewportH - rect.bottom - margin - gap;
        const spaceAbove = rect.top - margin - gap;
        const useAbove = spaceBelow < 150 && spaceAbove > spaceBelow;
        const available = Math.max(72, useAbove ? spaceAbove : spaceBelow);
        const desired = Math.min(300, available, Math.max(46, entry.menu.scrollHeight));
        const width = Math.min(Math.max(160, rect.width), viewportW - margin * 2);
        const left = Math.max(margin, Math.min(rect.left, viewportW - width - margin));
        const top = useAbove
            ? Math.max(margin, rect.top - gap - desired)
            : Math.min(viewportH - margin - desired, rect.bottom + gap);
        Object.assign(entry.menu.style, {
            position: 'fixed',
            left: `${Math.round(left)}px`,
            top: `${Math.round(top)}px`,
            bottom: 'auto',
            right: 'auto',
            width: `${Math.round(width)}px`,
            maxHeight: `${Math.round(desired)}px`,
            zIndex: '2147483000'
        });
    };

    const refresh = (entry) => {
        const { select, value, menu, button, wrapper } = entry;
        const selected = select.options[select.selectedIndex];
        value.textContent = selected ? selected.textContent : '';
        wrapper.classList.toggle('is-disabled', select.disabled);
        button.disabled = select.disabled;
        menu.replaceChildren();

        Array.from(select.options).forEach((option, index) => {
            const item = document.createElement('button');
            item.type = 'button';
            item.className = 'tf-select-option';
            item.setAttribute('role', 'option');
            item.setAttribute('aria-selected', option.selected ? 'true' : 'false');
            item.dataset.index = String(index);
            item.dataset.value = option.value;
            item.textContent = option.textContent;
            item.disabled = option.disabled;
            if (option.selected) item.classList.add('is-selected');
            item.addEventListener('click', (event) => {
                event.stopPropagation();
                if (option.disabled) return;
                select.selectedIndex = index;
                select.dispatchEvent(new Event('input', { bubbles: true }));
                select.dispatchEvent(new Event('change', { bubbles: true }));
                refresh(entry);
                close(entry, true);
            });
            menu.appendChild(item);
        });
        if (entry === opened) position(entry);
    };

    const open = (entry) => {
        if (!entry || entry.select.disabled) return;
        if (opened && opened !== entry) close(opened);
        entry.wrapper.classList.add('is-open');
        entry.button.setAttribute('aria-expanded', 'true');
        entry.menu.classList.add('tf-select-popover');
        // A body-level portal is necessary: fixed menus otherwise inherit
        // transforms/overflow from cards and appear to disappear on hover.
        document.body.appendChild(entry.menu);
        opened = entry;
        position(entry);
        const selected = entry.menu.querySelector('.is-selected');
        if (selected) {
            entry.menu.scrollTop = Math.max(0,
                selected.offsetTop - entry.menu.clientHeight / 2 + selected.clientHeight / 2);
        }
    };

    const build = (select) => {
        if (!(select instanceof HTMLSelectElement) || select.dataset.tfSelectReady === '1') return;
        select.dataset.tfSelectReady = '1';
        const wrapper = document.createElement('div');
        wrapper.className = 'tf-select';
        if (select.disabled) wrapper.classList.add('is-disabled');

        const button = document.createElement('button');
        button.type = 'button';
        button.className = 'tf-select-button';
        button.setAttribute('aria-haspopup', 'listbox');
        button.setAttribute('aria-expanded', 'false');
        button.setAttribute('aria-label',
            select.labels?.[0]?.textContent?.trim() || select.name || 'Sélectionner');

        const value = document.createElement('span');
        value.className = 'tf-select-value';
        const chevron = document.createElement('i');
        chevron.className = 'fa-solid fa-chevron-down tf-select-chevron';
        chevron.setAttribute('aria-hidden', 'true');
        button.append(value, chevron);

        const menu = document.createElement('div');
        menu.className = 'tf-select-menu';
        menu.setAttribute('role', 'listbox');
        const entry = { select, wrapper, button, menu, value };

        button.addEventListener('click', (event) => {
            event.stopPropagation();
            if (wrapper.classList.contains('is-open')) close(entry);
            else open(entry);
        });

        button.addEventListener('keydown', (event) => {
            if (event.key === 'Escape') { close(entry, true); return; }
            if (event.key === 'Enter' || event.key === ' ' || event.key === 'ArrowDown') {
                if (!wrapper.classList.contains('is-open')) {
                    event.preventDefault();
                    open(entry);
                }
            }
        });
        menu.addEventListener('keydown', (event) => {
            if (event.key === 'Escape') { event.preventDefault(); close(entry, true); }
        });
        select.addEventListener('change', () => refresh(entry));
        select.addEventListener('tf-select-refresh', () => refresh(entry));

        select.parentNode.insertBefore(wrapper, select);
        wrapper.append(select, button, menu);
        select.classList.add('tf-native-select');
        instances.set(select, entry);
        refresh(entry);
    };

    const init = (root = document) => {
        if (root.matches?.(SELECTOR)) build(root);
        root.querySelectorAll?.(SELECTOR).forEach(build);
    };

    document.addEventListener('pointerdown', (event) => {
        if (!opened) return;
        // A portaled menu is not contained in the original .tf-select wrapper.
        if (opened.menu.contains(event.target) || opened.button.contains(event.target)) return;
        close(opened);
    }, true);

    document.addEventListener('keydown', (event) => {
        if (event.key === 'Escape' && opened) close(opened, true);
    });
    const reposition = () => { if (opened) position(opened); };
    window.addEventListener('resize', reposition, { passive: true });
    window.addEventListener('scroll', reposition, { capture: true, passive: true });

    if (document.readyState === 'loading')
        document.addEventListener('DOMContentLoaded', () => init(), { once: true });
    else init();

    new MutationObserver((mutations) => {
        for (const mutation of mutations) {
            for (const node of mutation.addedNodes) {
                if (!(node instanceof Element)) continue;
                init(node);
            }
        }
        if (opened && !opened.button.isConnected) close(opened);
    }).observe(document.documentElement, { childList: true, subtree: true });
})();
