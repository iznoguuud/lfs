// recording.js: plays a recording exported by recorder.lfsproj into the project of a test, as LFS sent it:
//     include("recording.js");
//     startLfs();
//     playRecording(readRecording(loadData, 1), 4);
// recorder.replay.js does it for any project.

const RECORDING_FORMAT = 1; // the recorder's FORMAT

// A recording: { session, items: [{ t (ms), type, data } ...] }, read from its index and its parts; load gives the text
// of rec_<number> and rec_<number>_<part>
function readRecording(load, number) {
  const read = (name) => {
    const text = load(name);
    if (!text) throw new Error(`There is no ${name}.json`);
    return JSON.parse(text);
  };
  const { format, parts, session } = read(`rec_${number}`);
  if (format !== RECORDING_FORMAT) {
    throw new Error(`Recording ${number} has format ${format}, not ${RECORDING_FORMAT}`);
  }
  const items = [];
  for (let part = 1; part <= parts; part++) items.push(...read(`rec_${number}_${part}`).items.filter(Boolean));
  return { session, items };
}

// How an item of each type happens again
const PLAY = {
  positions: (cars) =>
    carUpdate(
      ...cars.map(([plid, x, y, speed, heading, direction, lap, position]) => {
        return { plid, x, y, speed, heading, direction, lap, position };
      }),
    ),
  start(d) {
    setTrack(d.track);
    raceStart(d.kind, d.laps, d.minutes);
  },
  end: () => raceEnd(),
  // Every other computer's cars come from one remote connection: a script is told -1 for all of them
  join: (d) => playerJoin(d.plid, d.mine ? 0 : 1, d.name, d.car, !!d.inRace),
  leave: (d) => playerLeave(d.plid),
  lap: (d) => lap(d.plid, d.ms, d.total, d.laps, d.fuel),
  split: (d) => split(d.plid, d.split, d.ms, d.total, d.fuel),
  pit: (d) => pit(d.plid, d.laps, d.stops, d.fuel, d.tyres),
  pitEnd: (d) => pitEnd(d.plid, d.ms),
  pitLane: (d) => pitLane(d.plid, d.what),
  penalty: (d) => penalty(d.plid, d.old, d.now, d.reason),
  contact: (d) => contact(d.plid, d.other, d.closing, d.approach, d.otherApproach),
  hit: (d) => objectHit(d.plid, d.speed, d.x, d.y),
  violation: (d) => hotlapViolation(d.plid, d.kind, d.speed, d.x, d.y),
  reset: (d) => carReset(d.plid),
  finish: (d) => finish(d.plid, d.ms, d.best, d.laps, d.stops),
  // Its time holds the penalty already
  result: (d) => result(d.plid, d.name, d.car, d.position, d.ms, d.best, d.laps, d.penalty, d.disqualified),
};

// Plays a recording into the project running (after startLfs), in its own time or so many times faster
function playRecording({ items }, speed = 1) {
  const player = items.find((item) => item.type === "start")?.data.player;
  connectionJoin(0, "replay", player || "Me");
  connectionJoin(1, "others", "Others", { remote: true });
  const start = Date.now();
  for (const { t, type, data } of items) {
    if (!PLAY[type]) throw new Error(`Recorded item of an unknown type: ${type}`);
    wait(Math.max(0, start + t / speed - Date.now()));
    PLAY[type](data);
  }
}
