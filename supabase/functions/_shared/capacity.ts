/**
 * Order-page date rules (WEB-02/04, CAPX-02 subset), all in Asia/Karachi
 * (UTC+5, no DST). Settings come from `businesses.page_settings`.
 */
export type PageSettings = {
  intro?: string;
  minNoticeHours?: number | null;
  cutoff?: string | null; // "HH:MM": after it, today is closed
  closedDates?: string[]; // "YYYY-MM-DD"
  closedWeekdays?: number[]; // 1 = Monday … 7 = Sunday
  maxPerDay?: number | null;
};

export type DateProblem = "too_soon" | "too_far" | "closed" | "slot_full";

export const MAX_DAYS_AHEAD = 60;
const KARACHI_MS = 5 * 3600_000;

/** Karachi wall clock of [now] as a UTC-fielded Date. */
const karachi = (now: Date) => new Date(now.getTime() + KARACHI_MS);
export const isoDay = (d: Date) => d.toISOString().slice(0, 10);
export const karachiToday = (now: Date) => isoDay(karachi(now));

const addDays = (day: string, n: number) => {
  const d = new Date(`${day}T00:00:00Z`);
  d.setUTCDate(d.getUTCDate() + n);
  return isoDay(d);
};

/** First day an order can be for: today, or later after notice/cutoff. */
export function earliestDay(now: Date, s: PageSettings): string {
  const k = karachi(now);
  let earliest = isoDay(k);
  if (s.cutoff && /^\d{2}:\d{2}$/.test(s.cutoff)) {
    const hhmm = k.toISOString().slice(11, 16);
    if (hhmm >= s.cutoff) earliest = addDays(earliest, 1);
  }
  const notice = Math.max(0, Math.min(Number(s.minNoticeHours ?? 0), 24 * 14));
  if (notice > 0) {
    const ready = isoDay(new Date(k.getTime() + notice * 3600_000));
    if (ready > earliest) earliest = ready;
  }
  return earliest;
}

/** Why [day] can't take an order; null when it can. */
export function dateProblem(
  day: string,
  now: Date,
  s: PageSettings,
  booked: number,
): DateProblem | null {
  if (day < earliestDay(now, s)) return "too_soon";
  if (day > addDays(karachiToday(now), MAX_DAYS_AHEAD)) return "too_far";
  if (s.closedDates?.includes(day)) return "closed";
  const weekday = ((new Date(`${day}T00:00:00Z`).getUTCDay() + 6) % 7) + 1;
  if (s.closedWeekdays?.includes(weekday)) return "closed";
  if (s.maxPerDay && s.maxPerDay > 0 && booked >= s.maxPerDay) {
    return "slot_full";
  }
  return null;
}

/** The next [days] days that take orders, with whether each is full. */
export function openDays(
  now: Date,
  s: PageSettings,
  bookedOn: (day: string) => number,
  days = 30,
): { date: string; full: boolean }[] {
  const out: { date: string; full: boolean }[] = [];
  const today = karachiToday(now);
  for (let i = 0; i < days; i++) {
    const day = addDays(today, i);
    const p = dateProblem(day, now, s, bookedOn(day));
    if (p === null || p === "slot_full") {
      out.push({ date: day, full: p === "slot_full" });
    }
  }
  return out;
}
