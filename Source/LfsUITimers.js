// setTimeout, setInterval and everyDay for a script, over the host functions setTimeout and clearTimeout, which only know the
// numbers of the timers and when they are due: a function cannot leave the engine. __timerDue (LfsUITimerFunction) runs the
// one of a number. Run in each script's engine ahead of the script (LfsUITimersCode), linked into the programs by
// LfsUITimers.rc.

(() => {
  const { setTimeout: start, clearTimeout: stop } = globalThis;
  const timers = new Map();
  const dues = new Map(); // of everyDay: when they are due
  let last = 0;

  const starter =
    (name, again, stays = again) =>
    (run, ms, ...args) => {
      if (typeof run !== "function") throw new TypeError(`${name} takes a function and the ms`);
      start(last + 1, Math.min(Math.max(Number(ms) || 0, 0), 2 ** 31), again);
      timers.set(++last, { run, args, stays });
      return last;
    };

  const clear = (id) => {
    if (!timers.delete(id)) return;
    dues.delete(id);
    stop(id);
  };

  globalThis.setTimeout = starter("setTimeout", false);
  globalThis.setInterval = starter("setInterval", true);
  globalThis.clearTimeout = globalThis.clearInterval = clear;

  // ---- The days of everyDay: words before the time, all of which have to fit: "Sat+Sun", "1st-7th Sun", "last", "1st Jan"
  const LAST = 31; // behind the days of a month, which count from 0 as all here: the last one, whichever it is
  const LONGEST = 40 * 366; // days: the 29th of February on a given weekday comes again after 40 years at most

  const named = (names) => (text) =>
    text.length < 3 ? -1 : names.findIndex((name) => name.startsWith(text.toLowerCase()));
  const dateIn = (text) => {
    if (/^last$/i.test(text)) return LAST;
    const [, date] = /^0?([1-9]|[12]\d|3[01])(?:st|nd|rd|th)?$/i.exec(text) ?? [];
    return date ? date - 1 : -1;
  };
  const isLast = (day) => new Date(day.getFullYear(), day.getMonth(), day.getDate() + 1).getDate() === 1;

  // What a word can be: its number there, below 0 for none; how many there are; whether a day is one of its numbers
  const KINDS = [
    {
      numberOf: named("sunday monday tuesday wednesday thursday friday saturday".split(" ")),
      count: 7,
      fits: (day, numbers) => numbers.includes(day.getDay()),
    },
    {
      numberOf: dateIn,
      count: LAST + 1,
      fits: (day, numbers) => numbers.includes(day.getDate() - 1) || (numbers.includes(LAST) && isLast(day)),
    },
    {
      numberOf: named(
        "january february march april may june july august september october november december".split(" "),
      ),
      count: 12,
      fits: (day, numbers) => numbers.includes(day.getMonth()),
    },
  ];

  // "Fri", "Sat+Sun", "Fri-Mon": their numbers, below 0 among them for what is of another kind
  const numbersOf = (word, { numberOf, count }) =>
    word.split("+").flatMap((part) => {
      const [first, last = first, ...more] = part.split("-").map(numberOf);
      if (first < 0 || last < 0 || more.length) return -1;
      const numbers = Array.from({ length: ((last - first + count) % count) + 1 }, (_, i) => (first + i) % count);
      // "30th-1st" goes over the end of a month without meaning its last day, which would be the 28th too
      return numbers.filter((number) => number !== LAST || first === LAST || last === LAST);
    });

  // Whether a day fits all words; undefined when one of them is no such word, or two are of one kind
  function daysOf(words) {
    const rules = words.map((word) => {
      const kind = KINDS.find((one) => !numbersOf(word, one).some((number) => number < 0));
      return kind && { kind, numbers: numbersOf(word, kind) };
    });
    if (new Set(rules.map((rule) => rule?.kind)).size < words.length || rules.includes(undefined)) return undefined;
    return (day) => rules.every(({ kind, numbers }) => kind.fits(day, numbers));
  }

  // Looks at the clock every minute at least, which can be set, or stand still while the computer sleeps
  globalThis.everyDay = (time, run, ...args) => {
    const [, days = "", hours, minutes] = /^(?:(\S.*?) +)?([01]?\d|2[0-3]):([0-5]\d)$/.exec(time) ?? [];
    const fits = hours && daysOf(days.split(/ +/).filter(Boolean));
    if (!fits || typeof run !== "function")
      throw new TypeError('everyDay takes a time as "20:30", "Sat+Sun 20:30" or "1st 20:30" and a function');

    // Each day made anew: where the clock is put forward over this time, one that is moved on would stay an hour late
    const next = () => {
      const now = new Date();
      for (let i = 0; i <= LONGEST; i++) {
        const day = new Date(now.getFullYear(), now.getMonth(), now.getDate() + i, hours, minutes);
        if (day > now && fits(day)) return day;
      }
      throw new RangeError(`everyDay: ${time} never comes`);
    };

    let due = next();
    const plan = () => dues.set(id, +(due = next()));
    const wait = () => Math.min(Math.max(due - Date.now(), 0), 60000);
    const look = () => {
      const isDue = Date.now() >= due;
      // Those of the same time in the order the script has them: the clock's fractions would decide
      if (isDue && [...dues].some(([other, at]) => other < id && at <= due)) return start(id, 0, false);
      if (isDue) plan();
      start(id, wait(), false);
      if (isDue) run(...args);
    };
    const id = starter("everyDay", false, true)(look, wait());
    dues.set(id, +due);
    return id;
  };

  globalThis.__timerDue = (id) => {
    const { run, args, stays } = timers.get(id);
    if (!stays) timers.delete(id);
    run(...args);
  };
})();
