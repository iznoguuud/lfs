// The test of host mode (host.lfsproj): every player of the server has a screen, values and commands of their own, and
// a script knows their user names. Then the same project without it, and in an LFS that is only a guest.
// Run it: LfsUIRunnerCon.exe host.test.js

function join() {
  connectionJoin(0, "me", "Me");
  connectionJoin(5, "bob", "Bob", { remote: true });
  playerJoin(1, 0, "Me");
  playerJoin(2, 5, "Bob");
  carUpdate({ plid: 1 }, { plid: 2 });
}

// ================= Host mode: every player is reached
startLfs({ host: true });
check("LFS is asked for nothing it has only on a server", messages().length, 0);
sendMessage(0, "alone");
check("a message while there is no server, as in single player", messages(), "alone");
join();
sendMessage(0, "hosting");
check("and once there is one", messages(), "0: hosting");
check("told to be the host", runLog(), "Host of LFS Emulator: every player's screen is reached");
check("a script can ask for it", isHost(), true);
check("my screen", button(200, 0), "Me (me): racing -");
check("the other player's own", button(200, 5), "Bob (bob): racing -");
check("a driver of another computer has a ucid and a user name", runLog(), "JOIN 2 ucid=5 user=bob");

// ---- A menu, a click and a text on one screen only
typeLine("/i main", 5);
check("a command opens the menu of who typed it", button(1, 5), "Press");
check("and no other's", button(1, 0), null);
messages({ clear: true });
click(1, { ucid: 5 });
check("a click is theirs", button(200, 5), "Bob (bob): racing pressed");
check("nobody else's", button(200, 0), "Me (me): racing -");
check("a message to one player", messages().join(" / "), "5: You pressed");
typeIn(2, "typed", 5);
check("a text typed is theirs", button(200, 5), "Bob (bob): racing typed");
check("their buttons by the text", `${find("Press", 5)} ${find("Press")}`, "1 null");
check("and their texts", texts(5).join(" | "), "Press | Own | Close | Bob (bob): racing typed");
click("Press", { ucid: 5 });
check("a click by the text is theirs too", button(200, 5), "Bob (bob): racing pressed");
typeIn("Own", "typed", 5);
check("and a text typed", button(200, 5), "Bob (bob): racing typed");
typeLine("!main", 0);
check("both menus are open", `${button(3, 0)} ${button(3, 5)}`, "Close Close");
click(3, { ucid: 5 });
typeLine("/i !main", 5);
check("both ways to type a command at once work too", button(3, 5), "Close");
click(3, { ucid: 5 });
check("one closed, the other open", `${button(3, 0)} ${button(3, 5)}`, "Close null");

// ---- The language of each player's LFS
check("a language LFS has not told", playerLanguage(5), "");
connectionJoin(6, "nikos", "Nikos", { remote: true, language: "el" });
check("Greek", playerLanguage(6), "el");
connectionJoin(7, "wei", "Wei", { remote: true, language: "zh-TW" });
check("and Traditional Chinese", playerLanguage(7), "zh-TW");
check("of nobody, and of a connection not reached", [playerLanguage(9), playerLanguage(-1)], "");
connectionLeave(6);
connectionJoin(6, "bob2", "Bob 2", { remote: true });
check("the next one with the same ucid has their own", playerLanguage(6), "");
connectionLeave(6);
connectionLeave(7);
packet("NCI", [0, 0, 0, 5, 200, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]);
check("a language of a later LFS", playerLanguage(5), "");
let refused = "";
try {
  connectionJoin(8, "x", "X", { language: "xx" });
} catch (error) {
  refused = error.message;
}
check("a wrong one in a test is told", refused, /LFS has no language "xx"/);

// ---- A player changes their name
const rename = (ucid, name) =>
  packet("CPR", [0, 0, 0, ucid, ...Array.from(name.padEnd(32, "\0"), (letter) => letter.charCodeAt(0))]);
rename(5, "^1Bobby");
check("the script has the new name", playerName(5), "^1Bobby");
check("and the screens", button(200, 5), /^\^1Bobby \(bob\): racing/);
check("nobody else has it", playerName(0), "Me");
rename(5, "Bob");
check("back again", button(200, 5), /^Bob \(bob\)/);

// ---- A driver of another computer sent to spectate
messages({ clear: true });
typeLine("/i out 2");
check("the command names their user", messages(), "/spec bob");
check("everyone is told", messages(), "255: Bob is out, says Me");
check("their screen tells it", button(200, 5), "Bob (bob): out typed");
check("mine does not", button(200, 0), "Me (me): racing -");

