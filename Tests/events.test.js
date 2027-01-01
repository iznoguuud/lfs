// The test of the script's race events: what LFS's packets become for a script (events.lfsproj logs each event with
// its parameters), and what of LFS's is no event.
// Run it: LfsUIRunnerCon.exe events.test.js

const logged = (start) => runLog().filter((line) => line.startsWith(start));

startLfs("BL1");
joinMe();

// ---- Race starts: by laps (LFS packs those from 100 on in tens), by hours, qualifying, practice, no lap timing
raceStart("race", 12);
raceStart("race", 150);
raceStart({ kind: "race", minutes: 120 });
raceStart({ kind: "qualifying", minutes: 15 });
raceStart("practice");
raceStart("race", 0);
const starts = logged("RACE");
check("race of 12 laps", starts[0], "RACE race laps=12 minutes=0 cars=1");
check("race of 150 laps", starts[1], "RACE race laps=150 minutes=0 cars=1");
check("race of two hours", starts[2], "RACE race laps=0 minutes=120 cars=1");
check("qualifying", starts[3], "RACE qualifying laps=0 minutes=15 cars=1");
check("practice", starts[4], "RACE practice laps=0 minutes=0 cars=1");
check("no lap timing", starts[5], "RACE race laps=0 minutes=0 cars=1");
check("a car is told of once, however many starts", logged("JOIN").length, 1);

// ---- Car updates: heading and direction in degrees, across north
carUpdate({ plid: 1, speed: 90, direction: 10, heading: 350 });
carUpdate({ plid: 1, speed: 90, direction: -90 });
check("heading and direction apart", logged("CAR")[0], /h=350\.0\d d=10\.0\d drift=-20\.0/);
check("heading and direction the same", logged("CAR")[1], /h=270\.0\d d=270\.0\d drift=0\.0/);
carUpdate({ plid: 1, node: 412 });
check("the node of the track's path", logged("NODE").join(), "NODE 1 412");

// ---- The interval of the car updates, asked for by a script, and the program's own again
const own = carUpdateInterval();
setCarUpdateInterval(504);
check("car updates every 500 ms", carUpdateInterval(), 500);
raceStart();
check("asked for again as a race starts", carUpdateInterval(), 500);
setCarUpdateInterval(0);
check("car updates as before", carUpdateInterval(), own);

// ---- Laps, splits, the pits
lap(1, 60000, { lapsDone: 2, fuel: 41.5 });
lap(1, 60000, { lapsDone: 3 });
split(1, 1, 20000, { fuel: 0 });
check("lap with its fuel", logged("LAP")[0], "LAP 2 fuel=41.5");
check("lap, the fuel not shown", logged("LAP")[1], "LAP 3 fuel=null");
check("split, no fuel left", logged("SPLIT")[0], "SPLIT 1 fuel=0");
pitLane(1);
pit(1, { fuelAdded: 30, tyres: ["R2", "R2", "", "road super"] });
pitEnd(1, 12340);
pitLane(1, "exit");
pit(1);
check("pit lane entered", logged("LANE")[0], "LANE enter");
check("pit lane left", logged("LANE")[1], "LANE exit");
check("pit stop", logged("PIT ")[0], "PIT added=30 n=4 R2|R2||road super");
check("pit stop, nothing shown", logged("PIT ")[1], "PIT added=null n=4 |||");
check("pit stop over", logged("PITEND")[0], "PITEND 12340");
check("nothing repaired", logged("REPAIRS")[1], "REPAIRS 0");

// ---- What a pit stop repairs: by names, and by LFS's own bits (PSE_x), whose wheels, setup and fuel are no repairs
pit(1, { tyres: ["R2"], repairs: ["bodyMinor", "frontLeft"] });
check("two repairs", logged("REPAIRS").at(-1), "REPAIRS 2 frontLeft bodyMinor");
check("the tyres beside them", logged("PIT ").at(-1), "PIT added=null n=4 R2|||");
packet("PIT", { PLID: 1, Work: 0x5554 });
const places = "front frontLeft frontRight rear rearLeft rearRight bodyMinor";
check("every place", logged("REPAIRS").at(-1), `REPAIRS 7 ${places}`);
packet("PIT", { PLID: 1, Work: 0x8000 });
check("the body, major", logged("REPAIRS").at(-1), "REPAIRS 1 bodyMajor");
packet("PIT", { PLID: 1, Work: 0x32aab });
check("other work", logged("REPAIRS").at(-1), "REPAIRS 0");

// ---- The end: the finish, the results, back to the race setup screen
finish(1, 300000, { bestLap: 58900, stops: 1 });
result(1, "Me", "XFG", 1, 300000, { bestLap: 58900, penaltySeconds: 30 });
result(0, "Gone", "FZR", 0, 1000, { disqualified: true });
raceEnd();
check("finish", logged("FIN")[0], "FIN 1 300000 58900 5 1");
check("result", logged("RES")[0], "RES 1 Me XFG P1 300000 58900 5 +30 false");
check("result of a driver who left", logged("RES")[1], "RES 0 Gone FZR P0 1000 60000 5 +0 true");
check("race end", logged("END").length, 1);

// ---- Contacts, objects, violations
contact(1, 2, { approach1: 15, approach2: -3 });
contact(1, 2, 6);
objectHit(1, 4.5, 10, -20);
hotlapViolation(1, "outOfBounds", 88);
check("contact: who closed the gap", logged("CONTACT")[0], "CONTACT 1 2 12.0 15.0 -3.0");
check("contact at a closing speed", logged("CONTACT")[1], "CONTACT 1 2 6.0 6.0 0.0");
check("object hit", logged("OBJECT")[0], "OBJECT 1 4.5 10 -20 null");
check("hotlap violation", logged("VIOLATION")[0], "VIOLATION 1 outOfBounds 88");

