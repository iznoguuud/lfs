// Tests of LFS's own files as a script reads them (loadSetup, loadReplay, loadLap, loadTrackShape, loadCarInfo,
// lfsFiles), on files.lfsproj. The files are made by the test's own functions (Source\LfsUITestFiles.js), value by value at the offsets of
// the formats' descriptions.
// Run it: LfsUIRunnerCon.exe files.test.js

startLfs("BL1");
joinMe();

const json = JSON.stringify;
const refused = (run) => {
  try {
    run();
    return "";
  } catch (error) {
    return error.message;
  }
};

// ================= A setup: LFS's own FBM_RACE_blackwood
const FBM =
  "81003203000016440506000014554000010100326062103bc72876216b19f1150000ef7b00001405af47613e00606a4700a08c4500a08c450000fa45000000000d1400002b2b000a03021e149b009b001f856b3e00c82f4700c05a4500409c450050c34600000000083c00003737000602011919a000a000";
const fbmFile = (version) => setupFile(FBM, version);
saveBytes("FBM_race.set", fbmFile(2));
const fbm = loadSetup("FBM_race");
check("a setup has the text of onSetup", fbm.setup, FBM);
const { setup: text, ...values } = fbm;
check("and the values of setupValues", json(values), json(setupValues(text)));
check("its gears", `${fbm.gears.join()} ${fbm.finalDrive}`, "3.19,2.115,1.615,1.415,1.195,1.1,0.5 3.889");
check("its name with the extension", loadSetup("fbm_race.SET")?.brakeStrength, 600);
check("a setup there is not", loadSetup("XFG_none"), null);
saveBytes("new.set", fbmFile(4));
check(
  "one of a newer LFS",
  refused(() => loadSetup("new")),
  /loadSetup: new: it is of a newer LFS/,
);
saveBytes("old.set", fbmFile(1));
check(
  "one of an old LFS",
  refused(() => loadSetup("old")),
  /of an old LFS/,
);
saveBytes("cut.set", fbmFile(2).slice(0, 100));
check(
  "one cut short",
  refused(() => loadSetup("cut")),
  /its end is missing/,
);
saveBytes("none.set", binaryFile(132).text(0, "LFSLYT").bytes());
check(
  "no setup",
  refused(() => loadSetup("none")),
  /it is no setup of LFS/,
);
check(
  "a file of another folder",
  refused(() => loadSetup("..\\secret")),
  /by its name alone/,
);

// ================= Replays
const spr = (lfsVersion, length) =>
  replayFile({
    lfsVersion,
    length,
    track: "BL2R",
    laps: 3,
    wind: 1,
    weather: 2,
    cars: 7,
    hotlap: true,
    name: "^1Me",
    flags: 8 + 512 + 1024,
    bestLapNumber: 2,
    splits: [26614, 58688, 81855],
  });
saveBytes("hotlap.spr", spr("0.8D", 14923));
const hotlap = loadReplay("hotlap");
check(
  "a replay of one driver",
  json(hotlap),
  json({
    multiplayer: false,
    lfsVersion: "0.8D",
    track: "BL2R",
    trackName: "Blackwood",
    kind: "race",
    laps: 3,
    minutes: 0,
    weather: 2,
    wind: 1,
    cars: 7,
    hotlap: true,
    user: "me",
    name: "^1Me",
    car: "XF GTI",
    controls: ["autoGears", "autoClutch", "mouse"],
    length: 14923,
    bestLapNumber: 2,
    splits: [26614, 58688, 81855],
  }),
);
saveBytes("older.spr", spr("0.7F", 1689));
check("the length of an older LFS, in hundredths", loadReplay("older").length, 16890);
saveBytes("unknown.spr", spr("0.8D", 0));
check("one not known", loadReplay("unknown").length, null);

