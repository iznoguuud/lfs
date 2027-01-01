// The test of who the players are for a script (driverKey, playerKey, onPlayerKnown), of texts by language (setTexts), of
// units (/i run units), and of the events the runner makes of LFS's others: onGap, onBestLap, onBestSplit, onIdle, onSpin.
// Run it: LfsUIRunnerCon.exe players.test.js

fastClock();

let from = 0;
// The script's lines of these names since the last time
function told(...names) {
  const lines = runLog();
  const found = lines.slice(from).filter((line) => names.some((name) => line.startsWith(`${name} [`)));
  from = lines.length;
  return found.join(" ");
}
function start(lfs) {
  startLfs(lfs);
  from = 0;
}

// ================= Who they are, on a server
start({ host: true });
connectionJoin(0, "", "Host");
connectionJoin(4, "Bob", "^1Bob", { remote: true });
check("a player's key, at the start and as known", told("session", "known"), 'session [0,"?Host"] known [0,"?Host","?Host"] session [4,"bob"] known [4,"bob","?Bob"]');
playerJoin(2, 4, "^1Bob");
playerJoin(3, 4, "AI 1", { ai: true });
check("a driver's, and an AI driver's", told("join"), 'join [2,"bob"] join [3,"?AI 1"]');
check("of nobody", `${driverKey(9)}|${playerKey(9)}|${playerKey(-1)}`, "||");
playerRename(4, "Bobby");
check("another name: the same key, told again", told("known", "rename"), 'known [4,"bob","?Bobby"] rename [4,"Bobby","bob"]');
reload();
check("told again to a script loaded anew", told("known"), 'known [0,"?Host","?Host"] known [4,"bob","?Bobby"]');
connectionLeave(4);
connectionJoin(4, "eve", "Eve", { remote: true });
check("another player of the same ucid", told("known"), 'known [4,"eve","?Eve"]');

// ================= On one's own computer: the names come after the session, the user is remembered
start();
connectionJoin(0, "", "Solo");
check("single player, never online", told("session", "known"), 'session [0,""] known [0,"?Solo","?Solo"]');
start();
connectionJoin(3, "MyUser", "Solo");
connectionJoin(1, "", "Other", { remote: true });
check("a guest on a server", told("known"), 'known [0,"myuser","?Solo"]');
playerJoin(1, 3, "Solo");
playerJoin(2, 1, "Other");
playerJoin(5, 3, "Solo", { ai: true });
check("one's own car, another computer's, an AI driver of one's name", told("join"), 'join [1,"myuser"] join [2,"?Other"] join [5,"?Solo"]');
start();
connectionJoin(0, "", "Solo again");
check("single player afterwards: the same one", told("known"), 'known [0,"myuser","?Solo again"]');
check("with the user name", userName(0), "MyUser");
playerRename(0, "Solo now");
check("another name", `${told("known")} ${userName(0)}`, 'known [0,"myuser","?Solo now"] MyUser');
start({ host: true });
connectionJoin(0, "", "Host");
connectionJoin(2, "ann", "Ann", { remote: true });
check("not the host of a server", `${playerKey(0)} ${userName(0)}`, "?Host ");
start({ host: true });
playerJoin(1, 0, "Solo");
check("host mode in single player", playerKey(0) === "" || playerKey(0) === "myuser");