// ---- LFS 0.7 (InSim 9), as rented hosts run it: contacts, object hits and violations 4 bytes shorter
const word = (value) => [value & 255, (value >> 8) & 255];
const contactCar = (plid, speed, x) => [plid, 0, 0, 0, 0, 0, 0, speed, 192, 192, 0, 0, ...word(x * 16), ...word(0)];
packet("CON", [0, 0, 0, 0, ...word(100), ...word(500), ...contactCar(3, 10, 0), ...contactCar(4, 0, 5)]);
check("a contact of LFS 0.7", logged("CONTACT").at(-1), "CONTACT 3 4 10.0 10.0 0.0");
const hitCar = [0, 0, 7, 0, ...word(10 * 16), ...word(-20 * 16)];
packet("OBH", [0, 0, 0, 5, ...word(45), ...word(500), ...hitCar, 0, 0, 0, 0, 0, 0, 0, 0]);
check("an object hit", logged("OBJECT").at(-1), "OBJECT 5 4.5 10 -20 null");
packet("HLV", [0, 0, 0, 6, 1, 0, ...word(500), ...hitCar]);
check("a violation", logged("VIOLATION").at(-1), "VIOLATION 6 wall 7");

// ---- The gauges
check("gauges on", runLog(), /Gauges received on port \d+/);
gauges({ plid: 1, gear: 3, speed: 120, rpm: 6500, throttle: 0.75, brake: 0.1, fuel: 42.5 });
gauges(1, -1);
check("gauges", logged("GAUGE")[0], "GAUGE 1 g3 120.0 6500 t0.75 b0.10 c0.00 f42.5");
check("reverse", logged("GAUGE")[1], / g-1 /);

check("no lights", logged("LIGHTS")[1], "LIGHTS 0");
gauges(1, { lights: ["shift", "abs", "neutral"] });
check("the lights on", logged("LIGHTS")[2], "LIGHTS 3 shift abs neutral");
gauges(1, { lights: ["engine", "engineSevere"] });
check("severe engine damage", logged("LIGHTS")[3], "LIGHTS 2 engine engineSevere");

// ---- The physics of the car viewed: the one driven here unless the test names another
check("physics on", runLog(), /Physics received on port \d+/);
physics({
  time: 1500,
  x: 10.5,
  y: -20,
  z: 1.25,
  heading: 90,
  velocity: [-30, 0, 0],
  acceleration: [0, 4.5, 9.8],
  throttle: 0.5,
  steer: -12,
  gear: 3,
  rpm: 6500,
  maxTorque: 180.5,
  lapDistance: 1234.5,
  trackDistance: 1200,
  steerTorque: 7.5,
  wheels: [{}, { touching: false, load: 2500, slip: 1, slipRatio: 0.25, slipAngle: 10, airTemperature: 80 }],
});
const data = JSON.parse(logged("PHYSICS")[0].slice(8));
const near = (value, wanted) => Math.abs(value - wanted) < 0.01;
check("the car it is of", data.plid, 1);
check("the place and the way", [data.x, data.y, data.z, data.heading, data.time].join(" "), "10.5 -20 1.25 90 1500");
check("the speed from the velocity", near(data.speed, 108));
check(
  "the velocity and the forces",
  [...data.velocity, ...data.acceleration].map(Math.round).join(" "),
  "-30 0 0 0 5 10",
);
check(
  "pedals and engine",
  near(data.throttle, 0.5) && near(data.steer, -12) && data.gear === 3 && near(data.rpm, 6500),
);
check(
  "torque and distances",
  `${data.maxTorque} ${data.lapDistance} ${data.trackDistance} ${data.steerTorque}`,
  "180.5 1234.5 1200 7.5",
);
check("the wheels", data.wheels.map((wheel) => wheel.touching).join(" "), "true false true true");
const { load, slip, slipRatio, slipAngle, airTemperature } = data.wheels[1];
check(
  "one that slips",
  load === 2500 && slip === 1 && slipRatio === 0.25 && near(slipAngle, 10) && airTemperature === 80,
);

playerJoin(8, 0, "AI 8", { ai: true });
physics({ plid: 8 });
check("another car viewed", JSON.parse(logged("PHYSICS")[1].slice(8)).plid, 8);
physics({});
check("and the own one again", JSON.parse(logged("PHYSICS")[2].slice(8)).plid, 1);
playerLeave(8);

// ---- AI cars
playerJoin(8, 0, "AI 2", "XFG", { ai: true });
aiInfo(8, 2, 90, 5500, { x: 5, y: 6, heading: 350, direction: 10, lights: ["abs"] });
check("what LFS tells of one", logged("AI ")[0], "AI 8 g2 90.0 5500.0 5.0 6.0 350.0 10.0 abs");
aiInfo(8, 2, 90, 5500, 5, 6, 0, { data: { z: 2.5, pitch: 3, roll: -4, acceleration: [1, 2, 3], rotation: [0, 0, 0.5] } });
const motion = JSON.parse(logged("AIDATA")[1].slice(7));
check("how it lies", `${motion.z} ${Math.round(motion.pitch)} ${Math.round(motion.roll)}`, "2.5 3 -4");
check("its forces", [...motion.acceleration, ...motion.rotation].join(" "), "1 2 3 0 0 0.5");
check("its velocity from the speed", motion.velocity.map(Math.round).join(" "), "0 25 0");
check("no lights without any", logged("AI ")[1], /0\.0 0\.0$/);
packet("AII", { PLID: 8, ShowLights: 0x10000800 });
check("engine damage by LFS's own bits", logged("AI ")[2], /0\.0 0\.0 engine engineSevere$/);
aiControl(8, "throttle", 0.75);
aiControl(8, "steer", -0.5);
aiControl(8, "headlights", "low");
aiControl(8, "ignition", false);
aiControl(8, "shiftUp", 1, 100);
aiControl(8, "gear", 3);
check("a gear chosen", aiInput(8, "gear"), 3);
aiControl(8, "gear", -1);
check("reverse", aiInput(8, "gear"), -1);
aiControl(8, "gear");
check("the gears left to the levers", aiInput(8, "gear"), "levers");
check("pedals", aiInput(8, "throttle"), 0.75);
check("the wheel to the left", aiInput(8, "steer"), -0.5);
check("lights", aiInput(8, "headlights"), "low");
check("a switch off", aiInput(8, "ignition"), false);
check("a lever held", aiInput(8, "shiftUp"), 1);
check("a control not used", aiInput(8, "brake"), null);
aiHelp(8, true, false, true);
check("its helps (automatic gears and clutch)", aiInput(8, "aiHelp"), 8 + 512);
setAiInfoInterval(8, 200);
check("told every 200 ms", aiInput(8, "aiInfoInterval"), 200);
aiControl(8, "reset");
check("all of them reset", aiInput(8, "throttle"), null);
aiControl(9, "throttle", 1); // no such car: nothing happens