const ann = { name: "Ann", car: "FZR", plate: "PLATE678", lapsDone: 40, stops: 2, penaltySeconds: 30, flags: 16 + 128 };
Object.assign(ann, { raceTime: 7200123, bestLap: 90456, start: 5, addedMass: 20, restriction: 10 });
const mpr = replayFile({
  track: "WE1X",
  trackName: "Westhill",
  laps: 192,
  cars: 12,
  joinedLate: true,
  started: 1767000000000,
  results: [ann, { name: "Bob", car: "XRG", disqualified: true }],
});
saveBytes("night.mpr", [...mpr, 1, 2, 3]);
const night = loadReplay("night.mpr");
check(
  "a race of many",
  [night.multiplayer, night.track, night.kind, night.laps, night.minutes, night.cars].join(),
  "true,WE1X,race,0,120,12",
);
check("when it began", new Date(night.started).toISOString(), "2025-12-29T09:20:00.000Z");
check("joined late", night.joinedLate);
check(
  "a result",
  json(night.results[0]),
  json({
    position: 1,
    name: "Ann",
    user: "ann",
    plate: "PLATE678",
    car: "FZR",
    raceTime: 7200123,
    bestLap: 90456,
    lapsDone: 40,
    stops: 2,
    penaltySeconds: 30,
    disqualified: false,
    start: 5,
    addedMass: 20,
    restriction: 10,
    controls: ["shifter", "axisClutch", "wheel"],
  }),
);
check(
  "the second one",
  `${night.results[1].position} ${night.results[1].name} ${night.results[1].disqualified}`,
  "2 Bob true",
);
saveBytes("night.spr", spr("0.8D", 1));
check(
  "both of one name by their extension",
  `${loadReplay("night.mpr").multiplayer} ${loadReplay("night.spr").multiplayer}`,
  "true false",
);
saveBytes("cut.mpr", mpr.slice(0, 200));
check(
  "results cut short",
  refused(() => loadReplay("cut")),
  /loadReplay: cut: its end is missing/,
);
check("a replay there is not", loadReplay("nothing"), null);

