// Turns the five vision answers into:
//  - a picture description (which scene, activity, people, mood) for <VisionPainting>
//  - a clean vision sentence ("In 5 years, I’m playing tennis... I feel joyful.")
//  - Emma's reflection and an AI image prompt
// The rules are simple English text rules (ported from the V7.2 prototype).
// Later an AI model could do this step instead.
import { t } from '../i18n';
import { About, VisionAnswers, VisionDrops, VisionKey } from '../state/types';
import { andList, cap, low, you } from './text';

export type Scene = {
  place: number; // 0 mountain forest, 1 home, 2 seaside, 3 studio, 4 park, 5 tennis court
  act: number; // 0 walk 1 hike 2 run 3 tennis 4 paint 5 read 6 cook 7 yoga 8 cycle 9 garden 10 dance 11 swim 12 stand
  who: number; // 0 family, 1 partner, 2 friends, 3 kids, 4 dog, 5 alone
  n: number; // number of other people (0-4)
  dog: number; // 1 = a dog is there
  mood: number; // 0 energy, 1 calm, 2 joy, 3 peace
  hair: number; // 0 younger, 1 greying, 2 grey
  variant: number; // 0-2: light of day
};

type Q = { k: string; ph: string[]; phAge?: (a: number[]) => string[] };

export const ageOptions = (about: About): number[] | null => {
  const n = parseInt(about.age, 10);
  return n > 0 && n < 110 ? [n + 5, n + 10, n + 25] : null;
};