// ---- The script loaded again with cars in the race: it is told of them as at connect
const joins = () => logged("JOIN");
const joined = joins().length;
const linesBefore = runLog().length;
aiControl(8, "throttle", 0.5);
reload();
check("the AI car is let go", aiInput(8, "stop"), true);
check("each car is told of once more", joins().slice(joined).join(" | "), "JOIN 1 true Me | JOIN 8 true AI 2");
const toldAgain = runLog().slice(linesBefore).filter((line) => /^(SESSION|JOIN)/.test(line));
check("the connection too, ahead of them", toldAgain[0], "SESSION 0");
check("once", logged("SESSION").length, 2);
check("what LFS told of them is known", carDetails(8).ai, true);
aiControl(8, "throttle", 0.75);
check("an AI car can be driven again", aiInput(8, "throttle"), 0.75);
playerLeave(8);
playerJoin(8, 0, "AI 2", "XFG", { ai: true });
check("one joining later is none that was there", joins().at(-1), "JOIN 8 false AI 2");
aiControl(8, { steer: 0.25, throttle: 1, brake: 0, gear: null, headlights: "high", ignition: true }, 500);
check(
  "several controls at once",
  ["steer", "throttle", "brake", "gear", "headlights", "ignition"].map((name) => aiInput(8, name)).join(" "),
  "0.25 1 0 levers high true",
);

// ---- The camera, and a car put elsewhere
carUpdate({ plid: 1, x: 100, y: 200, speed: 80, lap: 3, position: 2 });
check("nobody viewed but the own car", `${camera().plid} ${camera().view}`, /^\d+ driver$/);
viewCar(8, "tv");
check("another car, by the TV camera", JSON.stringify(camera()), '{"plid":8,"view":"tv"}');
wait(20);
check("the script can ask for it", viewedCar(), 8);
viewCar(1);
check("the camera stays as it is", JSON.stringify(camera()), '{"plid":1,"view":"tv"}');
viewCar(99, "heli");
check("a car that is not there is not viewed", JSON.stringify(camera()), '{"plid":1,"view":"tv"}');
setCamera({ x: 10, y: -20.5, z: 3 });
check(
  "a camera of its own",
  JSON.stringify(camera()),
  '{"plid":1,"view":"free","x":10,"y":-20.5,"z":3,"heading":0,"pitch":0,"fov":60,"ms":0}',
);
setCamera({ x: 1, y: 2, z: 3, heading: 270, pitch: -15, fov: 35 }, 400);
const shot = camera();
check("which way it looks", `${shot.heading} ${shot.pitch.toFixed(0)} ${shot.fov} ${shot.ms}`, "270 -15 35 400");
viewCar(8, "heli");
check("back on a car", JSON.stringify(camera()), '{"plid":8,"view":"heli"}');
setCamera({ x: 1, y: 2, z: 3 });
reload();
check("the car's again when the script ends", camera().view, "heli");
viewCar(1, "tv");
check("not put anywhere yet", movedTo(1), null);
moveCar(1, -12.5, 40.25, 90, true);
wait(20);
check("put elsewhere", JSON.stringify(movedTo(1)), '{"x":-12.5,"y":40.25,"heading":90,"repaired":true}');
check("an update tells it", logged("CAR 1").at(-1), "CAR 1 h=90.00 d=90.00 drift=0.0");
check("it was reset", logged("RESET").join(), "RESET 1 true");
check("in the lap it was in", `${lapNumber(1)} ${racePosition(1)} ${speedKmh(1)}`, "3 2 0");
moveCar(1, 0, 0, -90);
check("with its damage, heading east", `${movedTo(1).heading} ${movedTo(1).repaired}`, "270 false");
raceStart("race", 5);
moveCar(1, 5, 5, 0);
wait(20);
check("in the first lap of a new race", lapNumber(1), 1);
moveCar(99, 0, 0, 0);
check("a car that is not there is not moved", movedTo(99), null);

// ---- The start lights
check("LFS switches them itself", lights(), null);
setLights("main", ["red1", "red2"]);
check("two reds", lights().join(), "red1,red2");
setLights("main", []);
check("all off", lights().join(), "");
setLights("main", "green");
check("one by its name", lights().join(), "green");
setLights("layout", ["red", "amber"], 7);
check("those of a layout by their number", `${lights(7)} ${lights(8)}`, "red,amber null");
setLights("layout", ["green"]);
check("every one of it", `${lights(7)} ${lights(8)}`, "green green");
setLights("layout");
check("LFS's again, the main ones not", `${lights(7)} ${lights()}`, "null green");
reload();
check("and those when the script ends", lights(), null);

