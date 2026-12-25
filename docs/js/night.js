// The end of the day. He goes once round for it on top of the button, and further down he is asleep in his town.
import { Ball, grab, still } from './ball.js';
import { monthOn } from './worlds.js';

export default function (el, page) {
  const pip = new Ball({ mood: 'happy', label: 'Pip, done for today' }), seat = el.querySelector('.bed .seat'); let sleepy = 0, cheered = false;
  seat.append(pip.el);
  grab(pip, { area: () => el.getBoundingClientRect(), mood: () => { doze(3200); return 'happy'; }, tapped: () => doze(3600) });
  function doze(after) { clearTimeout(sleepy); el.classList.remove('asleep'); sleepy = setTimeout(() => { if (pip.move) return doze(1500); pip.face('rest'); pip.look(0, .25); el.classList.add('asleep'); }, still.matches ? 0 : after); }
  page.seat(seat, pip, {
    low: .7,
    arrive: () => { pip.face('happy'); doze(cheered ? 1600 : 3000); if (!cheered) { cheered = true; pip.face('cheer'); pip.lap(.2); } },
    leave: () => { clearTimeout(sleepy); el.classList.remove('asleep'); },
    rest: () => { pip.x = pip.y = pip.vx = pip.vy = 0; pip.move = null; pip.rides = false; pip.look(0, 0); pip.face('happy'); },
  });

  // In his town he only wakes if you tap him, and not for long.
  const home = new Ball({ mood: 'rest', label: 'Pip, asleep in his town' }), bed = el.querySelector('.home'); let late = 0;
  const nod = after => { clearTimeout(late); late = setTimeout(() => { if (home.move) return nod(800); home.face('rest'); home.look(0, .25); }, still.matches ? 0 : after); };
  bed.append(home.el); grab(home, { area: () => el.querySelector('footer').getBoundingClientRect(), mood: () => { nod(1400); return 'happy'; }, tapped: () => nod(2200) });
  page.seat(bed, home, { unseen: true, arrive: () => { home.face('rest'); home.look(0, .25); }, leave: () => clearTimeout(late), rest: () => { home.x = home.y = home.vx = home.vy = 0; home.move = null; home.rides = false; home.look(0, .25); home.face('rest'); } });

  // Tonight's real moon, as in the app (Sources/Weather.swift).
  let phase = ((page.today - Date.UTC(2000, 0, 6, 18, 14)) / 1000 / 2551442.9) % 1; if (phase < 0) phase += 1;
  const r = 34, k = Math.cos(2 * Math.PI * phase), way = phase < .5 ? 1 : 0;
  el.querySelector('.moon path').setAttribute('d', `M0 ${-r}A${r} ${r} 0 0 ${way} 0 ${r}A${Math.max(.01, Math.abs(r * k))} ${r} 0 0 ${(k > 0) === (way === 1) ? 0 : 1} 0 ${-r}Z`);

  // The town he sleeps in, as it is this month.
  el.querySelector('.shore').src = new URL(`../img/year/${matchMedia('(max-width: 700px)').matches ? 'small/' : ''}${String(monthOn(page.today)).padStart(2, '0')}-night.webp`, import.meta.url).href;

  // Keep the answer in view when a question opens at the bottom of the screen.
  for (const question of el.querySelectorAll('details')) {
    question.addEventListener('toggle', () => {
      if (question.open && question.getBoundingClientRect().bottom > innerHeight) {
        question.scrollIntoView({ block: 'nearest', behavior: still.matches ? 'instant' : 'smooth' });
      }
    });
  }
}