// ================= Texts
start({ host: true });
connectionJoin(0, "", "Host");
connectionJoin(2, "ann", "Ann", { remote: true, language: "de" });
connectionJoin(3, "bob", "Bob", { remote: true, language: "fr" });
for (const ucid of [2, 3]) typeLine("/i main", ucid);
check("a screen in each one's language", [2, 3].map((ucid) => `${button(1, ucid)} ${button(3, ucid)}`).join(" | "), "Spieler Zu | Players Close");
check("a text with a list and one in it", textFor(2, "won", { name: "Bob", what: [["race", { laps: ["laps", { count: 3 }] }], "a cup"] }), "Bob gewann ein Rennen, 3 Runden, a cup");
check("a function's", `${textIn("en", "laps", { count: 1 })}, ${textIn("en", "laps", { count: 2 })}`, "1 lap, 2 laps");
check("a language there is not", textIn("xx", "close"), "Close");
check("no text of the table", textFor(2, "nothing"), "nothing");
check("a place nothing is given for stays", textFor(3, "won", { name: "Bob" }), "Bob won {what}");
check("nothing is wrong with them", textProblems(), "");
connectionJoin(5, "cem", "Cem", { remote: true });
typeLine("/i main", 5);
check("before the language comes", button(1, 5), "Players");
packet("NCI", [0, 0, 0, 5, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
check("it comes: the open screen follows", button(1, 5), "Spieler");
// ---- Texts given to sendMessage, setValue and setGlobal as [name, given]
start({ host: true });
connectionJoin(0, "", "Host");
connectionJoin(2, "ann", 'A"n\\n ^LE\u03a9 {x}|', { remote: true, language: "de" });
connectionJoin(3, "bob", "Bob", { remote: true, language: "el" });
for (const ucid of [2, 3]) typeLine("/i main", ucid);
typeLine("/i news 3", 2);
const nameNow = plain(playerName(2));
check("a global value, to each in their language", [2, 3].map((ucid) => plain(button(4, ucid))).join(), `${nameNow} gewann 3 Runden!,${nameNow} won 3 laps!`);
typeLine("/i news 1", 3);
check("... as it changes", [2, 3].map((ucid) => plain(button(4, ucid))).join(), "Bob gewann 1 Runden!,Bob won 1 lap!");
connectionJoin(5, "cem", "Cem", { remote: true, language: "de" });
typeLine("/i main", 5);
check("... for who comes later too", plain(button(4, 5)), "Bob gewann 1 Runden!");
packet("NCI", [0, 0, 0, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
check("... and as LFS tells another language", plain(button(4, 5)), "Bob won 1 lap!");
typeLine("/i own", 2);
check("one player's value; a text that is the same in all languages", [2, 3].map((ucid) => plain(button(4, ucid))).join(), "2 Runden, 2 Runden!,Bob won 1 lap!");
typeLine("/i read", 2);
check("read back as it is shown", told("read"), "read [2 Runden, 2 Runden|Bob won 1 lap]");
check("... by a test too", `${getValue(2, "news")}|${getGlobal("news")}`, "2 Runden, 2 Runden|Bob won 1 lap");
messages({ clear: true });
typeLine("/i said 4", 3);
check("a message to all, to each in their language", plain(messages({ clear: true })).join(" | "), "0: Players: 4 laps | 2: Players: 4 Runden | 3: Players: 4 laps | 5: Players: 4 laps");
typeLine("/i list", 3);
check("a list that is no text", messages({ clear: true }).join(), /none of the texts/);
typeLine("/i again", 2);
typeLine("/i own", 3);
check("other texts set later are those shown", [2, 3].map((ucid) => `${button(1, ucid)} ${button(3, ucid)}`).join(" | "), "New title Off | New title Off");
reload();
typeLine("/i main", 2);
check("they stay with a script loaded anew", plain(button(4, 2)), "2 Runden, 2 Runden!");
start();
joinMe();
messages({ clear: true });
typeLine("/i said 1");
check("single player", plain(messages({ clear: true })).join(), "Players: 1 lap");
settings({ LANGUAGE: "de" });
start();
joinMe();
typeLine("/i main");
check("the language set, where LFS tells none", button(1), "Spieler");
settings({});

// ================= Units
start({ host: true });
connectionJoin(0, "", "Host");
connectionJoin(2, "Ann", "Ann", { remote: true });
connectionJoin(3, "bob", "Bob", { remote: true });
check("km/h at first", `${speedText(2, 99.6)}, ${speedText(2, 99.6, false)}`, "100 km/h, 100");
messages({ clear: true });
for (const ucid of [2, 3]) typeLine("/i main", ucid);
typeLine("/i run units mph", 2);
check("one's own choice, no admin needed", messages({ clear: true }), "2: Your speeds are in mph");
check("{units} of a screen follows at once, for them alone", [2, 3].map((ucid) => button(5, ucid)).join(), "100 mph,100 km/h");
check("for them alone", [2, 3, 255, -1].map((ucid) => speedText(ucid, 100)).join(), "62 mph,100 km/h,100 km/h,100 km/h");
typeLine("/i run units", 3);
typeLine("/i run units knots", 3);
typeLine("/i run units mph", 0);
check("asked, wrong, a player without a user name", messages({ clear: true }).join(" | "), "3: Your speeds are in km/h | 3: Speeds can be in km/h or mph | 0: Your speeds are in mph");
start({ host: true });
connectionJoin(0, "", "Host");
connectionJoin(7, "ann", "Another name", { remote: true });
check("kept for the user, whatever the player name", speedText(7, 100), "62 mph");
typeLine("/i run units km/h", 7);
check("and back", speedText(7, 100), "100 km/h");

// ================= The time between two cars
start();
joinMe();
for (const plid of [2, 3]) playerJoin(plid, 0, `AI ${plid}`, { ai: true });
split(1, 1, 20000, { totalTime: 20000 });
split(2, 1, 20500, { totalTime: 20500 });
check("none without a race", told("gap"), "");
raceStart("race", 5);
split(1, 1, 20000, { totalTime: 20000 });
split(3, 1, 21200, { totalTime: 21200 });
split(2, 1, 22000, { totalTime: 22000 });
check("each with the one before", told("gap"), "gap [1,3,1200,0,1] gap [3,2,800,0,1]");
lap(3, 60000, { totalTime: 60000, lapsDone: 1 });
lap(1, 60100, { totalTime: 60100, lapsDone: 1 });
split(3, 1, 20000, { totalTime: 80000 });
split(2, 2, 60000, { totalTime: 81000 });
split(1, 1, 20000, { totalTime: 79990 });
check("in the same lap alone; two at the same moment", told("gap"), "gap [3,1,100,1,0] gap [1,3,10,1,1]");
playerJoin(4, 0, "AI 4", { ai: true });
split(4, 1, 20000, { totalTime: 82000 });
check("not for one whose laps are not known", told("gap"), "");
raceEnd();
lap(1, 60000, { totalTime: 160000, lapsDone: 2 });
lap(3, 60000, { totalTime: 160000, lapsDone: 2 });
check("nor after the race", told("gap"), "");

// ================= Bests
start({ host: true });
connectionJoin(0, "", "Host");
connectionJoin(2, "ann", "Ann", { remote: true });
connectionJoin(3, "bob", "Bob", { remote: true });
playerJoin(2, 2, "Ann", "XFG");
playerJoin(3, 3, "Bob", "XFG");
const drive = (plid, time, first, lapsDone) => {
  split(plid, 1, first);
  lap(plid, time, { lapsDone });
};
drive(2, 70000, 20000, 1);
check("not the lap out of the garage", told("bestLap", "bestSplit"), "");
drive(2, 65000, 21000, 2);
check("the first clean one", told("bestLap", "bestSplit"), "bestSplit [2,1,21000,null,true] bestLap [2,65000,null,true]");
drive(3, 70000, 20000, 1);
drive(3, 66000, 20500, 2);
check("another driver's: a better split, no better lap", told("bestLap", "bestSplit"), "bestSplit [3,1,20500,null,true] bestLap [3,66000,null,false]");
drive(2, 65000, 21500, 3);
check("the same time is none", told("bestLap", "bestSplit"), "");
split(2, 1, 20900);
hotlapViolation(2, "wall");
lap(2, 60000, { lapsDone: 4 });
check("a violation: the split before it counts, the lap does not", told("bestLap", "bestSplit"), "bestSplit [2,1,20900,21000,false]");
carReset(2);
drive(2, 60000, 19000, 5);
pit(2);
drive(2, 60000, 19000, 6);
check("nor after a reset or a pit stop", told("bestLap", "bestSplit"), "");
drive(2, 64000, 21000, 7);
check("better than one's own, and than all", told("bestLap", "bestSplit"), "bestLap [2,64000,65000,true]");
playerRename(2, "Anna");
playerLeave(2);
playerJoin(8, 2, "Anna", "XFG");
drive(8, 70000, 30000, 1);
drive(8, 64500, 30000, 2);
check("another name and car number: the bests stay", told("bestLap", "bestSplit"), "");
playerJoin(8, 2, "Anna", "XRG");
drive(8, 70000, 30000, 1);
drive(8, 69000, 30000, 2);
check("another car has its own", told("bestLap", "bestSplit"), "bestSplit [8,1,30000,null,true] bestLap [8,69000,null,true]");
setTrack("SO1");
drive(3, 99000, 40000, 5);
check("another track begins anew", told("bestLap", "bestSplit"), "bestSplit [3,1,40000,null,true] bestLap [3,99000,null,true]");

// ================= Standing
start();
joinMe();
playerJoin(2, 0, "AI 1", { ai: true });
const stand = (seconds, ...speeds) => {
  for (let s = 0; s < seconds * 2; s++) {
    carUpdate(...speeds.map((speed, i) => ({ plid: i + 1, speed })));
    wait(500);
  }
};
raceStart("race", 5);
stand(20, 0, 0);
check("not on the grid", told("idle"), "");
stand(1, 0, 60);
stand(7, 0, 60);
check("once one has started, every second from the fifth on", told("idle"), "idle [1,5] idle [1,6] idle [1,7]");
stand(1, 5, 60);
check("crawling is neither", told("idle"), "");
stand(1, 30, 60);
check("0 as it drives", told("idle"), "idle [1,0]");
stand(3, 0, 60);
stand(1, 30, 60);
check("a short stop is none", told("idle"), "");
pitLane(1, "enter");
stand(8, 0, 60);
pit(1);
stand(8, 0, 60);
pitEnd(1, 8000);
pitLane(1, "exit");
check("not in the pits", told("idle"), "");
raceStart("practice");
stand(8, 0, 60);
check("nor before one has left them", told("idle"), "");

// ================= Spun
start();
joinMe();
const point = (angle, speed) => carUpdate({ plid: 1, speed, direction: 0, heading: angle });
for (const angle of [0, 60, 109]) point(angle, 80);
check("a drift is no spin", told("spin"), "");
point(-120, 80);
point(-170, 60);
point(170, 50);
check("told once, with its side", told("spin"), "spin [1,-120,80]");
point(60, 40);
point(150, 40);
check("not again before it is caught", told("spin"), "");
point(20, 40);
point(150, 40);
check("then again", told("spin"), "spin [1,150,40]");
point(0, 40);
point(180, 20);
check("not at walking pace", told("spin"), "");