// ---- Packets the script sends
const sent = () => JSON.stringify(sentPackets({ clear: true }));
sendPacket("TINY", [0, 0, 0, 7]);
check("a packet, its size and type filled in", sent(), '[{"type":"TINY","data":[1,3,0,7]}]');
sendPacket("ttc", [0, 0, 5, 1]);
check("bytes left out are 0", sent(), '[{"type":"TTC","data":[2,61,5,1,0,0,0,0]}]');
sendPacket("AXM", [0, 0, 0, 1, 0, 1, 0, 0, 16, 0, 32, 0, 1, 0, 20, 0]);
check("as many bytes as its objects have", sentPackets({ clear: true })[0].data.length, 16);
sendPacket("MTC", [0, 0, 0, 0, 0, 0, 0, 0, ...[..."hello"].map((c) => c.charCodeAt(0)), 0]);
check("a text is made a multiple of 4", sentPackets({ clear: true })[0].data.length, 16);
check("and is told", messages(), "0: hello");
sendPacket("OCO", [0, 0, 0, 0, 5, 240, 0, 1]);
check("LFS does what it says", lights()?.join(), "red1");
reload();
messages({ clear: true });
sentPackets({ clear: true });

// ---- Objects on the track
const list = () => objects().map((o) => `${o.color} ${o.kind} ${o.x},${o.y} ${o.heading}`.trim());
sendPacket("AXM", [0, 0, 0, 0, 0, 3, 0, 0]); // PMO_CLEAR_ALL: the one of above
wait(1); // LFS tells of it: what was placed before is forgotten
const first = placeObject("cone", 10, 20.5);
const second = placeObject("cone", 12, 20.5, 90, { color: "lightBlue" });
check("two objects", list().join(" / "), "red cone 10,20.5 0 / lightBlue cone 12,20.5 90");
check("each with its number", second, first + 1);
const more = [
  placeObject("arrowCurveRight", 0, 0, 0, { color: "yellow" }),
  placeObject("DISTANCE100", 4, 0),
  placeObject("startLights", 8, 0, 270),
  placeObject(172, 12, 0, 0, { flags: 5 }),
];
check("pictures and colours by their names", list().slice(2, 4).join(" / "), "yellow arrowCurveRight 0,0 0 / distance100 4,0 0");
check("one LFS has by its number only", objects()[5].kind, 172);
removeObject(first);
removeObject(9999);
check("one taken away", list()[0], "lightBlue cone 12,20.5 90");
objectHit(1, 7, 12, 20.4);
check("a hit tells its number", logged("OBJECT").at(-1), `OBJECT 1 7.0 12 20.375 ${second}`);
objectHit(1, 7, 50, 50);
check("another object has none", logged("OBJECT").at(-1), "OBJECT 1 7.0 50 50 null");
for (const number of more) removeObject(number);
check("those by their numbers", objects().length, 1);
for (let i = 0; i < 130; i++) placeObject("tyres2", i, 100);
check("more than a packet holds", objects().length, 131);
reload();
check("all gone with the script", objects().length, 0);
placeObject("cone", 1, 1, 90, { color: "green" });
placeObject("markerULeft", 2, 1, 0, { z: 12.5 });
placeObject("arrowLeft", 3, 1, 0, { flags: 129 });
placeObject(172, 4, 1, 180, { flags: 7 });
saveLayout("My course");
const before = JSON.stringify(objects());
removeObject();
check("all at once", objects().length, 0);
const layout = loadLayout("My course");
check("a layout as it was saved", JSON.stringify(layout), before);
check("one that floats keeps its flags", `${layout[2].color} ${layout[2].kind} ${layout[2].flags}`, "yellow arrowLeft 129");
for (const o of layout) placeObject(o.kind, o.x, o.y, o.heading, o);
check("and placed again as it is", JSON.stringify(objects()), before);
removeObject();
check("a layout there is not", loadLayout("Another"), null);
messages({ clear: true });
sentPackets({ clear: true });

// ---- Drawings over LFS: every shape, one in the place of another, taken away, gone with the script
const drawn = () =>
  drawings()
    .map((d) => d.name)
    .join();
const shapes = [
  { shape: "line", points: [0, 0, 10, 5.5, 20, -3], color: "red", thickness: 1, smooth: true },
  { shape: "area", points: [0, 0, 10, 0, 5, 8], color: "#ff8000", opacity: 0.5 },
  { shape: "box", x: 0, y: 0, width: 40, height: 20, thickness: 0.4 },
  { shape: "circle", x: 0, y: 0, radius: 15, color: "BLACK", opacity: 0 },
  { shape: "arc", x: 0, y: 0, radius: 15, from: -135, to: 135 },
  { shape: "text", x: 0, y: 8, text: '^16 250 "rpm", \\ Ω [1, 2] {}', size: 6, align: "center" },
  { shape: "image", file: "logo.png", x: 0, y: 0, width: 20 },
];
draw("dial", 180, 160.5, shapes);
draw("Größe", 0, 0, []);
check("two drawings", drawn(), "dial,Größe");
check("their places", `${drawings()[0].x} ${drawings()[0].y}`, "180 160.5");
check("the shapes as they were given", JSON.stringify(drawings()[0].shapes), JSON.stringify(shapes));
draw("dial", 10, 20, [{ shape: "line", points: Array.from({ length: 400 }, (_, i) => i / 3) }]);
check(
  "another in its place",
  `${drawings()[0].x} ${drawings()[0].shapes[0].points.length} ${drawn()}`,
  "10 400 dial,Größe",
);
check(
  "as large as drawn, upright, whole",
  `${drawings()[0].rotate} ${drawings()[0].scale} ${drawings()[0].opacity}`,
  "0 1 1",
);

