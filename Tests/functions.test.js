// The test of what a test itself can do (functions.lfsproj has a menu and two constants): buttons by their text, the
// script's constants changed, files included and read, parameters.
// Run it: LfsUIRunnerCon.exe functions.test.js

// ---- Buttons by their text, without its colours
startLfs();
connectionJoin(0, "me", "Me");
typeLine("/i main");
check("the texts shown, in the order of their IDs", texts().join(" | "), "Said: nothing | Go | Go | nobody");
check("a button by its text", find("Go"), 2);
check("a button by a pattern", find(/^Said/), 1);
check("a text that is not shown", find("Stop"), null);
click("Go"); // the button, not the text
checkButton("click by the text", 1, "Said: one two up to 3");
typeIn("nobody", "Bob");
check("typeIn by the text", button(4), "Bob");
check("plain of a list", plain(["^1a", null, "b^8"]).join(","), "a,,b");

const refused = (action) => {
  try {
    action();
    return "";
  } catch (error) {
    return error.message;
  }
};
check(
  "a click on a text that is not shown tells what is",
  refused(() => click("Stop")),
  /No button "Stop" is shown: Said: one two up to 3 \| Go/,
);

// ---- The script's constants
function saidWith(constants) {
  settings(constants);
  startLfs();
  connectionJoin(0, "me", "Me");
  typeLine("/i main");
  click("Go");
  return plain(button(1));
}
check("a constant changed", saidWith({ LIMIT: 20 }), "Said: one two up to 20");
check("one over several lines, the other as before", saidWith({ WORDS: ["a;", "b"] }), "Said: a; b up to 3");
check("the constants as they are", saidWith({}), "Said: one two up to 3");
settings({ NOTHING: 1 });
check("a constant that there is not", refused(startLfs), /no constant NOTHING/);
settings({});

// ---- The checks of what is shown and said, a table's rows, the test circuit
settings({});
startLfs({ host: true });
joinMe({ car: "XRG" });
connectionJoin(5, "bob", "Bob", true);
typeLine("/i main", 5);
checkShown("checkShown: another player's screen", /^Said/, 5);
checkShown("its parameter by name, after a pattern", /^Said/, { ucid: 5 });
checkNotShown("checkNotShown: not on mine", /^Said/);
checkButton("checkButton: without colours", 3, "Go", 5);
checkFit("checkFit", 5);
check("tableRows: from an ID, so many in a row", tableRows(1, 2, 2, 5).join(" / "), "Said: nothing Go / Go nobody");
check("an ID past those of buttons is none", button(256 + 3, 5), null);
check("by name, the empty rows left out", tableRows({ firstId: 3, columns: 2, ucid: 5 }).join(" / "), "Go nobody");
check("a name there is not", refused(() => tableRows({ first: 3 })), /tableRows has no first, only firstId, columns/);
sendMessage(5, "^1Hello Bob");
checkSaid("checkSaid", /Hello Bob$/);
checkNotSaid("checkNotSaid", /Hello Al$/);
checkNear("checkNear", 0.1 + 0.2, 0.3, 0.001);
const oval = ovalSize();
checkNear("ovalSize: two straights and two half turns", oval.length, 2 * (oval.straight + Math.PI * oval.radius), 0.001);
const place = ovalPlace(oval.length / 2 + 10, 2);
check("ovalPlace: on the way back", [place.x, place.y, place.direction].join(" "), "-62 190 180");
const car = ovalCar(1, oval.length + 50, 100, { position: 2 });
check("ovalCar: its second lap", [car.y, car.x, car.lap, car.position, car.speed].join(" "), "50 0 2 2 100");
const steps = [];
driveFor(200, (ms) => {
  steps.push(ms);
  return ovalCar(1, ms / 100, 36);
});
check("driveFor: from the start to the end", [steps[0], steps.at(-1)].join(" "), "0 200");
check("joinMe: car 1 of connection 0, with playerJoin's options", `${carModel(1)} ${driverUCID(1)}`, "XRG 0");

// ---- Files as LFS writes them (what is in them: files.test.js)
check("setupFile, a parameter by its name", setupFile("00".repeat(120), { version: 4 })[8], 4);
check("binaryFile: values at their places", binaryFile(4).u16(1, 258).bytes().join(), "0,2,1,0");
const lapFile = "a name of the test's own";
check("their names are free for a test", lapFile, /^a name/);

