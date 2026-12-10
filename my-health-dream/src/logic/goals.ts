// Goal helpers: what area a goal belongs to, how Emma splits a sentence
// into goals, and simple counts for Today / Wish Jar / My Path.
import { t } from '../i18n';
import { Goal, StageKey } from '../state/types';
import { andList, cap, low, quoted, you } from './text';
import { addDays, dayKey, last7 } from './dates';

export type Domain = 'skin' | 'move' | 'sleep' | 'food' | 'calm' | 'rel' | 'gen';

export const domain = (t0: string): Domain => {
  const s = (t0 || '').toLowerCase();
  if (/skin|face|moistur|sunscreen|serum/.test(s)) return 'skin';
  if (/sleep|\bbed\b|bedtime|wind down|herbal tea|dim light|night|wake/.test(s)) return 'sleep';
  if (/stress|medit|breath|calm|journal|relax|anxi|brain dump|quiet|work messages|mindful/.test(s)) return 'calm';
  if (/loved ones|friend|family|partner|husband|wife|kids|boundar|talk with|check-in|connect|relationship/.test(s)) return 'rel';
  if (/exercis|move|movement|walk|run|gym|yoga|sport|tennis|swim|cycl|stretch|mobility|steps|fit|workout|strength|strong|muscle|weights|train|squat/.test(s)) return 'move';
  if (/water|eat|food|cook|veg|meal|sugar|coffee|drink|lunch|dinner|breakfast|weight|fruit|hydrat|nutrition/.test(s)) return 'food';
  if (/phone|screen/.test(s)) return 'sleep';
  return 'gen';
};

/** A short name for a goal from its sentence: "Sleep", "Movement" ... */
export const shortName = (name: string) => {
  const d = domain(name);
  const map: Record<Domain, string> = { skin: 'Skin care', move: 'Movement', sleep: 'Sleep', food: 'Nutrition', calm: 'Calm', rel: 'Connection', gen: '' };
  if (map[d]) return map[d];
  const words = name.split(/\s+/).slice(0, 3).join(' ');
  return cap(words);
};

const stem = (w: string) => {
  let b = w.replace(/ing$/, '');
  if (/([bcdfgklmnprstvz])\1$/.test(b)) b = b.slice(0, -1);
  return b;
};