// ... and those with gradients, dashes, paths of SVG, texts in LFS's colours, groups
const richer = [
  {
    shape: "box",
    x: 0,
    y: 0,
    width: 40,
    height: 20,
    corner: 4,
    rotate: 30,
    color: { from: [0, 0], to: [0, 20], colors: ["red", "#00ff0080"], at: [0, 0.8] },
  },
  { shape: "circle", x: 0, y: 0, radius: 9, color: { x: 1, y: 1, radius: 9, colors: ["white", "grey", "black"] } },
  { shape: "line", points: [0, 0, 9, 9], dash: [2, 1], ends: "round" },
  { shape: "path", d: "M10-5.5h5v5l-1e1,2c1 2 3 4 5 6s1 2 3 4Q1 2 3 4T9 9a4 4 0 01.5.5ZM3 3m1,1 2,2", evenOdd: true },
  { shape: "path", d: "", x: 3, y: 4, scale: 2, rotate: 90, thickness: 1 },
  { shape: "text", x: 0, y: 0, text: "^1a^8b", codes: true, outline: "black", font: "Arial", bold: false, italic: true },
  { shape: "image", file: "logo.png", x: 0, y: 0, height: 9, part: [0, 0, 16, 16], rotate: 45 },
  {
    shape: "group",
    x: 5,
    y: 5,
    scale: 2,
    opacity: 0.5,
    clip: { shape: "circle", x: 0, y: 0, radius: 5 },
    shapes: [{ shape: "group", shapes: [shapes[0]] }, shapes[5]],
  },
];
draw("richer", 100, 100, richer);
check("richer shapes as they were given", JSON.stringify(drawings()[2].shapes), JSON.stringify(richer));
const file = savePicture("events");
check("a picture of all of it", file, /LfsUIPictures\\.*events\.png$/);
check("... is a PNG file", readFile(file).length > 1000);
removeDrawing("richer");

// ... moved, turned and faded without being drawn again
const dial = () => drawings().find((d) => d.name === "dial");
check("moved at once", moveDrawing("dial", { x: 20, opacity: 0.5 }), true);
check("there, the rest as it was", `${dial().x} ${dial().y} ${dial().opacity} ${dial().scale}`, "20 20 0.5 1");
moveDrawing("dial", { rotate: 1000 }, 60000);
check("it has only begun to turn", dial().rotate < 500);
moveDrawing("dial", { rotate: -90, scale: 2 }, 150, "inOut");
moveDrawing("dial", { y: 50 }, 150);
check(
  "each goes its own way",
  waitFor(() => dial().rotate === -90 && dial().scale === 2 && dial().y === 50),
);
check("a drawing there is not", moveDrawing("nothing", { x: 1 }), false);
draw("dial", 10, 20, []);
check("drawn again as it is drawn", `${dial().x} ${dial().rotate} ${dial().scale} ${dial().opacity}`, "10 0 1 1");
removeDrawing("nothing");
removeDrawing("dial");
check("one taken away", drawn(), "Größe");
draw("dial", 10, 20, shapes);
removeDrawing();
check("all taken away", drawn(), "");
draw("dial", 10, 20, shapes);
reload();
check("gone as the script is loaded again", drawn(), "");

// ---- A setup a player sends
setup(1, "XRG", 45, "0a1b2c3d".padEnd(240, "f0"));
check("a setup", logged("SETUP")[0], "SETUP 1 XRG 45 240 0a1b2c3d");

// ---- Chat lines: who said them, no commands
typeLine("hello all");
typeLine("!standings");
typeLine("/i standings");
check("a chat line", logged("CHAT").join(", "), "CHAT 0 1 Me: hello all");

// ---- Other projects running at once: every kind of data as it was sent, both ways
const things = [{ a: 1.1, b: [true, null, "Î©^1 \"x\""] }, [1, 2], "{no object", "", 0.1, -3, 1 / 3, 1e21, true, null];
for (const thing of things) {
  toldProjects({ clear: true });
  projectMessage("bank", "echo", thing);
  const json = JSON.stringify(thing);
  check(`told ${json}`, runLog().at(-1), plain(`TOLD bank echo ${json}`)); // the log shows no colours
  check("... and answered the same", JSON.stringify(toldProjects()), `[{"name":"echoed","data":${json}}]`);
  check("... shared the same", JSON.stringify(getShared("last")), json);
}
projectMessage("bank", "hello");
check("a message without data", runLog().at(-1), "TOLD bank hello null");
shared("bank", "rates", { tow: 100 });
check("a value another project shares", runLog().at(-1), 'SHARED bank rates {"tow":100} {"tow":100}');
const told = runLog().length;
shared("bank", "rates", { tow: 100 });
check("the same again is no change", runLog().length, told);
shared("bank", "rates", null);
check("taken back", runLog().at(-1), "SHARED bank rates null null");
check("a value there is not", getShared("nothing"), null);

// ---- LFS's packets as they come, ahead of their events; the car positions are left out
packet("VTN", [0, 0, 0, 0, 5, 1]);
check("a packet, its size and type filled in", logged("PACKET VTN")[0], "PACKET VTN 2 16 0 0 5 1 0 0");
split(1, 2, 40000);
const at = (start) => runLog().findLastIndex((line) => line.startsWith(start));
check("a packet comes ahead of its event", at("PACKET SPX") === at("SPLIT 2") - 1);
check("no car positions", logged("PACKET MCI").length, 0);

