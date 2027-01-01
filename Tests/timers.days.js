// The days of everyDay (Source\LfsUITimers.js) by a calendar of the test's own: the code run here over a host and a clock that
// are made up, more than a year for each text, and compared with the days counted one by one. No project is run.
//     LfsUIRunnerCon.exe timers.days.js

const RealDate = Date;
const START = new RealDate(2027, 11, 30, 21, 0); // a leap year behind it
const DAYS = 440;
let now, waiting;

globalThis.Date = class extends RealDate {
  constructor(...given) {
    if (given.length) super(...given);
    else super(now);
  }
  static now() {
    return now;
  }
};
globalThis.setTimeout = (id, ms) => (waiting = { id, ms });
globalThis.clearTimeout = () => (waiting = null);
include("../Source/LfsUITimers.js");

const nameOf = (day) => `${day.getFullYear()}-${day.getMonth() + 1}-${day.getDate()}`;
const dayBehind = (from, days, ...time) =>
  new RealDate(from.getFullYear(), from.getMonth(), from.getDate() + days, ...time);
const lastOf = (day) => new RealDate(day.getFullYear(), day.getMonth() + 1, 0).getDate();

// The times at which a function comes in so many days, the clock put on by `step` ms wherever a minute would pass
function ranAt(text, from, days, step) {
  const ran = [];
  now = +from;
  const id = everyDay(text, () => ran.push(new RealDate(now)));
  const end = +dayBehind(from, days, 23, 59);
  while (now < end) {
    now += waiting.ms === 60000 ? step : waiting.ms;
    __timerDue(waiting.id);
  }
  clearTimeout(id);
  return ran;
}

const date = (day) => day.getDate();
const CALENDAR = {
  "20:30": () => true,
  "Fri 20:30": (day) => day.getDay() === 5,
  "Fri-Mon 20:30": (day) => [5, 6, 0, 1].includes(day.getDay()),
  "1st 20:30": (day) => date(day) === 1,
  "02 20:30": (day) => date(day) === 2,
  "1st+15TH 20:30": (day) => date(day) === 1 || date(day) === 15,
  "31st 20:30": (day) => date(day) === 31,
  "29th Feb 20:30": (day) => date(day) === 29 && day.getMonth() === 1,
  "last 20:30": (day) => date(day) === lastOf(day),
  "last February 20:30": (day) => date(day) === lastOf(day) && day.getMonth() === 1,
  "25th-last 20:30": (day) => date(day) >= 25,
  "30th-1st 20:30": (day) => date(day) >= 30 || date(day) === 1,
  "last-2nd 20:30": (day) => date(day) === lastOf(day) || date(day) <= 2,
  "1st-7th Sun 20:30": (day) => date(day) <= 7 && day.getDay() === 0,
  "sunday  1-7 20:30": (day) => date(day) <= 7 && day.getDay() === 0,
  "13th Fri 20:30": (day) => date(day) === 13 && day.getDay() === 5,
  "1st Jan 20:30": (day) => date(day) === 1 && day.getMonth() === 0,
  "Nov-Feb Sat+Sun 20:30": (day) => [10, 11, 0, 1].includes(day.getMonth()) && [0, 6].includes(day.getDay()),
};
const all = Array.from({ length: DAYS + 1 }, (_, i) => dayBehind(START, i)).slice(1);
for (const [text, isDay] of Object.entries(CALENDAR)) {
  const ran = ranAt(text, START, DAYS, 60 * 60 * 1000);
  check(text, ran.map(nameOf).join(), all.filter(isDay).map(nameOf).join());
}

// The nights the clocks are changed, where they are: an hour that is left out moves one time, not those after it
for (const month of [2, 9]) {
  const from = new RealDate(2028, month, 24);
  const wanted = Array.from({ length: 9 }, (_, i) => +dayBehind(from, i, 3, 30));
  check(`3:30 in month ${month + 1}`, ranAt("3:30", from, 8, 60000).map(Number).join(), wanted.join());
}

const refused = (text) => {
  try {
    everyDay(text, () => {});
  } catch (error) {
    return error.name;
  }
};
const WRONG =
  "32nd 20:30,0th 20:30,Fri Sat 20:30,1st 2nd 20:30,Jan Feb 20:30,Fri+1st 20:30,1st-Jan 20:30,Ja 20:30,1st- 20:30,1st,20:60, 20:30";
now = +START;
check("written wrong", WRONG.split(",").map(refused).join(), WRONG.replace(/[^,]+/g, "TypeError"));
const NEVER = ["31st Feb 20:30", "30th Feb 20:30", "31st Apr+Jun 20:30"];
check("a day that never comes", NEVER.map(refused).join(), "RangeError,RangeError,RangeError");
check("a rare one does", refused("29th Feb Mon 20:30"), undefined);
