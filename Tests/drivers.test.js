// The test of the drivers of the LFS Emulator (TLfsEmulatorDrivers): AI drivers race on the built-in circuit, faster
// than the clock; what a script gets of it, the same race twice, a driver who is lapped, this computer's car driven too,
// and what the drivers do about each other: hold back, overtake, touch.
// Run it: LfsUIRunnerCon.exe drivers.test.js

const logged = (start) => runLog().filter((line) => line.startsWith(start));
const numbers = (line) => line.split(" ").slice(1).map(Number);

function asked(what) {
  typeLine(`!${what}`);
  return JSON.parse(logged(what.toUpperCase()).pop().slice(5));
}
const cars = () => asked("cars"); // where the cars are, as the script saw them last

// A race of AI drivers to its end, and what the script got of it
function race(laps, skills, speed, most = 20000) {
  startLfs("BL1");
  connectionJoin(0, "me", "Me");
  const plids = skills.flatMap((skill) => aiDrivers(1, skill));
  raceStart("race", laps);
  aiSpeed(speed);
  const ended = waitFor(() => logged("RESULT").length === skills.length, most);
  check(`the race of ${laps} laps ends`, ended);
  return plids;
}

// ================= Three drivers, two laps
let plids = race(2, [5, 5, 5], 40);
check("their plids are given", plids.join(" "), "1 2 3");
check("they join as LFS's own", logged("JOIN")[2], "JOIN 3 AI 3 XFG ucid=0 ai=true");
check("every lap is told", logged("LAP").length, 6);
check("with its splits", logged("SPLIT").length, 12);
for (const plid of plids) {
  const laps = logged(`LAP ${plid} `).map(numbers);
  check(`car ${plid}: the total is the sum of its laps`, laps[1][3], laps[0][2] + laps[1][2]);
  check(`car ${plid}: a lap from the grid takes longer`, laps[0][2] > laps[1][2] + 1000);
  checkNear(`car ${plid}: a flying lap takes about 27 s`, laps[1][2], 27000, 1000);
}
const splits = logged("SPLIT 1 ").map(numbers);
check("the splits of a lap come in order", splits[0][1] === 1 && splits[1][1] === 2 && splits[0][2] < splits[1][2]);
const finished = logged("FINISH").map(numbers);
const lastLap = numbers(logged(`LAP ${finished[0][0]} 2 `)[0]);
check(
  "the finish has the race time and the best lap",
  `${finished[0][1]} ${finished[0][2]}`,
  `${lastLap[3]} ${lastLap[2]}`,
);
const results = logged("RESULT");
check("the results are in order", results.map((line) => numbers(line)[0]).join(" "), "1 2 3");
const times = results.map((line) => Number(line.split(" ")[6]));
check("by the time", times[0] < times[1] && times[1] < times[2]);
const told = logged("LAP").concat(results).join("\n");

// ---- On the road, each where its direction leads
aiSpeed(1);
wait(300);
const now = cars();
check("every car is told of", Object.keys(now).join(" "), "1 2 3");
for (const plid of plids) {
  const { x, y, heading } = now[plid];
  let nearest = { away: Infinity };
  for (let metres = 0; metres < ovalSize().length; metres++) {
    const place = ovalPlace(metres);
    const away = Math.hypot(place.x - x, place.y - y);
    if (away < nearest.away) nearest = { away, direction: place.direction };
  }
  check(`car ${plid} is on the road, beside its middle`, nearest.away > 0.8 && nearest.away < 3.5);
  const turned = ((((heading - nearest.direction) % 360) + 540) % 360) - 180;
  check(`car ${plid} points along it`, Math.abs(turned) < 8);
}

// ================= The same race again
race(2, [5, 5, 5], 100);
check("the same race to the thousandth, however fast it runs", logged("LAP").concat(logged("RESULT")).join("\n"), told);

// ================= The slowest against the fastest: lapped
plids = race(16, [1, 5], 200);
check("the better driver wins, from behind", logged("RESULT")[0], /^RESULT 1 2 AI 2 /);
const [slow, fast] = plids.map((plid) => logged(`LAP ${plid} `).length);
check("the slow one ends a lap down", `${fast} ${slow}`, "16 15");
check("and got a blue flag for it", logged(`FLAG ${plids[0]} blue true`).length > 0);
check("which was taken back", logged(`FLAG ${plids[0]} blue false`).length > 0);
check("the winner got none", logged(`FLAG ${plids[1]} `).length, 0);

// ================= This computer's car, without a race
startLfs();
joinMe();
check("the next free plid", aiDrivers(1).join(), "2");
aiDrive(1);
aiSpeed(30);
check(
  "a driver of its own does laps too",
  waitFor(() => logged("LAP 1 ").length > 1, 5000),
);
check("nobody finishes without a race", logged("FINISH").length, 0);
aiDrive(1, 0);
wait(100);
const stopped = cars()[1];
wait(300);
check("handed back it is told of no more", cars()[1].at, stopped.at);
playerLeave(2);
wait(100);
check("one that leaves neither", cars()[2], undefined);
let error = "";
try {
  aiDrive(9);
} catch (e) {
  error = e.message;
}
check("a car that is not there", error, /car 9 is not in the race/);

// ---- A driver put elsewhere on the grid has done no lap
startLfs("BL1");
const [first] = aiDrivers(1);
aiSpeed(20);
raceStart("race", 2);
wait(60);
const grid = ovalPlace(-8);
moveCar(first, grid.x, grid.y, 0);
wait(600);
check("still in the first lap", lapNumber(first), 1);

// ================= They see each other: the best start last. By the fast clock, so that the script sees them all the way
stopLfs();
fastClock();
function chase() {
  plids = race(6, [1, 1, 2, 2, 3, 3, 4, 4, 5, 5], 1, 300000);
  return logged("CONTACT").concat(logged("RESULT")).join("\n");
}
const chased = chase();
const places = logged("RESULT").map((line) => numbers(line)[1]);
check("the best two are in front", places.slice(0, 2).sort((a, b) => a - b).join(), "9,10");
check("the worst two behind", places.slice(-2).sort((a, b) => a - b).join(), "1,2");
const pack = asked("pack");
check("the better ones overtook on the left", [7, 8, 9, 10].every((plid) => pack.left.includes(plid)));
check("no car drove through another", pack.nearest > 1.9 && pack.nearest < 4.5);
const touches = logged("CONTACT").map(numbers);
check("some of them touch", touches.length > 0 && touches.length < 20);
check("LFS's way round: the lower plid first", touches.every(([plid1, plid2]) => plid1 < plid2));
check("not hard", touches.every(([, , closing]) => closing >= 0.1 && closing < 6));
check(
  "one drove at the other, who drove away",
  touches.every(([, , closing, ...approaches]) => Math.abs(approaches[0] + approaches[1] - closing) < 2.5),
);
check("the same again", chase(), chased);

// ---- One who comes while others drive comes from beside the road, once there is room
startLfs("BL1");
joinMe();
aiDrivers(4, 5);
wait(40000);
const [late] = aiDrivers(1, 1);
wait(100);
const right = () => trackPosition(cars()[late].x, cars()[late].y).right;
check("beside the road", right() > 6);
wait(15000);
checkNear("then on it", right(), 1.8, 0.9);
wait(60000);
check("and touched nobody", logged("CONTACT").filter((line) => numbers(line).slice(0, 2).includes(late)).length, 0);