// ================= A lap: its blocks are larger than today's, as LFS may make them
const sizes = { head: 1100, block: 240, wheel: 40, wheelsAt: 72 };
const BLOCKS = 25;
const still = {
  suspension: 0,
  steer: 0,
  load: 0,
  sideForce: 0,
  driveForce: 0,
  rotation: 0,
  lean: 0,
  airTemperature: 0,
  slip: 0,
};
const turned = {
  ...still,
  suspension: 0.05,
  steer: 10,
  load: 2500,
  sideForce: 100,
  driveForce: 200,
  rotation: 30,
  airTemperature: 21,
  slip: 0.2,
};
const raf = lapFile({
  sizes,
  config: "GP Track",
  weather: "Bright Clear",
  flags: 8 + 64,
  splits: [30000, 60000, 95000],
  mass: 1010,
  frontAntiRoll: 30,
  rearAntiRoll: 20,
  finalDrive: 4.5,
  gears: [3.25, 2, 1.5, 1.25, 1],
  wheels: [
    {
      x: -0.75,
      y: -1.25,
      z: -0.25,
      radius: 0.3,
      width: 0.2,
      travel: 0.15,
      tyre: 4,
      stiffness: 40,
      bumpDamping: 3,
      reboundDamping: 5,
      maxBrake: 1500,
    },
  ],
  points: Array.from({ length: BLOCKS }, (_, i) => ({
    ...{
      throttle: 1,
      brake: 0.5,
      clutch: 0.25,
      steer: 30,
      gear: 2,
      sideG: -1,
      forwardG: 0.5,
      upG: 1.5,
      rpm: 100,
      heading: 90,
    },
    ...{ x: i, y: -2, z: 0.5, speed: (10 + i) * 3.6, lapDistance: i, trackDistance: 5 * i, wheels: [still, turned] },
  })),
});
saveBytes("lap.raf", raf);
// Where LFS's own files were seen to have them: the forces to the side and ahead, then the load
const wheelAt = sizes.head + sizes.wheelsAt + sizes.wheel;
const singles = new Float32Array(new Uint8Array(raf.slice(wheelAt + 8, wheelAt + 20)).buffer);
check("a wheel's forces and load in their order", Array.from(singles).join(), "100,200,2500");
const lap = loadLap("lap");
check(
  "what a lap tells",
  json({ ...lap, wheels: lap.wheels.length, points: lap.points.length }),
  json({
    lfsVersion: "0.8D",
    track: "BL1",
    trackName: "Blackwood",
    config: "GP Track",
    weather: "Bright Clear",
    name: "Me",
    car: "XF GTI",
    controls: ["autoGears", "brakeHelp"],
    legal: true,
    splits: [30000, 60000, 95000],
    trackLength: 3300,
    mass: 1010,
    sprungMass: 900,
    frontAntiRoll: 30,
    rearAntiRoll: 20,
    finalDrive: 4.5,
    gears: [3.25, 2, 1.5, 1.25, 1],
    wheels: 4,
    points: 3,
  }),
);
check(
  "a wheel of it",
  json(lap.wheels[0]),
  '{"x":-0.75,"y":-1.25,"z":-0.25,"radius":0.3,"width":0.2,"travel":0.15,"tyre":"road super","stiffness":40,"bumpDamping":3,"reboundDamping":5,"maxBrake":1500}',
);
check("a point each 100 ms", lap.points.map((point) => point.time).join(), "0,100,200");
const point = lap.points[1];
check(
  "a point",
  [point.x, point.y, point.z, point.speed, point.gear, point.throttle, point.brake, point.clutch].join(),
  "10,-2,0.5,72,2,1,0.5,0.25",
);
checkNear("the way it points: west", point.heading, 90, 0.01);
checkNear("its wheel, in degrees", point.steer, 30, 0.01);
checkNear("its engine", point.rpm, 100, 0.01);
check("its forces", [point.sideG, point.forwardG, point.upG].join(), "-1,0.5,1.5");
check("its way", `${point.lapDistance} ${point.trackDistance}`, "10 50");
check("no wheels unless asked for", point.wheels, undefined);
const every = loadLap("lap", { every: 10, wheels: true });
check("all points", every.points.length, BLOCKS);
const [, second] = every.points[24].wheels;
check("the wheels of each", every.points[24].wheels.length, 4);
check(
  "by the names of onPhysics",
  [
    second.suspension,
    second.load,
    second.sideForce,
    second.driveForce,
    second.rotation,
    second.airTemperature,
    second.slip,
  ].join(),
  "0.05,2500,100,200,30,21,0.2",
);
checkNear("a wheel's steering", second.steer, 10, 0.01);
check(
  "an option there is not",
  refused(() => loadLap("lap", { step: 5 })),
  /"step" is none of every, wheels/,
);
// 50 m/s with a point each ms, as LFS 0.8 writes them, its head telling 10
const fine = Array.from({ length: 250 }, (_, i) => ({ speed: 180, lapDistance: 0.05 * i }));
saveBytes("fine.raf", lapFile({ points: fine }));
check("a point each ms, whatever the head tells", loadLap("fine").points.map((one) => one.time).join(), "0,100,200");
const again = fine.map((point) => ({ ...point, lapDistance: point.lapDistance % 4 }));
saveBytes("again.raf", lapFile({ points: again }));
check("also where the distance begins again", loadLap("again").points.map((one) => one.time).join(), "0,100,200");
saveBytes("cut.raf", raf.slice(0, sizes.head + 3 * sizes.block));
check(
  "a lap cut short",
  refused(() => loadLap("cut")),
  /its end is missing/,
);
saveBytes("bad.raf", binaryFile(1024).text(0, "LFSRAF").u8(8, 2).bytes());
check(
  "a damaged one",
  refused(() => loadLap("bad")),
  /it is damaged/,
);
saveBytes("new.raf", binaryFile(1024).text(0, "LFSRAF").u8(8, 3).bytes());
check(
  "a newer one",
  refused(() => loadLap("new")),
  /newer LFS/,
);

// ================= The shape of a track
const smx = binaryFile(64 + 24 + 3 * 16 + 8 + 24 + 4 + 8)
  .text(0, "LFSSMX")
  .u8(9, 3, 1, 1)
  .text(16, "Blackwood")
  .u8(48, 0x2e, 0x2d, 0x2f)
  .i32(60, 2)
  .i32(64, 65536, 131072, -65536, 98304, 3, 1);