// ---- What LFS flags a car for: each change once
carUpdate({ plid: 1, flags: ["yellow", "offTrack"] });
carUpdate({ plid: 1, flags: "yellow" });
carUpdate({ plid: 1, flags: "yellow" }, { plid: 9, flags: ["blue", "retired", "lagging"] });
check(
  "the flags raised and taken back",
  logged("FLAG").join(", "),
  "FLAG 1 yellow true, FLAG 1 offTrack true, FLAG 1 offTrack false, " +
    "FLAG 9 blue true, FLAG 9 retired true, FLAG 9 lagging true",
);

// ---- What LFS tells of a car as it joins
check("nothing told", logged("DETAILS 1")[0], /ai=false .*"fuel":null,"tyres":\["","","",""\]/);
playerJoin(7, 0, "AI 1", "XRR", {
  ai: true,
  addedMass: 40,
  restriction: 5,
  tractionControl: true,
  symmetricWheels: true,
  fuel: 62,
  tyres: ["R2", "R2", "R3", "R3"],
});
check(
  "all of it",
  logged("DETAILS 7")[0],
  'DETAILS 7 ai=true {"ai":true,"addedMass":40,"restriction":5,"tractionControl":true,"abs":false,' +
    '"symmetricWheels":true,"fuel":62,"tyres":["R2","R2","R3","R3"],"controls":["autoClutch","wheel"]}',
);
check("of a car that is not there", carDetails(99), null);
playerLeave(7);
check("nor any more", carDetails(7), null);

// ---- LFS tells the AI cars twice as single player opens, before a race: a script once. In a race it is a car back
// from the pits
const timesTold = (plid) => logged("JOIN " + plid + " ").length;
const aiJoins = (car = "XRR") => playerJoin(20, 0, "AI 20", car, { ai: true });
aiJoins();
aiJoins();
check("back from the pits in a race: told again", timesTold(20), 2);
raceEnd();
aiJoins();
check("in the race setup screen: told", timesTold(20), 3);
aiJoins();
check("the same again: not told", timesTold(20), 3);
aiJoins("FZR");
check("with another car: told", timesTold(20), 4);
playerLeave(20);
aiJoins("FZR");
check("after it left: told", timesTold(20), 5);
raceStart();
aiJoins("FZR");
aiJoins("FZR");
check("the race started: each time", timesTold(20), 7);
playerLeave(20);

// ---- Admins of the server
check("the host is an admin", isAdmin(0), true);
check("of a connection not reached", isAdmin(-1), false);
adminChange(0, false);
check(
  "no longer one, told within seconds",
  waitFor(() => !isAdmin(0), 7000),
);
adminChange(0, true);
check(
  "one again",
  waitFor(() => isAdmin(0), 7000),
);
check("not in host mode", isHost(), false);

// ---- A mod's car, by its SkinID; the race functions know a car from its first update on
playerJoin(2, 0, "Mod", "1A2B3C");
check("a car before its first update", carModel(2), "");
carUpdate({ plid: 2, speed: 10 });
check("a mod's car", carModel(2), "1A2B3C");

// ---- Names in other alphabets, as LFS writes them
moveCar(2, 10, 10, 0);
check("moved", movedTo(2) !== null);
playerLeave(2);
playerJoin(2, 0, "Next", "XFG");
check("not the next car with its plid", movedTo(2), null);
playerJoin(3, 0, "????? Žižka ??", "XRG");
check("a name in Greek, Czech and Japanese letters", logged("JOIN 3")[0], "JOIN 3 false ????? Žižka ??");

typeLine('!say "a\\b" ??');
check("quotes and backslashes in the log", runLog(), /command say "a\\b" ??/);