// ---- The drawings are moved with the mouse at this computer, not at another
messages({ clear: true });
typeLine("/i run move", 5);
check("a player elsewhere cannot move them", messages(), "5: Drawings are moved at the computer they are seen on");
typeLine("!RUN Move", 0);
check("the host can, once there are any", messages(), "0: No project draws anything over LFS now");

// ---- Players come and go
connectionJoin(7, "carl", "Carl", { remote: true });
check("one who joins later has a screen", button(200, 7), "Carl (carl): racing -");
connectionLeave(5);
check("one who leaves ends the session", runLog(), "GONE 5");
connectionJoin(5, "dora", "Dora", { remote: true });
check("the next with that ucid starts anew", button(200, 5), "Dora (dora): racing -");

// ---- Who may join the race
messages({ clear: true });
playerJoin(3, 7, "Carl", "XRG", { addedMass: 40 });
check("the script is asked", runLog(), "ASKS 7 Carl XRG ai=false mass=40");
check("one let in is in the race", runLog(), "JOIN 3 ucid=7 user=carl");
playerJoin(4, 5, "Dora", "1A2B3C");
check("one kept out is not", carDetails(4), null);
check("no event tells of them", !runLog().some((line) => line.startsWith("JOIN 4")));
check("they are told why", messages(), "5: No mods here");
check("the log tells it", runLog(), "Dora is kept out of the race");
playerJoin(4, 5, "Dora", { inRace: true });
check("a car in the race already is not asked about", carDetails(4) !== null);
check("AI drivers are asked about too", aiDrivers(1).length, 1);
check("by their name", runLog(), /ASKS 0 AI 1 XFG ai=true/);

// ================= Without it: this computer's player alone
startLfs();
join();
check("and none to a script that asks", isHost(), false);
check("no word of a host", !runLog().some((line) => /Host/.test(line)));
check("my screen as before", button(200, 0), "Me (me): racing -");
check("none for the other player", button(200, 5), null);
check("who has no ucid", runLog(), "JOIN 2 ucid=-1 user=");
messages({ clear: true });
typeLine("/i out 2");
check("nobody to name", messages(), "/spec ");
messages({ clear: true });
typeLine("/i run move", 5); // as LFS tells it on a server: the driver here is its connection 5
check("a guest of a server moves their own drawings", messages(), "No project draws anything over LFS now");

// ================= Button IDs of its own range, for runners side by side: LFS sees those, the project keeps its numbers
startLfs({ host: true, ids: "120-129" });
join();
const lfsIds = (ucid) => buttons(ucid).map((b) => b.clickId);
check("the HUD has the first of them", `${lfsIds(0)} ${lfsIds(5)}`, "120 120");
typeLine("/i main", 5);
check("the menu the next ones", lfsIds(5).sort().join(), "120,121,122,123,124");
click("Press", { ucid: 5 });
check("a click finds its button", find("Bob (bob): racing pressed", 5), 120);
typeIn("Own", "typed", 5);
check("and a text typed", find("Bob (bob): racing typed", 5), 120);
click("Close", { ucid: 5 });
check("the menu goes, the HUD stays", lfsIds(5).join(), "120");
check("nobody else's changed", texts(0).join(), "Me (me): racing -");
startLfs({ ids: "237-238" });
join();
typeLine("/i main");
check("too few: what fits is shown", lfsIds(0).sort().join(), "237,238");
let wrong = "";
try {
  startLfs({ ids: "200-300" });
} catch (error) {
  wrong = error.message;
}
check("none that LFS does not have", wrong, /from 0 to 239, not "200-300"/);
startLfs();
join();
check("without them its own again", lfsIds(0).join(), "200");

// ================= The overlays elsewhere, for HUDs of several runners at the same place
const placeOf = (text) => {
  const b = buttons().find((one) => plain(one.text).startsWith(text));
  return `${b.left} ${b.top}`;
};
typeLine("/i main");
const [hud, menu] = [placeOf("Me (me)"), placeOf("Press")];
check("as they were made", `${hud} | ${menu}`, "70 0 | 12 22");
startLfs({ move: "-5,8" });
join();
typeLine("/i main");
check("an overlay moved, the menu not", `${placeOf("Me (me)")} | ${placeOf("Press")}`, "65 8 | 12 22");
startLfs({ move: "100,0" });
join();
check("not off the screen", placeOf("Me (me)"), "140 0");
try {
  startLfs({ move: "8" });
} catch (error) {
  wrong = error.message;
}
check("both ways are needed", wrong, /moved as 0,8 .* not "8"/);
