(function () {
  'use strict';

  const toastEl = document.getElementById('toast');
  let toastTimer = null;

  function showToast(msg) {
    if (!toastEl) return;
    toastEl.textContent = msg;
    toastEl.classList.add('is-visible');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toastEl.classList.remove('is-visible'), 2000);
  }

  async function copyText(text, msg) {
    try {
      if (navigator.clipboard && window.isSecureContext) {
        await navigator.clipboard.writeText(text);
      } else {
        const ta = document.createElement('textarea');
        ta.value = text;
        ta.style.position = 'fixed';
        ta.style.opacity = '0';
        document.body.appendChild(ta);
        ta.select();
        document.execCommand('copy');
        ta.remove();
      }
      showToast(msg);
    } catch (e) {
      showToast('Copy failed');
    }
  }

  // Copy email
  document.querySelectorAll('.copy-email-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      const email = btn.getAttribute('data-email');
      if (email) copyText(email, 'Email copied: ' + email);
    });
  });

  // News expand / collapse
  const toggleNewsBtn = document.getElementById('toggle-news-btn');
  const extraNews = document.querySelectorAll('.is-extra-news');
  if (toggleNewsBtn) {
    if (extraNews.length === 0) {
      toggleNewsBtn.parentElement.style.display = 'none';
    } else {
      const label = toggleNewsBtn.querySelector('.toggle-label');
      label.textContent = 'Show ' + extraNews.length + ' older news ↓';
      toggleNewsBtn.addEventListener('click', () => {
        const expanded = toggleNewsBtn.getAttribute('data-expanded') === 'true';
        extraNews.forEach((el) => el.classList.toggle('is-hidden', expanded));
        toggleNewsBtn.setAttribute('data-expanded', String(!expanded));
        label.textContent = expanded
          ? 'Show ' + extraNews.length + ' older news ↓'
          : 'Hide older news ↑';
      });
    }
  }

  // Auto-highlight owner's name in publication author lists
  const pubList = document.getElementById('pub-list');
  if (pubList) {
    const selfName = pubList.getAttribute('data-self-name');
    if (selfName) {
      const escaped = selfName.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
      const regex = new RegExp('(' + escaped + ')', 'g');
      pubList.querySelectorAll('.pub-authors').forEach((el) => {
        el.innerHTML = el.textContent.replace(regex, '<span class="author-self">$1</span>');
      });
    }
  }

  // Publications All / Selected switch
  const tabs = document.querySelectorAll('.pub-tab');
  const rows = document.querySelectorAll('.pub-row');
  tabs.forEach((tab) => {
    tab.addEventListener('click', () => {
      tabs.forEach((t) => {
        t.classList.remove('active');
        t.setAttribute('aria-selected', 'false');
      });
      tab.classList.add('active');
      tab.setAttribute('aria-selected', 'true');
      const scope = tab.getAttribute('data-scope');
      rows.forEach((row) => {
        row.hidden = scope === 'selected' && row.getAttribute('data-selected') !== 'true';
      });
    });
  });

  // Abstract & BibTeX drawers
  document.querySelectorAll('.pub-drawer-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      const target = document.getElementById(btn.getAttribute('data-drawer'));
      if (!target) return;
      const row = btn.closest('.pub-row');
      const willOpen = target.hidden;
      if (row) {
        row.querySelectorAll('.pub-drawer').forEach((d) => { d.hidden = true; });
        row.querySelectorAll('.pub-drawer-btn').forEach((b) => b.setAttribute('aria-expanded', 'false'));
      }
      target.hidden = !willOpen;
      btn.setAttribute('aria-expanded', String(willOpen));
    });
  });

  // Copy BibTeX
  document.querySelectorAll('.copy-bib-btn').forEach((btn) => {
    btn.addEventListener('click', () => {
      const codeEl = document.getElementById(btn.getAttribute('data-copy-target'));
      if (codeEl) copyText(codeEl.textContent.trim(), 'BibTeX copied to clipboard');
    });
  });
})();