// ---- What a test cannot do
const refused = (action) => {
  try {
    action();
    return "";
  } catch (error) {
    return error.message;
  }
};
check(
  "a parameter that there is not",
  refused(() => lap(1, 60000, { laps: 2 })),
  /lap has no laps/,
);
check(
  "too few arguments",
  refused(() => lap(1)),
  /too few arguments/,
);
check(
  "a driver's car is not controlled",
  refused(() => aiControl(1, "throttle", 1)),
  /Car 1 has a driver/,
);
check(
  "a control that there is not",
  refused(() => aiControl(8, "wings", 1)),
  /no control "wings"/,
);
check(
  "one without its value",
  refused(() => aiControl(8, "brake")),
  /"brake" needs a value/,
);
check(
  "a button that is not shown",
  refused(() => click(1)),
  /Button 1 is not shown/,
);
check(
  "a packet LFS does not have",
  refused(() => packet("XYZ", [])),
  /there is no "XYZ"/,
);
check(
  "a kind there is not",
  refused(() => placeObject("cow", 1, 1)),
  /there is no kind "cow"/,
);
check(
  "a colour it does not have",
  refused(() => placeObject("post", 1, 1, 0, { color: "blue" })),
  /a post is green, orange, red, white, not "blue"/,
);
check(
  "nor one for what has none",
  refused(() => placeObject("bale", 1, 1, 0, { color: "blue" })),
  /a bale has no colours/,
);
check(
  "an object off the map",
  refused(() => placeObject("cone", 3000, 1)),
  /placeObject: x and y are -2047 to 2047/,
);
check(
  "a field of its own",
  refused(() => placeObject("cone", 1, 1, 0, { size: 3 })),
  /"size" is none of color, z, flags/,
);
check(
  "a layout of another folder",
  refused(() => loadLayout("..\\secret")),
  /by its name alone/,
);
check("no object of these", objects().length, 0);
const wrongShapes = [
  ["no array", { shape: "line" }, /draw: the shapes are an array/],
  ["no shape", [{ shape: "star" }], /draw: shape 0: "star" is no shape: line, area/],
  ["a second one that is wrong", [shapes[0], { shape: "line" }], /shape 1: a line needs its points/],
  [
    "a field of another shape",
    [{ shape: "circle", x: 0, y: 0, radius: 1, points: [] }],
    /a circle has no points, only/,
  ],
  ["a field there is not", [{ shape: "circle", colour: "red" }], /"colour" is none of/],
  ["an area of two points", [{ shape: "area", points: [0, 0, 1, 1] }], /3 to 2000 of both/],
  ["half a point", [{ shape: "line", points: [0, 0, 1] }], /points: an array of numbers, x and y in turn/],
  ["a point that is no number", [{ shape: "line", points: [0, 0, 1, NaN] }], /points: null is no number/],
  [
    "an image of another folder",
    [{ shape: "image", file: "..\\logo.png", x: 0, y: 0, width: 9 }],
    /by its file's name alone/,
  ],
  ["an image of no size", [{ shape: "image", file: "logo.png", x: 0, y: 0 }], /needs its width or its height/],
  ["a colour there is not", [{ shape: "area", points: [0, 0, 1, 1], color: "pink" }], /"pink" is no colour/],
  ["an opacity above 1", [{ shape: "text", x: 0, y: 0, text: "a", opacity: 2 }], /opacity is a number, 0 to 1/],
  [
    "an alignment there is not",
    [{ shape: "text", x: 0, y: 0, text: "a", align: "top" }],
    /align is one of left, center, right/,
  ],
  ["a point too much", [{ shape: "line", points: [0, 0, 1, 1, 2] }], /as many of both/],
  ["a path that is none", [{ shape: "path", d: "M0 0L10 x" }], /a number is missing at character 9 of the path, "x"/],
  ["a path that begins nowhere", [{ shape: "path", d: "L1 1" }], /M is missing at character 1/],
  ["a gradient of one colour", [{ ...shapes[2], color: { radius: 5, colors: ["red"] } }], /its colors, an array of 2 to 16/],
  ["a gradient without a way", [{ ...shapes[2], color: { colors: ["red", "blue"] } }], /needs from and to/],
  ["a gradient with a place short", [
    { ...shapes[2], color: { radius: 5, colors: ["red", "blue"], at: [0] } },
  ], /at: an array of as many numbers as there are colors/],
  ["a gap of nothing", [{ shape: "line", points: [0, 0, 1, 1], dash: [0] }], /dash: 0 is no number from 0.01/],
  ["ends there are not", [{ shape: "line", points: [0, 0, 1, 1], ends: "sharp" }], /ends is one of flat, round, square/],
  ["a flag that is none", [{ shape: "text", x: 0, y: 0, text: "a", bold: "no" }], /bold is true or false/],
  ["a part of nothing", [
    { shape: "image", file: "logo.png", x: 0, y: 0, width: 9, part: [0, 0, 0, 5] },
  ], /part: its width and height are more than 0/],
  ["a wrong shape in a group", [{ shape: "group", shapes: [shapes[0], { shape: "box" }] }], /shape 0: shape 1: a box needs/],
  ["a clip that is a line", [{ shape: "group", shapes: [], clip: shapes[0] }], /clip is a box, a circle, an area or a path/],
  ["groups without an end", [
    Array.from({ length: 9 }).reduce((inner) => ({ shape: "group", shapes: [inner] }), shapes[0]),
  ], /groups are at most 8 deep/],
  ["too many shapes in groups", [
    { shape: "group", shapes: Array.from({ length: 1000 }, () => shapes[3]) },
  ], /a drawing has 1000 shapes at most/],
];
for (const [what, list, error] of wrongShapes) {
  check(
    `a drawing with ${what}`,
    refused(() => draw("wrong", 0, 0, list)),
    error,
  );
}
check(
  "a drawing without a name",
  refused(() => draw("", 0, 0, [])),
  /a drawing needs a name/,
);
check(
  "a name that is no line's",
  refused(() => draw("a=b", 0, 0, [])),
  /one line without =/,
);
check(
  "a drawing nowhere",
  refused(() => draw("wrong", NaN, 0, [])),
  /x and y are places on the screen/,
);
check("no drawing of these", drawings().length, 0);
for (const [what, place, error] of [
  ["to no place", 5, /where to is an object/],
  ["by a name there is not", { angle: 5 }, /"angle" is none of x, y, rotate, scale, opacity/],
  ["beyond being seen", { opacity: 2 }, /opacity is a number, 0 to 1/],
]) {
  check(
    `a drawing moved ${what}`,
    refused(() => moveDrawing("wrong", place, 100)),
    error,
  );
}
check(
  "a drawing moved in a way there is not",
  refused(() => moveDrawing("wrong", { x: 1 }, 100, "bounce")),
  /the way is one of linear, in, out, inOut/,
);
check(
  "a picture in another folder",
  refused(() => savePicture("..\\x")),
  /by its name alone/,
);
check(
  "a packet LFS does not take",
  refused(() => sendPacket("LAP", [])),
  /LFS takes no packet "LAP"/,
);
check(
  "one that would start the connection again",
  refused(() => sendPacket("ISI", [])),
  /would end the connection/,
);
check(
  "one that would close it",
  refused(() => sendPacket("TINY", [0, 0, 0, 2])),
  /would end the connection/,
);
check(
  "one that is too long",
  refused(() => sendPacket("TINY", [0, 0, 0, 7, 1])),
  /this TINY has 4 bytes at most, not 5/,
);
check(
  "one with more objects than it says",
  refused(() => sendPacket("AXM", [0, 0, 0, 1, 0, 1, 0, 0, ...Array(16).fill(1)])),
  /this AXM has 16 bytes at most, not 24/,
);
check(
  "a number that is no byte",
  refused(() => sendPacket("SMALL", [0, 0, 0, 3, 300])),
  /byte 4 is 300, not 0 to 255/,
);
check(
  "no array",
  refused(() => sendPacket("TINY", "ping")),
  /an array of its bytes/,
);
check("none of them is sent", sentPackets().length, 0);
check(
  "one wrong among several",
  refused(() => aiControl(8, { throttle: 0.5, wings: 1 })),
  /no control "wings"/,
);
check(
  "a view there is not",
  refused(() => viewCar(1, "side")),
  /no view "side"/,
);
check(
  "a bulb that there is not",
  refused(() => setLights("main", ["red1", "amber"])),
  /main lights have no bulb "amber"/,
);
check(
  "a number that a layout's lights cannot have",
  refused(() => setLights("layout", ["red"], 64)),
  /numbered 0 to 63/,
);
check(
  "a camera without its height",
  refused(() => setCamera({ x: 1, y: 2 })),
  /needs x, y and z/,
);
check(
  "a field it does not have",
  refused(() => setCamera({ x: 1, y: 2, z: 3, zoom: 2 })),
  /"zoom" is none of/,
);
check(
  "a place off the map",
  refused(() => moveCar(1, 5000, 0, 0)),
  /x and y are -2047 to 2047/,
);
check(
  "no place at all",
  refused(() => moveCar(1, undefined, 0, 0)),
  /./,
);
check("nothing of them is sent", aiInput(8, "throttle"), 1);
stopLfs();
check(
  "LFS not started",
  refused(() => lap(1, 60000)),
  /call startLfs first/,
);

