// The test of what a script does with the track's path and with the AI cars it drives itself, and of the test's fast
// clock (fastClock).
// Run it: LfsUIRunnerCon.exe driving.test.js

const logged = (start) => runLog().filter((line) => line.startsWith(start));

// ================= The track's path: in a test the built-in circuit
startLfs("BL1");
joinMe();
const path = trackPath();
checkNear("a lap of the path", path.length, ovalSize().length, 1);
check("every node of it is of the lap", path.lap.length, path.nodes.length);
const first = path.nodes[path.lap[0]];
check("from the finish line", [first.x, first.y, first.direction].join(" "), "0 0 0");
check(
  "with the road's edges",
  [first.roadLeft, first.roadRight, first.outerLeft, first.outerRight].join(" "),
  "6 6 10 10",
);
for (const [along, right] of [
  [50, 2],
  [230, -3],
  [400, 0],
  [580, 1],
]) {
  const { x, y, direction } = ovalPlace(along, right);
  const place = trackPosition(x, y);
  checkNear(`${along} m: along`, place.along, along, 1);
  checkNear(`${along} m: to the right`, place.right, right, 0.4);
  checkNear(`${along} m: the way of the road`, ((place.direction - direction + 540) % 360) - 180, 0, 9);
  check(`${along} m: its node`, path.lap.includes(place.node));
}
stopLfs();

// ================= The fast clock: an hour passes at once, for the test, the script's timer and its Date
const before = Date.now();
fastClock();
checkNear("it goes on from the time it is", Date.now(), before, 1000);
startLfs("BL1");
joinMe();
let start = Date.now();
wait(3600000);
check("an hour later to the ms", Date.now() - start, 3600000);
check("with a tick each second", logged("TICK").length, 3600);
const tickTimes = logged("TICK").map((line) => Number(line.split(" ")[2]));
check(
  "a second apart in the script's own time",
  tickTimes.every((time, i) => !i || time - tickTimes[i - 1] === 1000),
);
check("new Date() is the time too", new Date().getTime(), Date.now());
check("and one of a time that one", new Date(86400000).toISOString(), "1970-01-02T00:00:00.000Z");
check("a Date is one", new Date() instanceof Date && new Date().constructor === Date);
check("the script's formatDateTime follows", formatDateTime("nn:ss"), /^\d\d:\d\d$/);
start = Date.now();
check("waitFor gives up in its time", waitFor(() => false, 5000), false);
checkNear("not in the clock's", Date.now() - start, 5000, 20);
check("only before LFS starts", refused(fastClock), /before startLfs/);

// ================= AI cars the script drives, by the emulator's own model of a car
const seen = () => {
  typeLine("!cars");
  return JSON.parse(logged("CARS").pop().slice(5));
};
const between = (name, value, low, high) => check(`${name}: ${value.toFixed(1)}`, value >= low && value <= high);

function drives() {
  startLfs("BL1");
  joinMe();
  return aiDrivers(3);
}

let [held, own, following] = drives();
wait(300);
check("its own driver tells nothing of a car", Object.keys(seen().told).length, 0);
setAiInfoInterval(held, 100);
wait(1000);
let { cars, told } = seen();
between("taken from its driver it rolls on, km/h", cars[held].speed, 1, 20);
check("the others drive on", cars[own].speed > cars[held].speed);
checkNear("told of every 100 ms", Date.now() - told[held].at, 0, 100);
aiControl(held, "brake", 1);
wait(2000);
check("the brake stops it", seen().cars[held].speed, 0);

aiControl(held, { brake: 0, throttle: 1, gear: 1 });
wait(3000);
({ cars, told } = seen());
between("three seconds in first gear, km/h", cars[held].speed, 35, 50);
check("what is told is where it is", Math.abs(told[held].speed - cars[held].speed) < 3);
between("its rpm", told[held].rpm, 5000, 8100);
between("what pushes it, m/s2", Math.hypot(...told[held].data.acceleration), 2, 5);
wait(3000);
between("no faster than the gear, km/h", seen().cars[held].speed, 40, 48);
aiControl(held, "shiftUp", 1, 100);
wait(300);
check("the lever shifts once", seen().told[held].gear, 2);

