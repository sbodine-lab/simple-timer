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
