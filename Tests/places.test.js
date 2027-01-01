// Tests of places (watchPlace, removePlace, onPlace), on places.lfsproj. Run it: LfsUIRunnerCon.exe places.test.js

fastClock();

let heard = 0;
// What was told since the last call, without the word place
function told() {
  const lines = runLog().filter((line) => line.startsWith("place "));
  const news = lines.slice(heard).map((line) => line.slice(6));
  heard = lines.length;
  return news.join(", ");
}
const at = (x, y, speed = 100, plid = 1) => {
  carUpdate({ plid, x, y, speed });
  wait(100);
};
const refused = (run) => {
  try {
    run();
    return "";
  } catch (error) {
    return error.message;
  }
};
function start() {
  startLfs("BL1");
  heard = 0;
  joinMe();
}

// ================= A circle
start();
at(0, -30);
check("before it", told(), "");
at(0, -19);
check("in it, made by the script's main code", told(), "1 start true 100");
at(0, 10, 80);
check("told once", told(), "");
at(0, 21, 70);
check("behind it", told(), "1 start false 70");
at(0, -21, 700);
check("so fast that no update has it inside", told(), "1 start true 700, 1 start false 700");
at(500, 0);
at(-500, 0);
check("put to the other side: not driven through", told(), "");
at(30, 0);
carReset(1);
at(-30, 0, 700);
check("nor after a reset", told(), "");
at(0, 0);
at(-25, 0);
check("in and out again", told(), "1 start true 100, 1 start false 100");
playerJoin(2, 0, "AI 1", { ai: true });
at(0, 0, 50, 2);
at(10, 0, 50, 1);
check("each car for itself", told(), "2 start true 50, 1 start true 50");
playerLeave(2);
check("one that leaves is out without a word", told(), "2 has left");
playerJoin(2, 0, "AI 1", { ai: true });
at(0, 0, 50, 2);
check("and in anew", told(), "2 start true 50");

// ================= Other places
start();
watchPlace("street", { points: [{ x: 100, y: 0 }, { x: 200, y: 0 }, { x: 200, y: 100 }], radius: 5 });
at(150, 4);
at(199, 60);
check("near a line, on another part of it still", told(), "1 street true 100");
at(150, 60);
check("not between them", told(), "1 street false 100");
at(150, 20, 700);
at(150, -20, 700);
check("across it at once", told(), "1 street true 700, 1 street false 700");
watchPlace("ten", { x: 0, y: 200 });
at(11, 200);
at(9, 200);
check("10 m without a radius", told(), "1 ten true 100");
watchPlace("ten", { x: 500, y: 0 });
at(9, 201);
check("made again elsewhere: the old one is gone", told(), "");
watchPlace("here", { x: 9, y: 201 });
at(9, 201, 0);
check("a car that stands there already", told(), "1 here true 0");
removePlace("here");
at(100, 200);
removePlace("nobody");
check("taken away: nothing more", told(), "");
watchPlace("once", { x: 100, y: 200 });
at(100, 200);
at(100, 230);
check("taken away by the event itself", told(), "1 once true 100");

// ================= A part of the lap
const along = (metres) => {
  const { x, y } = ovalPlace(metres, 2);
  at(x, y);
};
start();
removePlace();
watchPlace("first", { from: 50, to: 100 });
watchPlace("line", { from: ovalSize().length - 20, to: 20 });
for (const metres of [30, 60, 90, 110, 300, ovalSize().length - 10, 10, 30]) along(metres);
check("by the metres of the lap, over the line too", told(), "1 first true 100, 1 first false 100, 1 line true 100, 1 line false 100");

// ================= The track
start();
setTrack("SO1");
check("told of the track", runLog().filter((line) => line.startsWith("track")).join(), "track BL1,track SO1");
at(0, 0);
check("another track: its places alone", told(), "");
at(100, 0);
check("those made as it came", told(), "1 south true 100");
reload();
at(100, 0);
check("the script loaded again makes them again", told(), "1 south true 100");

// ================= Refused
check("no name", refused(() => watchPlace("", { x: 0, y: 0 })), /needs a name/);
check("nothing of a place", refused(() => watchPlace("a", { radius: 5 })), /takes \{ x, y, radius \}/);
check("no points", refused(() => watchPlace("a", { points: [] })), /takes \{ x, y, radius \}/);
check("points without y", refused(() => watchPlace("a", { points: [{ x: 1 }] })), /takes \{ x, y, radius \}/);
check("another word", refused(() => watchPlace("a", { x: 1, y: 1, r: 5 })), /"r" is none of x, y, radius/);
check("too many", refused(() => { for (let i = 0; i < 501; i++) watchPlace(`p${i}`, { x: i, y: 0 }); }), /there are 500 places already/);