const heading = seen().cars[held].heading;
aiControl(held, { steer: 0.1 }, 500);
wait(600);
({ cars, told } = seen());
between("a turn to the right, degrees", (heading - cars[held].heading + 360) % 360, 3, 40);
check("told as a rotation", told[held].data.rotation[2] <= 0);
const turned = cars[held].heading;
wait(500);
checkNear("after its time the wheels are straight again", seen().cars[held].heading, turned, 3);

aiControl(held, "stop");
wait(6000);
check("its driver stops it", seen().cars[held].speed, 0);
raceStart("race", 1);
wait(15000); // 10 s on the grid
check("a race start gives it back", seen().cars[held].speed > 30);
const last = seen().told[held].at;
wait(1000);
check("and nothing more is told", seen().told[held].at, last);

// ---- Round the circuit after trackPath, twice the same
function lapOfFollower() {
  [held, own, following] = drives();
  typeLine(`!follow ${following}`);
  check("two laps by the track's path", waitFor(() => logged(`LAP ${following}`).length > 1, 90000));
  between("the farthest from the middle, metres", seen().followed[following], 0, 6);
  return logged(`LAP ${following}`).join();
}
const laps = lapOfFollower();
between("a flying lap, s", Number(laps.split(" ").pop()) / 1000, 24, 40);
check("the same again to the ms", lapOfFollower(), laps);

// ---- One that stands in the way: the others drive round it. Put right before one of them it is hit
[held, own, following] = drives();
aiControl(held, "brake", 1);
const spot = ovalPlace(120, 1.8);
moveCar(held, spot.x, spot.y, 0);
check("the others get past", waitFor(() => logged(`LAP ${following} 2`).length > 0, 120000));
const touched = () => logged("CONTACT").map((line) => line.split(" ").slice(1).map(Number));
check("without a touch", touched().filter((touch) => touch.includes(held)).length, 0);
check("it stands there still", Math.hypot(seen().cars[held].x - spot.x, seen().cars[held].y - spot.y) < 0.1);
waitFor(() => {
  const { along } = trackPosition(seen().cars[own].x, seen().cars[own].y);
  return along > 60 && along < 80;
}, 60000);
const { x, y, speed } = seen().cars[own];
const { along } = trackPosition(x, y);
const near = ovalPlace(along + 7, 1.8);
moveCar(held, near.x, near.y, 0);
wait(400);
const hits = touched().filter((touch) => touch.includes(held));
check("one contact", hits.map(([plid1, plid2]) => `${plid1} ${plid2}`).join(), `${held} ${own}`);
check("with the script's foot on its brake, and none on the other pedal", logged(`CONTROLS ${held} `).at(-1), `CONTROLS ${held} 0 15 1`);
between("nearly as fast as it came, m/s", hits[0][2], (speed / 3.6) * 0.6, speed / 3.6 + 3);
check("which pushes it on", seen().cars[held].speed > 5);
check("and slows the other", seen().cars[own].speed < speed * 0.8);
wait(12000);
check("its brake stops it again", seen().cars[held].speed, 0);
check("the other goes round it", seen().cars[own].speed > 30);

// ---- One that comes the wrong way in the middle of the road: they stop before it, but it drives on
[held, own, following] = drives();
aiControl(held, "brake", 1);
waitFor(() => logged(`LAP ${own} 1`).length > 0, 60000);
const against = ovalPlace(190, 0);
moveCar(held, against.x, against.y, 180);
aiControl(held, { brake: 0, throttle: 1, gear: 1 });
check("somebody is hit", waitFor(() => touched().some((touch) => touch.includes(held)), 60000));
between("by one that drives, m/s", touched().find((touch) => touch.includes(held))[2], 5, 25);
check("in first gear, on the throttle", logged(`CONTROLS ${held} `)[0], `CONTROLS ${held} 15 0 1`);

function refused(call) {
  try {
    call();
  } catch (error) {
    return error.message;
  }
  return "";
}