// ---- On another computer's server: ucid 0 has this computer's names, never the host's, nor afterwards in single player
const names = () => `${userName(0)}|${playerName(0)}`;
startLfs("BL1");
connectionJoin(0, "host", "Host Driver", { remote: true });
check("a server's host is not this computer's driver", names(), "|");
connectionJoin(3, "me", "Me");
connectionJoin(0, "host", "Host Driver", { remote: true });
check("this computer's names on a server", names(), "me|Me");
connectionJoin(5, "nikos", "Νίκος", { remote: true });
typeLine("γειά σου", 5);
typeLine("καλημέρα", 3);
check("another computer's chat line", logged("CHAT")[0], "CHAT -1 0 Νίκος: γειά σου");
check("this computer's, on a server", logged("CHAT")[1], "CHAT 0 0 Me: καλημέρα");
startLfs("BL1");
check("the names end with the connection", names(), "|");
connectionJoin(0, "", "Me");
check("single player: the user name of the last time online", names(), "me|Me");

// ---- How a driver steers, and the helps: as they join, and changed while driving
startLfs("BL1");
joinMe();
check("a wheel, no helps", carDetails(1).controls.join(), "wheel");
playerControls(1, ["mouse", "autoGears", "customView"]);
check("changed", carDetails(1).controls.join(), "autoGears,mouse,customView");
playerControls(2, ["keyboard", "brakeHelp", "autoClutch"]);
playerJoin(2, 0, "AI 1", "XFG", { ai: true });
check("before they join", carDetails(2).controls.join(), "brakeHelp,autoClutch,keyboard");
check("... told with it", logged("DETAILS 2")[0], /"controls":\["brakeHelp","autoClutch","keyboard"\]/);
packet("PFL", [0, 0, 0, 2, 0x90, 0x10, 0, 0]);
check("as LFS sends them", carDetails(2).controls.join(), "shifter,axisClutch,keyboard");
playerControls(2, []);
check("none of them", carDetails(2).controls.join(), "wheel");

// ---- A car reset by its driver, and one a project moved, which LFS tells in the same way
startLfs("BL1");
joinMe();
carReset(1);
moveCar(1, 10, 20, 0);
wait(2100);
carReset(1);
check("who reset the car", logged("RESET").join(), "RESET 1 false,RESET 1 true,RESET 1 false");

// ---- A host's /clear: LFS tells of all cars in one packet, TINY_CLR
startLfs("BL1");
joinMe();
playerJoin(2, 0, "AI 1", "XFG", { ai: true });
playerLeave(2);
playerJoin(3, 0, "AI 2", "XFG", { ai: true });
packet("TINY", [0, 0, 0, 12]);
check("every car leaves, once", logged("LEFT").join(), "LEFT 2 null,LEFT 1 null,LEFT 3 null");

// ---- The track: told once the script has loaded, and each time it is another one
startLfs("SO1");
joinMe();
check("the track as LFS tells it", logged("TRACK").join(), "TRACK SO1 true");
raceStart("race", 5);
raceEnd();
setTrack("SO1");
check("not again for the same one", logged("TRACK").length, 1);
setTrack("SO1R");
check("another one", logged("TRACK")[1], "TRACK SO1R true");
reload();
check("a script loaded again is told", logged("TRACK").slice(2).join(), "TRACK SO1R true");
startLfs("KY2");
check("LFS started again: its track alone", logged("TRACK").join(), "TRACK KY2 true");

// ---- Another name: of this computer's driver, not its AI drivers; of another computer's; in host mode
joinMe();
playerJoin(2, 0, "AI 1", "XFG", { ai: true });
carUpdate({ plid: 1 }, { plid: 2 });
playerRename(0, "Myself");
check("another name, known already", logged("RENAME").join(), "RENAME 0 Me Myself Myself Myself AI 1");
playerRename(0, "Myself");
check("the same one, for a number plate, is none", logged("RENAME").length, 1);
connectionJoin(3, "bob", "Bob", true);
playerRename(3, "Bobby");
check("another computer's player", logged("RENAME")[1], "RENAME -1 Bob Bobby  Myself AI 1");
startLfs({ host: true });
connectionJoin(3, "bob", "Bob", true);
playerJoin(1, 3, "Bob", "XFG");
carUpdate({ plid: 1 });
playerRename(3, "Bobby");
check("a guest's in host mode", logged("RENAME").join(), "RENAME 3 Bob Bobby Bobby Bobby");
