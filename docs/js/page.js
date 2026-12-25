// Puts the page together. Each section looks after itself: see desk.js, town.js, year.js, yours.js and night.js.
import { still, isTall } from './ball.js';
import { seat, depart, dressed, outfit } from './trip.js';
import { world, worlds, holidays, worldOn, holidayOn, dayOn, today } from './worlds.js';
import { borrow } from './sky.js';

const page = { seat, dressed, outfit, world, worlds, holidays, worldOn, holidayOn, dayOn, today, borrow, still, mine: null };
dressed({ tone: 'coral', wear: world.wear }); document.body.classList.toggle('hatted', (world.wear || []).some(isTall));
for (const name of ['hero', 'desk', 'break', 'town', 'year', 'yours', 'night']) {
  const el = document.querySelector(name === 'hero' ? '#top' : '#' + name);
  if (!el || getComputedStyle(el).display === 'none') continue;
  try { (await import(`./${name}.js`)).default(el, page); } catch (e) { console.error(name, e); }
}
depart();

// A phone has no use for a Mac app, but it can hand the link to a Mac: through its share sheet, or on the clipboard.
if (matchMedia('(pointer: coarse)').matches) for (const a of document.querySelectorAll('a.button[href$=".zip"]')) {
  const link = document.querySelector('link[rel=canonical]').href, send = 'Send the link to your Mac'; a.textContent = send; a.href = link; a.setAttribute('role', 'button');
  a.addEventListener('click', async e => {
    e.preventDefault();
    try { if (navigator.share) return await navigator.share({ title: 'Pip the Timer', url: link }); await navigator.clipboard.writeText(link); a.textContent = 'Link copied'; setTimeout(() => { a.textContent = send; }, 2400); } catch { /* closed again, or not allowed */ }
  });
}