/** "ensure not gaining weight" -> "So I don’t gain weight" */
export const asWhy = (p: string) => {
  const x = p.trim().replace(/^(to|so that|so)\s+/i, '');
  const neg =
    x.match(/^(?:ensure|ensuring|make sure|making sure)\s+(?:i\s+(?:am|’m|'m)\s+)?not\s+(\w+ing)\b(.*)$/i) ||
    x.match(/^(?:without|not)\s+(\w+ing)\b(.*)$/i);
  if (neg) return 'So I don’t ' + stem(neg[1].toLowerCase()) + neg[2];
  const pos = x.match(/^(?:ensure|make sure)\s+(?:that\s+)?(.*)$/i);
  if (pos) return 'So that ' + pos[1].replace(/^i\b/, 'I');
  if (/^(i|my|we)\b/i.test(x)) return 'So ' + x.replace(/^i\b/, 'I');
  return 'To ' + x;
};

export type Heard = { names: string[]; whys: string[]; raw: string; merged?: boolean; confirmed?: boolean };

/** Reads what the person typed and guesses: one goal or several, plus a reason. */
export const analyse = (text: string): Heard => {
  let x = (text || '').trim().replace(/[.!]+$/, '');
  x = x.replace(/^(i\s+(really\s+)?(want|would like|'d like|’d like|wish|hope|need|plan|am going|'m going|’m going)\s+to\s+)/i, '');
  let purpose = '';
  const re = /\s+(so that i can|so i can|so that|in order to|to)\s+/gi;
  let mm: RegExpExecArray | null;
  let cut = -1;
  let cutLen = 0;
  while ((mm = re.exec(x))) {
    const rest = x.slice(mm.index + mm[0].length);
    if (mm[1].toLowerCase() === 'to' && /^(the|my|a|an|work|school|bed|gym|church|office|lunch|dinner|breakfast|\d)/i.test(rest)) continue;
    cut = mm.index;
    cutLen = mm[0].length;
  }
  if (cut >= 0) {
    purpose = x.slice(cut + cutLen);
    x = x.slice(0, cut);
  }
  let parts = x
    .split(/\s*(?:,|;|\+|&|\band also\b|\band\b|\bplus\b|\balso\b|和|、|以及|还有)\s*/i)
    .map((p) => p.trim().replace(/^(to|do|doing|start)\s+/i, '').trim())
    .filter((p) => p.length > 1);
  // outcome clauses ("ensure not gaining weight") are a reason, not a goal
  const OUT = /^(ensure|ensuring|make sure|making sure|without|not\s+\w+ing|so that|so i)\b/i;
  const outs = parts.filter((p) => OUT.test(p));
  parts = parts.filter((p) => !OUT.test(p));
  if (!purpose && outs.length) purpose = outs.join(' and ');
  const groups: { d: Domain; p: string[] }[] = [];
  parts.forEach((p) => {
    const d = domain(p);
    const g = groups.find((gg) => gg.d === d && d !== 'gen');
    if (g) g.p.push(p);
    else groups.push({ d, p: [p] });
  });
  const many = groups.length > 1 && groups.filter((g) => g.d !== 'gen').length > 1;
  const names = many ? groups.slice(0, 4).map((g) => cap(g.p.join(' and '))) : [cap(parts.join(' and ') || x)];
  const why = purpose ? asWhy(purpose) : '';
  return { names, whys: names.map(() => why), raw: (text || '').trim() };
};

/** Emma's "Did I hear you right?" line. */
export const reflectLine = (h: Heard) => {
  const R = t.reflect;
  const many = h.names.length > 1;
  const n = R.numbers[h.names.length - 1];
  const list = andList(h.names.map(quoted));
  if (h.merged) return R.merged(quoted(h.names[0]));
  if (h.confirmed && many) return R.confirmedMany(n, list);
  if (many) return R.many(n, list);
  if (h.whys[0]) return R.oneWithWhy(low(you(h.names[0])), low(you(h.whys[0])));
  return R.one(low(you(h.names[0])));
};

/** "It’s one goal": put the sentence back together. */
export const mergeHeard = (h: Heard): Heard => {
  const one = cap(
    h.raw
      .replace(/^(i\s+(really\s+)?(want|would like|'d like|wish|hope|need|plan)\s+to\s+)/i, '')
      .replace(/^(do|doing|start)\s+/i, '')
      .replace(/[.!]+$/, ''),
  );
  return { names: [one], whys: [''], raw: h.raw, merged: true };
};

// ── Stages
export const STAGE_STOP: Record<StageKey, number> = { prep: 1, reengage: 2, action: 2, maint: 3 };
export const stageStop = (k: StageKey) => STAGE_STOP[k] ?? 1;
export const stageLabel = (k: StageKey) => t.stops[stageStop(k)] + (k === 'reengage' ? t.restarting : '');

// ── Counts
export const isKept = (s?: string) => s === 'done' || s === 'small';

export const weekCount = (g: Goal, today = dayKey()) => last7(today).filter((d) => isKept(g.log[d])).length;

export const monthCount = (g: Goal, today = dayKey()) => {
  const prefix = today.slice(0, 7);
  return Object.entries(g.log).filter(([d, s]) => d.startsWith(prefix) && isKept(s)).length;
};

export const totalKept = (g: Goal) => Object.values(g.log).filter(isKept).length;

export const minUsed = (g: Goal, today = dayKey()) => {
  const prefix = today.slice(0, 7);
  return Object.entries(g.log).filter(([d, s]) => d.startsWith(prefix) && s === 'small').length;
};

/** Days since the goal started, counting the first day as day 1. */
export const dayNumber = (g: Goal, today = dayKey()) => {
  let n = 1;
  let d = g.started;
  while (d < today && n < 10000) {
    d = addDays(d, 1);
    n++;
  }
  return n;
};
