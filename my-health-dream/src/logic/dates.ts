// Small date helpers. Dates are stored as text "YYYY-MM-DD" in local time.
import { t } from '../i18n';

const pad = (n: number) => String(n).padStart(2, '0');

export const dayKey = (d: Date = new Date()) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;

export const fromKey = (k: string) => {
  const [y, m, d] = k.split('-').map(Number);
  return new Date(y, m - 1, d);
};

export const addDays = (k: string, n: number) => {
  const d = fromKey(k);
  d.setDate(d.getDate() + n);
  return dayKey(d);
};

export const daysBetween = (a: string, b: string) =>
  Math.round((fromKey(b).getTime() - fromKey(a).getTime()) / 86400000);

/** The last 7 days, ending today. */
export const last7 = (today = dayKey()) => Array.from({ length: 7 }, (_, i) => addDays(today, i - 6));

/** Monday of the week that holds this day. */
export const weekStart = (k = dayKey()) => {
  const d = fromKey(k);
  const back = (d.getDay() + 6) % 7;
  return addDays(k, -back);
};

/** "10 Dec" */
export const shortDate = (k: string) => {
  const d = fromKey(k);
  return `${d.getDate()} ${t.months[d.getMonth()]}`;
};

/** "Today", "Yesterday" or "Tue 8 Dec" */
export const friendlyDate = (k: string, today = dayKey()) => {
  if (k === today) return t.common.today;
  if (k === addDays(today, -1)) return t.common.yesterday;
  const d = fromKey(k);
  return `${t.weekdaysShort[d.getDay()]} ${shortDate(k)}`;
};

export const weekdayName = (k = dayKey()) => t.weekdays[fromKey(k).getDay()];

export const isSunday = (k = dayKey()) => fromKey(k).getDay() === 0;

export const newId = () => Math.random().toString(36).slice(2, 10) + Date.now().toString(36);
