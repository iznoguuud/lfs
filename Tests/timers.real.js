// The same by Windows' clock: how long a script's timers take, for timers.test.js's project (timers.lfsproj). A test of its
// own, as the fast clock stays on once it is.
// Run it: LfsUIRunnerCon.exe timers.real.js

function run(name, until) {
  startLfs("BL1");
  joinMe();
  typeLine(`/i ${name}`);
  waitFor(() => runLog().some((line) => line.startsWith(until)), 8000);
  return runLog()
    .filter((line) => / @\d+$/.test(line))
    .map((line) => line.split(" @"));
}
// No sooner than asked for, but for a ms of Windows' clock; late on a busy computer
const inTime = (at, ms) => Number(at) >= ms - 2 && Number(at) < ms + 400;

const once = run("once", "once");
check("once", once.length === 1 && inTime(once[0][1], 500), true);
check(
  "in their order",
  run("order", "a ")
    .map(([what]) => what)
    .join(),
  "b,c,d,a",
);
const every = run("every", "every 1");
check("every so often", every.map(([what]) => what).join(), "every 4,every 3,every 2,every 1");
check("... that far apart", every.every(([, at], i) => inTime(at, 250 * (i + 1))), true);
const waits = run("waits", "step 3");
check("await", waits.length === 5 && inTime(waits[4][1], 1000), true);
// The first took 330 ms: one comes late, not each that was missed, and the next a whole time after it
const busy = run("busy", "busy 1").map(([, at]) => Number(at));
check("missed times are left out", busy.length === 3 && busy[2] - busy[0] >= 98, true);
