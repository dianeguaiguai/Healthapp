// Small English text helpers used by Emma's reflections.

export const cap = (x: string) => (x ? x.charAt(0).toUpperCase() + x.slice(1) : x);

export const low = (x: string) => (x ? x.charAt(0).toLowerCase() + x.slice(1) : x);

/** Turns "my / I / me" into "your / you / you" so Emma can reflect back. */
export const you = (x: string) =>
  (x || '')
    .replace(/\bmyself\b/gi, 'yourself')
    .replace(/\bmy\b/gi, 'your')
    .replace(/\bI am\b/g, 'you are')
    .replace(/\bI['’]m\b/g, 'you’re')
    .replace(/\bI\b/g, 'you')
    .replace(/\bme\b/gi, 'you');

/** ["a","b","c"] -> "a, b and c" */
export const andList = (a: string[]) =>
  a.length < 3 ? a.join(' and ') : a.slice(0, -1).join(', ') + ' and ' + a[a.length - 1];

/** Wraps text in curly quotes, lower-cased first letter. */
export const quoted = (x: string) => '“' + low(x) + '”';