[0, 1, 2].forEach((i) => smx.i32(88 + 16 * i, 65536 * i, 32768, -65536 * i).u32(88 + 16 * i + 12, 0xff102030 + i));
smx.u16(136, 0, 1, 2).i32(144, 0, 0, 0, 0, 0, 0).i32(168, 2, 1, 0);
saveBytes("Blackwood_3DL.smx", smx.bytes());
check(
  "a track's shape",
  json(loadTrackShape("Blackwood_3DL")),
  json({
    trackName: "Blackwood",
    lowDetail: true,
    groundColor: 0x2e2d2f,
    objects: [
      {
        x: 1,
        y: 2,
        z: -1,
        radius: 1.5,
        points: [0, 0.5, 0, 1, 0.5, -1, 2, 0.5, -2],
        colors: [0x102030, 0x102031, 0x102032],
        triangles: [0, 1, 2],
      },
      { x: 0, y: 0, z: 0, radius: 0, points: [], colors: [], triangles: [] },
    ],
    checkpoints: [1, 0],
  }),
);
saveBytes("cut.smx", smx.bytes().slice(0, 120));
check(
  "a shape cut short",
  refused(() => loadTrackShape("cut")),
  /its end is missing/,
);
saveBytes("huge.smx", binaryFile(200).text(0, "LFSSMX").i32(60, 1).i32(64, 0, 0, 0, 0, 2000000000, 2000000000).bytes());
check(
  "a number of points there cannot be",
  refused(() => loadTrackShape("huge")),
  /its end is missing/,
);

// ================= A car, as LFS writes it in the garage
saveBytes(
  "FXR_info.bin",
  carInfoFile({
    ...{ car: "FXR", driver: false, fuel: 0, mass: 1100, frontWeight: 55, wheelbase: 2.5 },
    ...{ centreOfMass: { x: 0.5, y: -0.25, z: 0.375 }, tank: { x: 0, y: -1.5, z: 0.25 } },
    inertia: { pitch: 1000, roll: 500, yaw: 1250 },
    ...{ torque: 500, torqueRpm: 5000, power: 350, powerRpm: 7000, drive: "all", torqueSplit: 25, efficiency: 75 },
    ...{ gears: [3, 2, 1.5, 1.25, 1, 0.75], reverse: -3.5, finalDrive: 3.5 },
    ...{ parallelSteering: 50, brakeStrength: 2000, brakeBalance: 62.5 },
    aero: { rearWing: { x: 0, y: -2, z: 1, downforce: 0.75, drag: 0.125 }, body: { x: 0, y: 0, z: 0, drag: 0.5 } },
    wheels: [
      {},
      {},
      {
        ...{ x: -0.75, y: 1.25, z: -0.125, tyre: 1, pressure: 150, airTemperature: 40, width: 0.25, sidewall: 0.5 },
        ...{ rimRadius: 0.25, rimWidth: 0.25, travel: 0.125, compression: 0.0625, stiffness: 100, bumpDamping: 6 },
        ...{ reboundDamping: 10, antiRoll: 60, tyreStiffness: 200, tyreCompression: 0.03125, unsprungMass: 20 },
        ...{ inertia: 1.5, toe: 0, camber: 0, inclination: 0, caster: 0, scrubRadius: 0.5 },
      },
      { toe: 0.5, camber: -2.5, inclination: 10, caster: 6 },
    ],
  }),
);
const { wheels: carWheels, ...fxr } = loadCarInfo("FXR_info");
const NO_AERO = { x: 0, y: 0, z: 0, downforce: 0, drag: 0 };
check(
  "a car with its setup",
  json(fxr),
  json({
    ...{ car: "FXR", driver: false, fuel: 0, mass: 1100, frontWeight: 55, wheelbase: 2.5 },
    ...{ centreOfMass: { x: 0.5, y: -0.25, z: 0.375 }, tank: { x: 0, y: -1.5, z: 0.25 } },
    inertia: { pitch: 1000, roll: 500, yaw: 1250 },
    ...{ torque: 500, torqueRpm: 5000, power: 350, powerRpm: 7000, drive: "all", torqueSplit: 25, efficiency: 75 },
    ...{ gears: [3, 2, 1.5, 1.25, 1, 0.75], reverse: -3.5, finalDrive: 3.5 },
    ...{ parallelSteering: 50, brakeStrength: 2000, brakeBalance: 62.5 },
    aero: {
      rearWing: { x: 0, y: -2, z: 1, downforce: 0.75, drag: 0.125 },
      ...{ frontWing: NO_AERO, undertray: NO_AERO, body: { ...NO_AERO, drag: 0.5 } },
    },
  }),
);
check(
  "one of its wheels",
  json(carWheels[2]),
  json({
    ...{ x: -0.75, y: 1.25, z: -0.125, tyre: "R2", pressure: 150, airTemperature: 40, radius: 0.375, width: 0.25 },
    ...{ sidewall: 0.5, rimRadius: 0.25, rimWidth: 0.25, travel: 0.125, compression: 0.0625, stiffness: 100 },
    ...{ bumpDamping: 6, reboundDamping: 10, antiRoll: 60, tyreStiffness: 200, tyreCompression: 0.03125 },
    ...{ load: 6250, unsprungMass: 20, inertia: 1.5, toe: 0, camber: 0, inclination: 0, caster: 0, scrubRadius: 0.5 },
  }),
);
const degrees = ({ toe, camber, inclination, caster }) => [toe, camber, inclination, caster].map((a) => a.toFixed(2));
check("another one's angles in degrees", degrees(carWheels[3]).join(), "0.50,-2.50,10.00,6.00");
saveBytes("8C7C7F_info.bin", carInfoFile({ car: "8C7C7F", wheels: [{}, {}] }));
const bike = loadCarInfo("8C7C7F_info");
check("a mod with two wheels", `${bike.car} ${bike.wheels.length}`, "8C7C7F 2");
const xrg = carInfoFile();
saveBytes("cut_info.bin", xrg.slice(0, 700));
check(
  "a car cut short",
  refused(() => loadCarInfo("cut_info")),
  /its end is missing/,
);
saveBytes("new_info.bin", [...xrg.slice(0, 7), 2, ...xrg.slice(8)]);
check(
  "one of a newer LFS",
  refused(() => loadCarInfo("new_info")),
  /newer LFS/,
);
saveBytes("other.bin", binaryFile(896).bytes());
check(
  "another file of that kind",
  refused(() => loadCarInfo("other")),
  /it is no car of LFS/,
);

