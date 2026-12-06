/* Keep the website's desktop header and banner geometry while navigating locally. */
(() => {
  'use strict';
  const host = document.getElementById('offline-header');
  const bannerHost = document.getElementById('offline-banner');
  let route = 'home', resolveRoute = null, frame = 0, observedHeader, observedBanner;
  const observer = new ResizeObserver(schedule);
  function schedule() {
    if (!frame) frame = requestAnimationFrame(() => { frame = 0; measure(); });
  }
  function measure() {
    const header = host?.querySelector('header#uma-header-b');
    const banner = bannerHost?.querySelector('.mv-global-ad-fixed');
    if (header !== observedHeader || banner !== observedBanner) {
      observer.disconnect(); observedHeader = header; observedBanner = banner;
      if (header) observer.observe(header);
      if (banner) observer.observe(banner);
    }
    const height = node => node && getComputedStyle(node).display !== 'none' ? Math.ceil(node.getBoundingClientRect().height) : 0;
    document.documentElement.style.setProperty('--desktop-header-height', `${height(header)}px`);
    document.documentElement.style.setProperty('--desktop-banner-height', `${height(banner)}px`);
  }
  function refresh(options = {}) {
    if (typeof options.route === 'string') route = options.route;
    if (typeof options.resolveRoute === 'function') resolveRoute = options.resolveRoute;
    document.body.classList.add('uma-header-b', 'uma-windows', 'umawe-ui');
    document.body.classList.toggle('home', route === 'home');
    document.body.classList.toggle('umawe-home', route === 'home');
    document.documentElement.classList.toggle('mv-dark', document.body.classList.contains('desktop-dark'));
    document.body.dataset.desktopRoute = route;
    // The website adds these presentation attributes at runtime. Its bundled
    // stylesheet already contains the exact colours; do the same without loading
    // remote scripts or changing where any link leads.
    for (const link of host?.querySelectorAll('.umahb-social,.umahb-compact-socials>a') || []) {
      try {
        const hostName = new URL(link.dataset.link || link.href).hostname.toLowerCase();
        const social = ['facebook', 'instagram', 'tiktok', 'linkedin'].find(name => hostName === `${name}.com` || hostName.endsWith(`.${name}.com`));
        if (social) link.dataset.umahbSocial = social;
      } catch { /* A missing link receives no decorative override. */ }
    }
    for (const link of host?.querySelectorAll('.mv-desktop-master-nav a') || []) {
      const target = resolveRoute?.(link.dataset.link || link.getAttribute('href'));
      const targetRoute = target?.route && target.route !== 'unavailable' ? target.route : null;
      const active = targetRoute === route;
      if (targetRoute) link.dataset.route = targetRoute; else delete link.dataset.route;
      link.classList.toggle('desktop-active', active);
      link.classList.toggle('is-active', active);
      if (active) link.setAttribute('aria-current', 'page'); else link.removeAttribute('aria-current');
    }
    // Reading immediately prevents a frame where the new header covers the content.
    measure(); schedule();
  }
  const changed = new MutationObserver(schedule);
  if (host) changed.observe(host, { childList: true, subtree: true });
  if (bannerHost) changed.observe(bannerHost, { childList: true, subtree: true });
  window.addEventListener('resize', schedule);
  document.fonts?.ready.then(schedule);
  window.UMA_DESKTOP_SHELL = Object.freeze({ refresh });
  refresh();
})();