// ---- Files
include("functions.include.js");
check("a file included", shared() + SHARED, 14);
check(
  "one there is not",
  refused(() => include("nothing.js")),
  /there is no nothing\.js/,
);
const source = readFile("functions.include.js");
check("a file read as UTF-8", source, /: Ωμέγα\n/);
check("letters after ^ are kept", source, /\/\^Something\//);
check("a file that is not there", readFile("nothing.js"), null);
check("the files of a mask", listFiles("functions.*").length, 3);
check("with their folder", listFiles("functions.i*")[0], fullPath(listFiles("functions.i*")[0]));

// ---- What a script saves comes back as it was, letters after ^ too
startLfs();
const text = "/^Start/ ^1red Ωμέγα \u4e2d\n";
saveData("text", text);
check("a text saved and loaded", loadData("text"), text);
check("no text saved", loadData("nothing"), "");
dbExec("CREATE TABLE texts (a TEXT)");
dbExec("INSERT INTO texts VALUES (?), ('/^Bob/')", text);
const kept = dbQuery("SELECT a FROM texts");
check("a text in the database", kept[0].a, text);
check("one in the SQL", kept[1].a, "/^Bob/");
saveDatabase("Other one.dbs", "CREATE TABLE t (a, b); INSERT INTO t VALUES ('/^Bob/ Ω', 1), ('x', 2)");
const others = (sql, ...values) => dbQueryFile("Other one.dbs", sql, ...values);
check("another database", JSON.stringify(others("SELECT a FROM t WHERE b < ?", 2)), '[{"a":"/^Bob/ Ω"}]');
check("without the project's own", refused(() => others("SELECT * FROM texts")), /no such table: texts/);
check("which is only read", refused(() => others("DELETE FROM t")), /readonly/);
check("one that is not there", dbQueryFile("Nothing.dbs", "SELECT 1"), null);
check("none of another folder", refused(() => dbQueryFile("..\\data.db", "SELECT 1")), /by its name alone/);

// ---- What is heard: in a test it is only told
startLfs();
connectionJoin(0, "me", "Me");
const heard = () => sounds({ clear: true }).map(({ name, data }) => `${name} ${JSON.stringify(data)}`).join(" | ");
say("^1Bob^8 & <Ωμέγα>");
check(
  "a text, without its colours",
  heard(),
  'say {"text":"Bob & <Ωμέγα>","language":"","urgent":false,"volume":1,"speed":1}',
);
say("Car left", { urgent: true, language: "en", speed: 9, volume: 0.25 });
check("with options", heard(), 'say {"text":"Car left","language":"en","urgent":true,"volume":0.25,"speed":3}');
playSound("beep.wav");
playSound("Ω 2.wav", { volume: 7 });
check("files", heard(), 'playSound {"file":"beep.wav","volume":1} | playSound {"file":"Ω 2.wav","volume":1}');
playSound({ tone: 880 });
playSound({ tone: 440.5, ms: 50, volume: 0.1 });
check("tones", heard(), 'playSound {"tone":880,"ms":200,"volume":1} | playSound {"tone":440.5,"ms":50,"volume":0.1}');
messages({ clear: true });
sendMessage(0, "plain");
sendMessage(0, "none", undefined);
sendMessage(0, "loud ^1one", "error");
sendMessage(255, "all", "Message");
check("messages with a sound of LFS's", heard(), /^sendMessage \{"ucid":0,"text":"loud \^1one","sound":"error"\} \| sendMessage \{"ucid":255,"text":"all","sound":"message"\}$/);
check("all are sent", messages().length, 4);
check("nothing more is heard", sounds().length, 0);
check("another sound of a message", refused(() => sendMessage(0, "x", "horn")), /the sound "horn" is none of silent, message/);
check("a file in another folder", refused(() => playSound("..\\a.wav")), /by its name alone/);
check("neither file nor tone", refused(() => playSound({ volume: 1 })), /takes the name of a file, or a tone/);
check("an option there is not", refused(() => say("x", { loud: true })), /say.*loud/);
check("without a text", refused(() => say()), /say takes 1 arguments/);

// ---- Parameters of the command line
check("a parameter not given", param("nothing"), "");
check("its default", param("nothing", 5), 5);
