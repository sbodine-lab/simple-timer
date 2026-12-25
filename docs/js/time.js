// Reads a typed time. The real one understands far more: see Sources/Understand.swift.
/// Words for numbers at the start become digits: "an hour and a half", "twenty five minutes", "2 1/2 hours".
const small = 'zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen'.split(' ');
const tens = { twenty: 20, thirty: 30, forty: 40, fifty: 50, sixty: 60, seventy: 70, eighty: 80, ninety: 90 };
const parts = { '½': .5, '1/2': .5, '¼': .25, '1/4': .25, '¾': .75, '3/4': .75, 'a half': .5, half: .5, 'a quarter': .25, quarter: .25, 'three quarters': .75 };
function digits(t) {
  const unit = '(hours?|hrs?|h|minutes?|mins?|m)(?![a-z])', part = '(½|¼|¾|1/2|1/4|3/4|a half|half|a quarter|quarter|three quarters)';
  t = t.replace(/^(twenty|thirty|forty|fifty|sixty|seventy|eighty|ninety)(?:[\s-]?(one|two|three|four|five|six|seven|eight|nine))?(?![a-z])/i,
    (_, a, b) => tens[a.toLowerCase()] + (b ? small.indexOf(b.toLowerCase()) : 0));
  t = t.replace(RegExp(`^${part}(?:\\s+of)?(?:\\s+an?)?\\s*${unit}`, 'i'), (_, p, u) => `${parts[p.toLowerCase()]} ${u}`);
  t = t.replace(RegExp(`^(${small.slice(1).join('|')}|an?)(?=\\s+(?:hour|hr|min|sec|and a|${small.slice(1).join('|')}|$)|\\s*$)`, 'i'), w => /^an?$/i.test(w) ? 1 : small.indexOf(w.toLowerCase()));
  t = t.replace(RegExp(`^(\\d+)\\s*(?:and\\s+)?${part}\\s*${unit}`, 'i'), (_, n, p, u) => `${+n + parts[p.toLowerCase()]} ${u}`);
  return t.replace(RegExp(`^(\\d+)\\s*${unit}\\s+and\\s+${part}(?![a-z])`, 'i'), (_, n, u, p) => `${+n + parts[p.toLowerCase()]} ${u}`);
}

/// "25 outline the essay", "1h 30m", "90 sec case math", "until 3:30pm invoices"
export function read(text) {
  text = digits(text.trim().replace(/^(?:set\s+)?(?:a\s+)?(?:timer\s+)?(?:for|in)\s+(?=an?\s|\d|[a-z]+\s+(?:min|h))/i, '').replace(/^a\s+(?=\d)/i, ''));
  text = text.replace(/^,?(\d+),(\d)/, '$1.$2').replace(/^\.(\d)/, '0.$1').replace(/^(\d+)-(?=min|hour|sec)/i, '$1 ');
  // "until 3", and "3pm", "3:45pm" and "345pm" without the word.
  let m = text.match(/^(?:until|till|til|by)\s+(\d{1,2})(?::([0-5]\d))?\s*(am|pm)?(?=\s|$)\s*(.*)$/i) || text.match(/^(?:(?:until|till|til|by)\s+)?(\d{1,2})[:.]?([0-5]\d)?\s*(am|pm)(?=\s|$)\s*(.*)$/i);
  if (m && +m[1] < 24) {
    const now = new Date(), at = new Date(now);
    let h = +m[1];
    if (m[3]) { if (h < 1 || h > 12) return null; h = h % 12 + (/pm/i.test(m[3]) ? 12 : 0); }
    at.setHours(h, +(m[2] || 0), 0, 0);
    while (at <= now) at.setTime(at.getTime() + (m[3] || h > 12 || h === 0 ? 24 : 12) * 36e5);
    return { seconds: (at - now) / 1000, aim: m[4] };
  }
  m = text.match(/^(\d+):([0-5]\d):([0-5]\d)(?=\s|$)\s*(.*)$/);
  if (m) return whole(m[1] * 3600 + m[2] * 60 + +m[3], m[4]);
  m = text.match(/^(\d+):([0-5]\d)\s*(?:h|hrs?|hours?)(?![a-z])\s*(.*)$/i);
  if (m) return whole(m[1] * 3600 + m[2] * 60, m[3]);
  m = text.match(/^(\d*):([0-5]\d)(?=\s|$)\s*(.*)$/);
  if (m) return whole(m[1] * 60 + +m[2], m[3]);
  // "1h30 biology": written together, so the 30 belongs to the time.
  m = text.match(/^(\d+)\s*(h|hrs?|m|min)([0-5]\d)(?=\s|$)\s*(.*)$/i);
  if (m) return whole(/^h/i.test(m[2]) ? m[1] * 3600 + m[3] * 60 : m[1] * 60 + +m[3], m[4]);
  const part = /^(\d+(?:\.\d+)?)\s*(days?|hours?|hrs?|h|minutes?|mins?|m|seconds?|secs?|s)(?![a-z])\.?\s*(?:(?:and|&|n|,)\s*(?=\d))?/i;
  let s = 0, rest = text, any = false;
  while ((m = rest.match(part))) {
    s += m[1] * { d: 86400, h: 3600, m: 60, s: 1 }[m[2][0].toLowerCase()];
    rest = rest.slice(m[0].length); any = true;
  }
  // "1h30" and "5m30", and "one hour thirty".
  if (any && (m = digits(rest).match(/^([0-5]?\d)$/))) return whole(s + m[1] * (s % 3600 ? 1 : 60), '');
  if (any) return whole(s, rest);
  m = text.match(/^(\d+(?:\.\d+)?)(?=\s|$)\s*(.*)$/);
  return m ? whole(m[1] * 60, m[2]) : null;
}
const whole = (seconds, aim) => seconds >= 1 ? { seconds: Math.min(seconds, 86400), aim } : null;

/// "25:00" while it is short, as the app does in the last minute.
export function clock(s) {
  const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, two = n => String(n).padStart(2, '0');
  return h ? `${h}:${two(m)}:${two(s % 60)}` : `${m}:${two(s % 60)}`;
}
