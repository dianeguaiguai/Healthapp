// Picks the language the app shows.
// Today only English exists. To add another language:
//   1. copy en.ts to e.g. fr.ts and translate the text
//   2. import it below and add it to `languages`
//   3. change `current` (or read it from the phone's settings later)
import { en, Strings } from './en';

const languages: Record<string, Strings> = { en };

const current = 'en';

export const t: Strings = languages[current];