// Grammar clean-up for typed answers: repeated words, leading "to / I am / I'm",
// "feel" prefixes, lower case.
export const clean = (k: string, t0?: string) => {
  let x = (t0 || '').replace(/\s+/g, ' ').trim().replace(/[.!]+$/, '');
  x = x.replace(/\b(\w+)(?:\s+\1\b)+/gi, '$1');
  for (let i = 0; i < 3; i++) x = x.replace(/^(to|i am|i['’]m|im|i)\s+/i, '');
  if (k === 'doing' || k === 'feel' || k === 'where') x = x.toLowerCase();
  if (k === 'feel')
    x = x
      .split(/\s*(,|\band\b|&)\s*/)
      .map((w) => (/^(,|and|&)$/.test(w) ? w : w.replace(/^(i\s+)?(feel|feeling|am|be)\s+/i, '')))
      .join(' ')
      .replace(/\s+,/g, ',')
      .replace(/\s+/g, ' ')
      .trim();
  return x;
};

const tidy = (s: string) =>
  (s || '').replace(/\s+/g, ' ').replace(/\bi\b/g, 'I').replace(/\s+([,.])/g, '$1').trim().replace(/[.,;]+$/, '');

const ing = (s: string) => {
  const w = s.trim().split(/\s+/);
  if (!w[0]) return s;
  const f = w[0].toLowerCase();
  if (/ing$/.test(f)) return s.trim();
  const IRR: Record<string, string> = { go: 'going', do: 'doing', be: 'being', see: 'seeing', lie: 'lying', run: 'running', swim: 'swimming', jog: 'jogging', sit: 'sitting', get: 'getting', shop: 'shopping' };
  const g = IRR[f] || (/[^aeiou]e$/.test(f) && f !== 'be' ? f.slice(0, -1) + 'ing' : f + 'ing');
  return [g, ...w.slice(1)].join(' ');
};

const ACTRX: [RegExp, number][] = [[/tennis|badminton|padel|racket|squash/, 3], [/swim|pool/, 11], [/cycl|bike|biking/, 8], [/paint|draw|sketch|\bart\b/, 4], [/cook|bak(e|ing)|kitchen|meal/, 6], [/yoga|stretch|pilates|meditat|tai chi/, 7], [/garden|plant|flower/, 9], [/danc/, 10], [/\brun|jog|marathon/, 2], [/read|book|writ|study|music|guitar|piano|knit/, 5], [/hik|climb|trek/, 1], [/walk|stroll|wander/, 0]];
const PLACERX: [RegExp, number][] = [[/tennis|court|badminton|padel/, 5], [/\bsea|beach|ocean|coast|lake|swim|pool|river|shore|island/, 2], [/mountain|forest|hill|trail|alps|wood|hik|nature/, 0], [/studio|desk|office|atelier|paint|\bart\b|music|library/, 3], [/park|garden|city|street|outdoor|outside|meadow|field|bike|cycl|run/, 4], [/home|house|kitchen|living|room|sofa|cook|bed/, 1]];
const MOODRX: [RegExp, number][] = [[/joy|happy|fun|laugh|love|delight|playful/, 2], [/peace|grateful|content|grounded|safe|still/, 3], [/calm|clear|ease|relax|serene|focus/, 1], [/energ|light|strong|alive|vital|fit|free/, 0]];
const ACT_PLACE: Record<number, number> = { 0: 4, 1: 0, 2: 4, 3: 5, 4: 3, 5: 1, 6: 1, 7: 1, 8: 4, 9: 4, 10: 1, 11: 2, 12: 0 };

const findAll = (s: string, list: [RegExp, number][]) => {
  const hits: [number, number][] = [];
  list.forEach(([rx, v]) => {
    const m = s.match(rx);
    if (m && m.index !== undefined) hits.push([m.index, v]);
  });
  hits.sort((a, b) => a[0] - b[0]);
  return hits.map((h) => h[1]).filter((v, i, a) => a.indexOf(v) === i);
};
const first = (s: string, list: [RegExp, number][]) => {
  const r = findAll(s, list);
  return r.length ? r[0] : null;
};

export type PaintResult = Omit<Scene, 'variant'> & {
  acts: number[];
  placeFound: number | null;
  peopleFound: boolean;
  moodFound: number | null;
};

/** Reads free text and decides what to paint. */
export const paint = (all: string, whoT: string, whereT: string, feelT: string, ageT: string, dr: VisionDrops): PaintResult => {
  const acts = findAll(all, ACTRX).filter((a) => !(dr.acts || []).includes(a));
  const act = acts.length ? acts[0] : 12;
  const placeFound = dr.place ? null : first(whereT + ' . ' + all, PLACERX);
  const place = placeFound ?? ACT_PLACE[act];
  const pt = whoT;
  const NUMW: Record<string, number> = { one: 1, a: 1, an: 1, two: 2, three: 3, four: 4, five: 5, six: 6 };
  const NOUN = '(people|persons|friends?|kids|kid|children|child|grandkids?|grandchildren|grandchild|sons?|daughters?|players?|neighbou?rs?|colleagues?|sisters?|brothers?|others)';
  const rxN = new RegExp('\\b(\\d+|one|two|three|four|five|six|a couple of|a few|a group of|a|an|my|our)\\s+(?:(?:close|best|old|good|other|little|young|tennis|walking|dear|lovely)\\s+)*' + NOUN + '\\b', 'g');
  let nP = 0;
  let m: RegExpExecArray | null;
  const kinds = { kids: 0, friends: 0, partner: 0, family: 0 };
  while ((m = rxN.exec(pt))) {
    const qq = m[1];
    const noun = m[2];
    const plural = /s$|children|people/.test(noun);
    const c = /^\d+$/.test(qq) ? parseInt(qq, 10) : qq === 'a couple of' ? 2 : qq === 'a few' || qq === 'a group of' ? 3 : qq === 'my' || qq === 'our' ? (plural ? 2 : 1) : NUMW[qq] ?? 1;
    nP += c;
    if (/kid|child|grand|son|daughter/.test(noun)) kinds.kids += c;
    else if (/sister|brother/.test(noun)) kinds.family += c;
    else kinds.friends += c;
  }
  if (/\bfriends\b/.test(pt) && !kinds.friends) { nP += 2; kinds.friends = 2; }
  if (/\b(kids|children|grandkids|grandchildren)\b/.test(pt) && !kinds.kids) { nP += 2; kinds.kids = 2; }
  const pm = pt.match(/partner|husband|wife|spouse|boyfriend|girlfriend/g);
  if (pm) { nP += pm.length; kinds.partner = pm.length; }
  if (/famil/.test(pt)) { kinds.family = Math.max(kinds.family, 2); nP = Math.max(nP + 2, 3); }
  if (/\b(team|club|group|crowd|gang)\b/.test(pt)) nP = Math.max(nP, 3);
  let dog = /\bdogs?\b|puppy|\bpup\b/.test(pt) ? 1 : 0;
  let n = Math.min(4, nP);
  let who: number;
  if (n > 0) who = kinds.kids && (kinds.partner || kinds.family) ? 0 : kinds.kids ? 3 : kinds.family ? 0 : kinds.partner && !kinds.friends ? 1 : 2;
  else who = dog ? 4 : 5;
  const peopleFound = n > 0;
  if (dr.who) { n = 0; who = dog ? 4 : 5; }
  if (dr.dog) { dog = 0; if (who === 4) who = 5; }
  const moodFound = dr.mood ? null : first(feelT, MOODRX);
  const num = parseInt((ageT.match(/\d+/) || [])[0] || '', 10);
  const hair = dr.age ? 0 : num >= 70 || /old|elder|retire/.test(ageT) ? 2 : num >= 55 ? 1 : 0;
  return { place, act, who, n, dog, mood: moodFound ?? 0, hair, acts, placeFound, peopleFound, moodFound };
};

export type VisionResult = {
  scene: Scene;
  tags: { label: string; drop: VisionDrops }[];
  manifesto: string; // "In 5 years, I’m ... I feel ..."
  reflection: string; // Emma's version with "you"
  aiPrompt: string;
  short: string; // "playing tennis in 5 years"
};

export const buildVision = (vis: VisionAnswers, drops: VisionDrops, variant: number, about: About): VisionResult => {
  const AGEO = ageOptions(about);
  const Qs = t.vq.questions as unknown as Q[];
  const phOf = (k: VisionKey) => {
    const q = Qs.find((x) => x.k === k)!;
    return k === 'age' && AGEO && q.phAge ? q.phAge(AGEO) : q.ph;
  };
  const ansT = (k: VisionKey) => {
    const a = vis[k];
    if (!a) return '';
    return a.i >= 0 ? phOf(k)[a.i] : clean(k, a.txt);
  };
  const txt = (k: VisionKey) => ansT(k).toLowerCase();

  const P = paint(txt('doing') + ' . ' + txt('where') + ' . ' + txt('withw'), txt('withw') + ' . ' + txt('doing'), txt('where'), txt('feel'), txt('age'), drops);
  const scene: Scene = { place: P.place, act: P.act, who: P.who, n: P.n, dog: P.dog, mood: P.mood, hair: P.hair, variant };

  // Tags the person can tap × on
  const N = t.vision.tagNames;
  const peopleLabel = P.who === 1 && P.n === 1 ? N.partner : P.who === 3 ? (P.n === 1 ? N.child : N.children(P.n)) : P.who === 0 ? N.family(P.n + 1) : P.n === 1 ? N.friend : N.friends(P.n);
  const tags: { label: string; drop: VisionDrops }[] = [];
  P.acts.slice(0, 2).forEach((a) => tags.push({ label: N.acts[a], drop: { acts: [...(drops.acts || []), a] } }));
  if (P.placeFound !== null) tags.push({ label: N.places[P.placeFound], drop: { place: true } });
  if (P.peopleFound && !drops.who) tags.push({ label: peopleLabel, drop: { who: true } });
  if (P.dog) tags.push({ label: N.dog, drop: { dog: true } });
  if (P.moodFound !== null) tags.push({ label: N.moods[P.moodFound], drop: { mood: true } });
  if (P.hair > 0) tags.push({ label: txt('age') || N.older, drop: { age: true } });

  // The vision sentence
  const STOPN = /^(and|with|who|are|is|the|my|our|we|i|playing|play|watching|too|also|both|together)$/i;
  const ageP = (() => {
    const a = vis.age;
    if (!a) return '';
    if (a.i >= 0) return cap(phOf('age')[a.i]);
    const s = tidy(clean('age', a.txt));
    return /^\d+$/.test(s) ? 'At ' + s : cap(s);
  })();
  const actP = (() => {
    const a = vis.doing;
    if (!a) return 'being there';
    let s = a.i >= 0 ? phOf('doing')[a.i] : tidy(clean('doing', a.txt));
    s = s.replace(/^(i am|i'm|i’m)\s+/i, '');
    return ing(s.split(/,|\band then\b/)[0].trim());
  })();
  const placeP = (() => {
    const a = vis.where;
    if (!a) return '';
    if (a.i >= 0) return phOf('where')[a.i];
    const s = tidy(clean('where', a.txt)).toLowerCase();
    if (!s) return '';
    if (/^(in|on|at|by|near|under|beside|around)\b/.test(s)) return s;
    if (/court|field|pitch|track/.test(s)) return 'on a ' + s.replace(/^(a|the)\s+/, '');
    if (/sea|beach|lake|river|coast/.test(s)) return 'by the ' + s.replace(/^(a|the)\s+/, '');
    if (/mountain|forest|wood|garden|park|studio|kitchen/.test(s)) return 'in ' + (/^(a|the|my)\s/.test(s) ? s : 'the ' + s);
    return 'at ' + s;
  })();
  const withRaw = (() => {
    const a = vis.withw;
    if (!a) return '';
    return a.i >= 0 ? phOf('withw')[a.i] : clean('withw', a.txt);
  })();
  const wl = withRaw.toLowerCase();
  const watch = wl.match(/(?:my\s+)?(husband|wife|partner|mum|mom|dad|mother|father|friends?|family|kids)\s+(?:is|are)\s+watching/);
  let names: string[] = [];
  const nmM = wl.match(/(?:kids|children|friends|sons|daughters|grandkids|grandchildren)[\s,.:]+([a-zà-ÿ]+)(?:\s*(?:,|and|&)\s*([a-zà-ÿ]+))?/);
  if (nmM) names = [nmM[1], nmM[2]].filter((x) => x && !STOPN.test(x)).map(cap);
  const kidsM = wl.match(/(\d+|two|three|four|one)?\s*(?:little\s+)?(kids|children|grandkids|grandchildren|sons|daughters)/);
  const people: (string | null)[] = [];
  if (kidsM) {
    const w = kidsM[1] ? (/^\d$/.test(kidsM[1]) ? ['zero', 'one', 'two', 'three', 'four'][+kidsM[1]] || kidsM[1] : kidsM[1]) + ' ' : '';
    people.push('my ' + w + kidsM[2] + (names.length ? ', ' + andList(names) + ',' : ''));
  }
  const partnerM = wl.match(/husband|wife|partner|spouse/);
  if (partnerM && !(watch && /husband|wife|partner/.test(watch[1]))) people.push('my ' + partnerM[0]);
  if (!people.length && withRaw && !watch) {
    const s = tidy(withRaw).replace(/^with\s+/i, '');
    if (/^(on my own|alone|just me|by myself)/i.test(s)) people.push(null);
    else people.push(s);
  }
  const withP = people[0] === null ? 'on my own' : people.length ? 'with ' + people.join(' and ').replace(/,$/, '') : '';
  const watchP = watch ? 'while my ' + watch[1] + (/s$/.test(watch[1]) ? ' watch' : ' watches') : '';
  const feelList = (() => {
    const a = vis.feel;
    if (!a) return [] as string[];
    const s = a.i >= 0 ? phOf('feel')[a.i] : tidy(clean('feel', a.txt)).toLowerCase();
    return s.split(/\s*(?:,|\band\b|&)\s*/).map((x) => x.trim()).filter(Boolean);
  })();
  const feelP = feelList.length ? andList(feelList) : 'well';
  const vSentence =
    [ageP, ageP ? ', ' : '', 'I’m ', actP, placeP ? ' ' + placeP : '', withP ? ' ' + withP : '', watchP ? (withP.endsWith(',') ? ' ' : ', ') + watchP : '']
      .join('')
      .replace(/,\s*,/g, ',')
      .replace(/,(\s*)$/, '') + '.';
  const sentence = vSentence.replace(/,\./, '.');
  const manifesto = sentence + ' I feel ' + feelP + '.';
  const reflection = t.vision.reflection(low(you(sentence)), feelP);

  // AI prompt
  const genderW = about.gender === 0 ? 'woman' : about.gender === 1 ? 'man' : 'person';
  const pron = genderW === 'man' ? 'his' : genderW === 'woman' ? 'her' : 'their';
  const ageNum = (txt('age').match(/\d+/) || [])[0];
  const aiPrompt =
    'Soft watercolour picture-book illustration, warm natural light. A ' +
    (ageNum ? ageNum + '-year-old ' : '') +
    genderW + ' ' + you(actP).replace(/\byour\b/g, pron) +
    (placeP ? ' ' + placeP.replace(/\bmy\b/g, 'a') : '') +
    (withP && withP !== 'on my own' ? ' ' + withP.replace(/\bmy\b/g, pron) : '') +
    (watch ? '; ' + pron + ' ' + watch[1] + ' watches from the side, smiling' : '') +
    '. Mood: ' + feelList.join(', ') +
    '. Cream, sage green and terracotta palette, textured paper, gentle and hopeful, no text.';

  const short = (actP + (ageP ? ' ' + low(ageP) : '')).replace(/\bmy\b/g, 'your');
  return { scene, tags, manifesto, reflection, aiPrompt, short };
};

/** Paints a scene from a free-text wish (Dream #2 and later). */
export const sceneFromText = (text: string): Scene => {
  const s = text.toLowerCase();
  const p = paint(s, s, s, s, s, {});
  return { place: p.place, act: p.act, who: p.who, n: p.n, dog: p.dog, mood: p.mood, hair: p.hair, variant: 1 };
};

/** Tidies a typed wish into a sentence. */
export const tidyWish = (raw: string) => {
  const s = raw.trim();
  if (!s) return '';
  const withDot = /[.!]$/.test(s) ? s : s + '.';
  return cap(
    withDot
      .replace(/^(at \d+)\s*,?\s+i am\b/i, (_m, a: string) => cap(a) + ', I’m')
      .replace(/\bi\b/g, 'I')
      .replace(/\balps\b/g, 'Alps'),
  );
};