// ================= Which there are
const names = (kind) =>
  lfsFiles(kind)
    .map((one) => one.file)
    .sort()
    .join();
check("the setups", names("setup"), "FBM_race.set,cut.set,new.set,none.set,old.set");
check("both kinds of replays", names("replay"), "cut.mpr,hotlap.spr,night.mpr,night.spr,older.spr,unknown.spr");
check("the laps", names("lap"), "again.raf,bad.raf,cut.raf,fine.raf,lap.raf,new.raf");
check("the shapes", names("trackShape"), "Blackwood_3DL.smx,cut.smx,huge.smx");
check("the cars", names("carInfo"), "8C7C7F_info.bin,FXR_info.bin,cut_info.bin,new_info.bin,other.bin");
check("no layouts, not LFS's either", json(lfsFiles("layout")), "[]");
saveBytes("own.settings", [1]);
check("none of a longer extension", names("setup").includes("own"), false);
const one = lfsFiles("setup").find((found) => found.name === "FBM_race");
check("its size", one.size, 132);
checkNear("when it was written", one.time, Date.now(), 60000);
wait(50);
saveBytes("last.set", fbmFile(2));
check("the newest first", lfsFiles("setup")[0].file, "last.set");
check(
  "a name in another alphabet",
  (saveBytes("Ελλάδα.set", fbmFile(2)), loadSetup("Ελλάδα")?.abs === false && lfsFiles("setup")[0].name),
  "Ελλάδα",
);
check(
  "a kind there is not",
  refused(() => lfsFiles("cars")),
  /"cars" is none of layout, setup, replay, lap, trackShape, carInfo/,
);
check(
  "no bytes",
  refused(() => saveBytes("x.set", [256])),
  /byte 0 is 256, not 0 to 255/,
);

// ================= The project's own script reads them too, a layout as well
placeObject("cone", 1, 2);
saveLayout("course");
check("a layout with its extension", loadLayout("course.lyt")?.length, 1);
typeLine("/i files");
checkSaid("the script itself", "FBM_race 600 Nm, hotlap XF GTI, 3 points");
