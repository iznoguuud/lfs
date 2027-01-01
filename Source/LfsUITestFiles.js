// Files as LFS writes them, for the tests of projects that read LFS's own: functions of every test, run by
// LfsUIProjectTester.pas ahead of it, linked into the programs by LfsUITestFiles.rc.
//     saveBytes("night.mpr", replayFile({ track: "BL1", results: [{ name: "Ann" }, { name: "Bob" }] }));
//     saveBytes("XFG_mine.set", setupFile(text)); // the text of onSetup
//     saveBytes("fast.raf", lapFile({ track: "BL1", points: [{ speed: 100, trackDistance: 0 }] }));
//     saveBytes("XRG_info.bin", carInfoFile({ car: "XRG", mass: 1150 }));
//     saveBytes("other.smx", binaryFile(200).text(0, "LFSSMX").i32(60, 1).bytes());
// Fields have the names loadReplay, loadLap and loadCarInfo give them; those left out have a value of their own.

(() => {
  // A file of so many bytes, its values put at their offsets: u8(at, ...values), i32, f32 ... and text(at, text)
  function binaryFile(size) {
    const view = new DataView(new ArrayBuffer(size));
    const file = {
      bytes: () => Array.from(new Uint8Array(view.buffer)),
      text(at, text) {
        for (let i = 0; i < text.length; i++) view.setUint8(at + i, text.charCodeAt(i));
        return file;
      },
    };
    const kinds = { u8: "Uint8", i8: "Int8", u16: "Uint16", i16: "Int16", i32: "Int32", u32: "Uint32", f32: "Float32" };
    for (const [name, kind] of Object.entries(kinds)) {
      const each = Number(name.slice(1)) / 8;
      file[name] = (at, ...values) => {
        values.forEach((value, i) => view[`set${kind}`](at + i * each, value, true));
        return file;
      };
    }
    return file;
  }

  // ---- Setups
  // The file has the seventh gear and the final drive before the first six gears, the text of onSetup behind them
  function setupFile(setup, version = 2) {
    const inFile = setup.replace(/^(.{40})(.{24})(.{8})/, "$1$3$2");
    const values = inFile.match(/../g).map((digits) => parseInt(digits, 16));
    return [...binaryFile(12).text(0, "SRSETT").u8(7, 251, version).bytes(), ...values];
  }

  // ---- Replays
  // One of a server when it has results, else one of single player. laps is LFS's byte: 1 to 99, 191 and up for hours
  function replayFile(race) {
    return race.results ? serverReplay(race) : singleReplay(race);
  }

  function serverReplay({ results, ...race }) {
    const file = binaryFile(80 + 80 * results.length)
      .text(0, "LFSMPR")
      .u8(9, Number(race.joinedLate ?? false))
      .u8(20, race.laps ?? 5, 0, race.wind ?? 0, race.cars ?? results.length)
      .text(24, race.lfsVersion ?? "0.8D")
      .text(32, race.track ?? "BL1")
      .i32(36, Math.floor((race.started ?? 0) / 1000))
      .text(40, race.trackName ?? "Blackwood")
      .u8(72, 1, 0, race.weather ?? 0, results.length);
    results.forEach((result, i) => {
      const at = 80 + 80 * i;
      file
        .text(at, result.name)
        .text(at + 24, result.plate ?? "")
        .text(at + 32, result.car ?? "XFG")
        .text(at + 36, result.user ?? result.name.toLowerCase())
        .u16(at + 60, result.lapsDone ?? race.laps ?? 5, result.flags ?? 0)
        .u8(at + 64, result.disqualified ? 4 : 2, result.stops ?? 0)
        .u16(at + 66, result.penaltySeconds ?? 0)
        .i32(at + 68, result.raceTime ?? 300000 + 1000 * i, result.bestLap ?? 60000)
        .u8(at + 77, result.start ?? i + 1, result.addedMass ?? 0, result.restriction ?? 0);
    });
    return file.bytes();
  }

  function singleReplay(race) {
    const splits = race.splits ?? [];
    const file = binaryFile(192)
      .text(0, "LFSSPR")
      .u8(11, race.minutes ?? 0, race.laps ?? 0, 0, race.wind ?? 0, Number(race.hotlap ?? false))
      .text(16, race.lfsVersion ?? "0.8D")
      .text(24, race.track ?? "BL1")
      .text(32, race.trackName ?? "Blackwood")
      .text(64, race.user ?? "me")
      .text(96, race.car ?? "XF GTI")
      .u8(128, 1, 0, race.weather ?? 0, race.cars ?? 1)
      .u16(132, race.flags ?? 0)
      .u8(134, race.bestLapNumber ?? 0, splits.length)
      .i32(156, race.length ?? 0)
      .text(160, race.name ?? "Me");
    // Each split: ms, hundredths, seconds, minutes
    splits.forEach((ms, i) => {
      const part = (of, most = Infinity) => Math.floor(ms / of) % most;
      file.u8(136 + 4 * i, part(1, 10), part(10, 100), part(1000, 60), part(60000));
    });
    return file.bytes();
  }

  // ---- Laps
  // sizes: { head, block, wheel, wheelsAt } where LFS has made them larger
  function lapFile({ points, ...lap }) {
    const { head = 1024, block = 192, wheel = 32, wheelsAt = 64 } = lap.sizes ?? {};
    const splits = lap.splits ?? [];
    const gears = lap.gears ?? [];
    const file = binaryFile(head + block * points.length)
      .text(0, "LFSRAF")
      .u8(8, 2, lap.interval ?? 10)
      .u16(12, head, block, wheel, wheelsAt)
      .i32(20, points.length)
      .text(24, lap.track ?? "BL1")
      .f32(28, lap.trackLength ?? 3300)
      .text(32, lap.name ?? "Me")
      .text(64, lap.car ?? "XF GTI")
      .text(96, lap.trackName ?? "Blackwood")
      .text(128, lap.config ?? "")
      .text(144, lap.weather ?? "")
      .text(160, lap.lfsVersion ?? "0.8D")
      .u8(168, lap.flags ?? 0, 4, lap.legal === false ? 2 : 1, splits.length)
      .i32(172, ...splits)
      .f32(188, lap.mass ?? 1000, lap.sprungMass ?? 900)
      .f32(196, (lap.rearAntiRoll ?? 0) * 1000, (lap.frontAntiRoll ?? 0) * 1000)
      .f32(204, lap.finalDrive ?? 4)
      .u8(208, gears.length)
      .f32(212, ...gears);
    (lap.wheels ?? []).forEach((info, i) => {
      const at = 512 + 128 * i;
      file
        .f32(at, info.x, info.y, info.z, info.radius, info.width, info.travel)
        .u8(at + 29, info.tyre)
        .f32(at + 32, info.stiffness * 1000, info.bumpDamping * 1000, info.reboundDamping * 1000, info.maxBrake);
    });
    points.forEach((point, i) => putPoint(file, head + block * i, point, wheel, wheelsAt));
    return file.bytes();
  }

  const radians = (degrees = 0) => (degrees * Math.PI) / 180;

  function putPoint(file, at, point, wheel, wheelsAt) {
    const of = (field) => point[field] ?? 0;
    const metres = (field) => Math.round(of(field) * 65536);
    const way = radians(point.heading);
    file
      .f32(at, of("throttle"), of("brake"), radians(point.steer), of("clutch"), of("handbrake"))
      .u8(at + 20, (point.gear ?? 1) + 1)
      .i8(at + 21, of("sideG") * 20, of("forwardG") * 20, of("upG") * 20)
      .f32(at + 24, of("speed") / 3.6, of("lapDistance"))
      .i32(at + 32, metres("x"), metres("y"), metres("z"))
      .f32(at + 44, (of("rpm") * Math.PI) / 30, of("trackDistance"))
      .i16(at + 58, Math.round(-Math.sin(way) * 32767), Math.round(Math.cos(way) * 32767));
    (point.wheels ?? []).forEach((w, i) => {
      const place = at + wheelsAt + wheel * i;
      file
        .f32(place, w.suspension, radians(w.steer), w.sideForce, w.driveForce, w.load, w.rotation, radians(w.lean))
        .u8(place + 28, w.airTemperature, Math.round(w.slip * 255));
    });
  }

  // ---- Cars
  // A field left out, of the car or of a wheel, is that of LFS's XR GT with its road setup, its driver and half a tank
  const XRG = {
    car: "XRG",
    driver: true,
    fuel: 32.5,
    mass: 1245.1,
    frontWeight: 50.5,
    wheelbase: 2.453,
    centreOfMass: { x: 0, y: -0.087, z: 0.358 },
    tank: { x: 0, y: -1.491, z: 0.281 },
    inertia: { pitch: 2012, roll: 517, yaw: 2282 },
    ...{ torque: 186.8, torqueRpm: 4512, power: 104.47, powerRpm: 5988 },
    ...{ drive: "rear", torqueSplit: 0, efficiency: 85 },
    gears: [3.369, 2.035, 1.36, 1, 0.856],
    ...{ reverse: -3.578, finalDrive: 4.25 },
    ...{ parallelSteering: 50, brakeStrength: 1050, brakeBalance: 72 },
    aero: { body: { x: 0, y: -0.059, z: 0.359, downforce: 0, drag: 0.4 } },
  };
  const XRG_REAR = {
    ...{ x: 0.78, y: -1.327, z: -0.108, tyre: 5, pressure: 220, airTemperature: 20 },
    ...{ width: 0.205, sidewall: 0.55, rimRadius: 0.2032, rimWidth: 0.1778, travel: 0.16, compression: 0.0932 },
    ...{ stiffness: 30.9, bumpDamping: 2.2, reboundDamping: 4.1, antiRoll: 7, tyreStiffness: 242.1 },
    ...{ tyreCompression: 0.01248, unsprungMass: 15.55, inertia: 0.776, toe: 0, camber: -1.05, inclination: 11.9 },
    ...{ caster: 0.29, scrubRadius: 0.037 },
  };
  const XRG_FRONT = {
    ...XRG_REAR,
    ...{ y: 1.112, z: -0.144, pressure: 240, width: 0.185, sidewall: 0.6, rimWidth: 0.1524, travel: 0.175 },
    ...{ compression: 0.1109, stiffness: 26.3, bumpDamping: 1.9, reboundDamping: 3.8, antiRoll: 21.9 },
    ...{ tyreStiffness: 251.1, tyreCompression: 0.01227, unsprungMass: 14.66, inertia: 0.724, camber: -0.92 },
    ...{ inclination: 12.9, caster: 5.96, scrubRadius: 0.008 },
  };
  const XRG_WHEELS = [{ ...XRG_REAR, x: -XRG_REAR.x }, XRG_REAR, { ...XRG_FRONT, x: -XRG_FRONT.x }, XRG_FRONT];

  // wheels: in LFS's order, rear left, rear right, front left, front right; as many as given
  function carInfoFile({ wheels = [{}, {}, {}, {}], ...fields } = {}) {
    const car = { ...XRG, ...fields };
    const place = ({ x, y, z }) => [x, y, z];
    const file = binaryFile(384 + 128 * wheels.length)
      .text(0, "LFS_CI")
      .u8(7, 1)
      .u8(12, Number(car.driver))
      .f32(16, 1, 0, 0, 0, 1, 0, 0, 0, 1)
      .f32(76, ...place(car.centreOfMass), ...place(car.tank))
      .f32(208, car.inertia.pitch, 0, 0, 0, car.inertia.roll, 0, 0, 0, car.inertia.yaw)
      .f32(256, car.torque, car.torqueRpm, car.power * 1000, car.powerRpm)
      .f32(272, car.fuel, car.mass, car.wheelbase, car.frontWeight / 100)
      .u8(288, car.gears.length, ["", "rear", "front", "all"].indexOf(car.drive))
      .f32(292, car.torqueSplit / 100, car.efficiency / 100, 0, car.reverse, ...car.gears)
      .f32(336, car.finalDrive)
      .f32(352, car.parallelSteering / 100, car.brakeStrength, car.brakeBalance / 100);
    // A mod by its SkinID: three bytes, the last one first
    if (/^[0-9A-F]{6}$/.test(car.car)) file.u32(8, parseInt(car.car, 16));
    else file.text(8, car.car);
    ["rearWing", "frontWing", "undertray", "body"].forEach((name, i) => {
      const { x = 0, y = 0, z = 0, downforce = 0, drag = 0 } = car.aero[name] ?? {};
      file.f32(128 + 20 * i, x, y, z, -downforce, drag);
    });
    wheels.forEach((given, i) => {
      const w = { ...(XRG_WHEELS[i] ?? XRG_FRONT), ...given };
      const at = 384 + 128 * i;
      file
        .u8(at, w.tyre)
        .f32(at + 4, w.pressure * 1000, w.airTemperature, radians(w.toe), w.x, w.y, w.z)
        .f32(at + 28, w.unsprungMass, w.width, w.sidewall, w.rimRadius, w.rimWidth)
        .f32(at + 48, ...[w.stiffness, w.bumpDamping, w.reboundDamping, w.antiRoll].map((value) => value * 1000))
        .f32(at + 64, radians(w.camber), radians(w.inclination), radians(w.caster), w.scrubRadius, w.inertia)
        .f32(at + 84, w.compression, w.travel, 0, w.tyreStiffness * 1000, w.tyreCompression);
    });
    return file.bytes();
  }

  Object.assign(globalThis, { binaryFile, setupFile, replayFile, lapFile, carInfoFile });
})();
