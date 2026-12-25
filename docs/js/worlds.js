// The times of year, the same as in the app. The page wears the one that is on today. What is still to come is in spoilers.js.
import { worlds, holidays, months } from './spoilers.js';

const day = 864e5, at = (y, m, d) => new Date(y, m - 1, d);
const days = (a, b) => Math.round((new Date(b.getFullYear(), b.getMonth(), b.getDate()) - new Date(a.getFullYear(), a.getMonth(), a.getDate())) / day);

export function easter(y) {
  const a = y % 19, b = Math.floor(y / 100), c = y % 100, d = (19 * a + b - Math.floor(b / 4) - Math.floor((b - Math.floor((b + 8) / 25) + 1) / 3) + 15) % 30;
  const e = (32 + 2 * (b % 4) + 2 * Math.floor(c / 4) - d - c % 4) % 7, f = d + e - 7 * Math.floor((a + 11 * d + 22 * e) / 451) + 114;
  return at(y, Math.floor(f / 31), f % 31 + 1);
}
const chinese = (() => { try { return new Intl.DateTimeFormat('en-u-ca-chinese', { month: 'numeric', day: 'numeric' }); } catch { return null; } })();
/// The day of the first month in the Chinese calendar, if it is that month.
function lunar(date) {
  if (!chinese) return 0;
  const p = Object.fromEntries(chinese.formatToParts(date).map(x => [x.type, x.value]));
  return p.month === '1' ? +p.day : 0;
}
function thanksgiving(y) { const first = at(y, 11, 1).getDay(); return at(y, 11, 1 + (4 - first + 7) % 7 + 21); }
const american = /-US\b/.test(navigator.language || '');

export { worlds, holidays };
for (const list of [worlds, holidays]) for (const id in list) list[id].id = id;

export function worldOn(date) { const m = date.getMonth(); return m === 0 && date.getDate() === 1 ? worlds.christmas : worlds[months[m]]; }
/// Its month, 1 to 12, as the pictures in img/year are named.
export const monthOn = date => months.indexOf(worldOn(date).id) + 1;
export function holidayOn(date) {
  const m = date.getMonth() + 1, d = date.getDate(), y = date.getFullYear();
  if (m === 12 && d === 31 || m === 1 && d === 1) return holidays.newyear;
  if (m === 2 && d >= 10 && d <= 14) return holidays.valentine;
  if (m === 7 && d === 4 && american) return holidays.july;
  if (m === 10 && d >= 20) return holidays.halloween;
  const l = lunar(date); if (l && l <= 5) return holidays.lunar;
  const e = days(date, easter(y)); if (e >= 0 && e <= 6) return holidays.easter;
  if (american && m === 11) { const t = days(date, thanksgiving(y)); if (t >= 0 && t <= 6) return holidays.harvest; }
  return null;
}
/// What a day looks like: the world with its holiday over it.
export const dayOn = date => { const w = worldOn(date), h = holidayOn(date); return h ? { ...w, ...h, name: w.name, id: w.id, holiday: h } : { ...w, holiday: null }; };

/// On my own computer `?day=2027-02-14` shows the page as it will be on that day. Online it is always today.
const asked = /^(localhost|127\.0\.0\.1)$/.test(location.hostname) && new URLSearchParams(location.search).get('day')?.match(/^(\d{4})-(\d\d?)-(\d\d?)$/);
export const today = asked ? at(+asked[1], +asked[2], +asked[3]) : new Date();
export const world = dayOn(today);
