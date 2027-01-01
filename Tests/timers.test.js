// The test of a script's timers: setTimeout, setInterval, clearTimeout, clearInterval and await with them (timers.lfsproj
// starts them by its commands), and everyDay. An error in one, a pause in the debugger and several projects are in
// LfsMultiTest.dpr.
// Run it: LfsUIRunnerCon.exe timers.test.js

const lines = () =>
  runLog()
    .filter((line) => / @\d+$/.test(line))
    .join(", ");

// The lines of what /i <name> starts, in the ms after it
function run(name, ms) {
  startLfs("BL1");
  joinMe();
  typeLine(`/i ${name}`);
  wait(ms);
  return lines();
}

fastClock();
check("once, with what it is given", run("once", 499), "");
check("... not before its time", (wait(1), lines()), "once a 7 @500");
check("... and not again", (wait(5000), lines()), "once a 7 @500");
check(
  "started by the main code",
  runLog().some((line) => line === "from the main code"),
);
check("in the order of their times, at one time as started", run("order", 1000), "b @100, c @100, d @200, a @300");
check("every so often, until cleared", run("every", 5000), "every 4 @250, every 3 @500, every 2 @750, every 1 @1000");
check("cleared, also at its time and by the other name", run("cleared", 1000), "the rest @300");
check(
  "without a time, below 0, a text, no number, a part of a ms",
  run("strange", 10 * 60 * 1000),
  "none @10, below 0 @10, no number @10, a text @120, a part @121",
);
check(
  "what is no function is told where it is given",
  (run("wrong", 100), runLog().filter((line) => line === "TypeError: setTimeout takes a function and the ms").length),
  4,
);
check("await", run("waits", 5000), "before @0, after @700, step 1 @800, step 2 @900, step 3 @1000");
check("several at once", run("together", 5000), "all @300, the first @350");
check("one that starts the next leaves time between", run("again", 1000), "again 5 @0, again 4 @10, again 3 @20, again 2 @30, again 1 @40");
check("ten thousand at most, those cleared not counted", run("many", 5 * 60 * 1000), "room again @100");
check("... told where one more is asked for", runLog().includes("Error: 10000 timers wait already"), true);
startLfs("BL1");
joinMe();
typeLine("/i long");
wait(31 * 60 * 60 * 1000);
check("longer than a day", lines(), "an hour and a half @5400000, thirty hours @108000000");
startLfs("BL1");
joinMe();
typeLine("/i note");
check("a screen shown", button(200), "a note");
wait(2999);
check("... for its time", button(200), "a note");
wait(1);
check("... and gone after it", button(200), null);

// ---- At a time of the day
startLfs("BL1");
joinMe();
typeLine("/i daily");
wait(60 * 60 * 1000);
const daily = () => runLog().filter((line) => /^each day/.test(line));
check("not an hour before", daily().length, 0);
wait(2 * 60 * 60 * 1000);
check("once at its time", daily().length, 1);
wait(72 * 60 * 60 * 1000);
check("and each day after", daily().length, 4);
check(
  "to the second",
  daily().every((line) => {
    const [, hour, minute, second, wanted] = /(\d+):(\d+):(\d+) (.*)/.exec(line);
    return second === "00" && `${Number(hour)}:${minute}` === wanted;
  }),
);
check(
  "another at the same time, until it is cleared, in itself too",
  runLog()
    .filter((line) => /^left/.test(line))
    .join(),
  "left 2,left 1",
);
check("cleared before", runLog().includes("never"), false);
typeLine("/i noTime");
check(
  "no time or no function is told",
  runLog().filter((line) => line === 'TypeError: everyDay takes a time as "20:30", "Sat+Sun 20:30" or "1st 20:30" and a function').length,
  12,
);
check("nor one that never comes", runLog().includes("RangeError: everyDay: 31st Feb 6:00 never comes"));

// ---- On some days of the week
startLfs("BL1");
joinMe();
typeLine("/i week");
for (let day = 0; day < 7; day++) wait(24 * 60 * 60 * 1000);
const onDays = (time) =>
  runLog()
    .filter((line) => line.startsWith("week") && line.endsWith(` ${time}`))
    .map((line) => line[5])
    .sort()
    .join("");
check("one day", onDays("Fri 6:00"), "5");
check("two, in capitals and in full too", onDays("sat+SUNDAY 6:00"), "06");
check("from one to another, over the week's end", onDays("Fri-Mon 6:00"), "0156");
check("both", onDays("Mon-Fri+Sun  06:00"), "012345");

// ---- On some days of the month; all there is about them: timers.days.js
startLfs("BL1");
joinMe();
typeLine("/i month");
const passed = Array.from({ length: 62 }, () => {
  wait(24 * 60 * 60 * 1000);
  return new Date(Date.now() - 6 * 60 * 60 * 1000); // a day counts from its 6:00 on
});
const inMonth = (time) =>
  runLog()
    .filter((line) => line.startsWith("month") && line.endsWith(` ${time}`))
    .map((line) => line.split(" ")[1])
    .join();
const daysThat = (fits) =>
  passed
    .filter(fits)
    .map((day) => day.getDate())
    .join();
const isLast = (day) => new Date(day.getFullYear(), day.getMonth(), day.getDate() + 1).getDate() === 1;
check(
  "the first",
  inMonth("1st 6:00"),
  daysThat((day) => day.getDate() === 1),
);
check("the last", inMonth("last 6:00"), daysThat(isLast));
check(
  "the first Sunday",
  inMonth("1st-7th Sun 6:00"),
  daysThat((day) => day.getDate() < 8 && day.getDay() === 0),
);
check(
  "two of them",
  inMonth("1st+15th 06:00"),
  daysThat((day) => [1, 15].includes(day.getDate())),
);

// ---- Several at the same time: in the order the script has them
startLfs("BL1");
joinMe();
typeLine("/i sameTime");
for (let day = 0; day < 10; day++) wait(24 * 60 * 60 * 1000 + 7);
const same = runLog().filter((line) => line.startsWith("same"));
check("ten days in their order", same.map((line) => line[5]).join(""), "12345".repeat(10));

// ---- Loaded again, and LFS closed: none is left
run("forever", 2500);
check("as long as the script runs", lines(), "forever @1000, forever @2000");
reload();
wait(5000);
check("loaded again: no more", lines(), "forever @1000, forever @2000");
typeLine("/i forever");
wait(1000);
startLfs("BL1");
wait(5000);
check("nor after a new start", lines(), "");

// ---- In a test itself
let refused = "";
try {
  setTimeout(() => {}, 10);
} catch (error) {
  refused = error.message;
}
check("a test waits with wait", refused, /setTimeout is for a project's script: a test lets time pass with wait/);
