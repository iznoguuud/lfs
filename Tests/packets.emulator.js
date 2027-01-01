// Tests of what the LFS Emulator does by itself, as LFS 0.8D was seen to, in single player and on a server: the packets of
// a race and of its people in their order, the answers to a program's questions, commands (startLfs' commands), the setups
// of guests with SS on (playerSetup), the InSim checkpoints and circles of a layout. On packets.lfsproj, which logs every
// packet. Run it: LfsUIRunnerCon.exe packets.emulator.js

fastClock();

const told = (types) => runLog().filter((line) => new RegExp(`^(${types}) \\{`).test(line)).map((line) => {
  const at = line.indexOf(" ");
  return { type: line.slice(0, at), ...JSON.parse(line.slice(at + 1)) };
});
let seen = 0;
// What came since it was asked last, a line for each: the fields of `show`
const SHOWN = {
  ACR: (p) => `ACR ${p.Result} ${p.Text}`,
  PEN: (p) => `PEN ${p.PLID}: ${p.OldPen} ${p.NewPen} by ${p.Reason}`,
  PLL: (p) => `PLL ${p.PLID}`,
  CNL: (p) => `CNL ${p.UCID} ${p.Reason} ${p.Total}`,
  NPL: (p) => `NPL ${p.PLID}`,
  RST: (p) => (p.ReqI ? `RST laps ${p.RaceLaps} qual ${p.QualMins} wind ${p.Wind} flags ${p.Flags}` : "RST"),
  REO: (p) => `REO ${p.PLID.join("-")}`,
  VTN: (p) => `VTN ${p.UCID} ${p.Action}`,
  SMALL: (p) => `SMALL ${p.SubT} ${p.UVal}`,
  TINY: (p) => `TINY ${p.SubT}`,
  MSO: (p) => `"${plain(p.Msg)}"`,
  NCN: (p) => `NCN ${p.UCID} ${p.Total}`,
  SLC: (p) => `SLC ${p.UCID} ${p.CName}`,
  LAP: (p) => `LAP ${p.PLID} ${p.LapsDone}`,
  FIN: (p) => `FIN ${p.PLID}`,
  RES: (p) => `RES ${p.PLID} ${p.ResultNum} of ${p.NumRes}`,
  FLG: (p) => `FLG ${p.PLID} ${p.Flag} ${p.OffOn ? "on" : "off"} ${p.CarBehind}`,
  CSC: (p) => `CSC ${p.PLID} ${p.CSCAction ? "starts" : "stops"}`,
  MAL: (p) => `MAL ${p.SkinID.join("+")}`,
  PLH: (p) => `PLH ${p.HCaps.map((c) => `${c.PLID}: ${c.H_Mass} kg ${c.H_TRes} %`).join()}`,
  STA: (p) => `STA race ${p.RaceInProg} laps ${p.RaceLaps} qual ${p.QualMins} weather ${p.Weather} wind ${p.Wind}`,
  SET: (p) => `SET ${p.PLID} ${p.CName} ${p.FuelLoad}`,
  UCO: (p) => `${["in", "out", "fwd", "rev"][p.UCOAction]} ${p.PLID}: ${p.Info.Flags & 3}`,
};
function news(types) {
  const all = told(Object.keys(SHOWN).join("|"));
  const since = all.slice(seen);
  seen = all.length;
  // One of these with ReqI is the answer to the program itself, which asks by itself as a race starts
  const isAnswer = (p) => ["STA", "NCN", "NPL"].includes(p.type) && p.ReqI;
  return since.filter((p) => types.split(" ").includes(p.type) && !isAnswer(p)).map((p) => SHOWN[p.type](p)).join(", ");
}
function server(options) {
  startLfs({ host: true, ...options });
  connectionJoin(0, "host", "Host");
  connectionJoin(2, "bob", "^1Bob", { remote: true });
  connectionJoin(3, "cem", "Cem", { remote: true });
  playerJoin(1, 0, "Host");
  playerJoin(2, 2, "^1Bob", "XRG");
  playerJoin(3, 3, "Cem");
  playerJoin(4, 0, "AI 1", { ai: true });
  raceStart("race", 5);
  wait(10000); // the grid: a penalty there is for nothing
  seen = 0;
  news("");
}
const command = (line) => {
  sendCommand(line);
  wait(1);
  return news("ACR PEN PLL CNL");
};

// ================= Commands: only noted at first
server();
check("a command is noted", command("/spec bob"), "");
check("as typed", messages().at(-1), "/spec bob");
check("nobody has gone", carDetails(2) !== null, true);

// ================= ... then done, answered first
server({ commands: true });
check("a drive-through", command("/p_dt bob"), "ACR 1 /p_dt bob, PEN 2: 0 2 by 1");
check("a second one adds nothing", command("/P_DT BOB"), "ACR 1 /P_DT BOB, PEN 2: 2 2 by 1");
check("another one takes its place", command("/p_30 bob"), "ACR 1 /p_30 bob, PEN 2: 2 5 by 1");
check("a lower one too", command("/p_sg bob"), "ACR 1 /p_sg bob, PEN 2: 5 4 by 1");
check("45 seconds", command("/p_45 bob"), "ACR 1 /p_45 bob, PEN 2: 4 6 by 1");
check("cleared", command("/p_clear bob"), "ACR 1 /p_clear bob, PEN 2: 6 0 by 1");
penalty(3, 0, 1, 4);
news("");
check("one LFS gave counts", command("/p_dt cem"), "ACR 1 /p_dt cem, PEN 3: 1 2 by 1");
raceStart("race", 5);
wait(9900);
news("");
check("on the grid it is processed, and nothing comes of it", command("/p_dt cem"), "ACR 1 /p_dt cem");
wait(100);
check("a race start clears them", command("/p_dt cem"), "ACR 1 /p_dt cem, PEN 3: 0 2 by 1");
check("nothing to clear is told too", command("/p_clear bob"), "ACR 1 /p_clear bob, PEN 2: 0 0 by 1");
check("nobody of that name", command("/p_dt nobody"), "ACR 2 /p_dt nobody");
check("nor without one", command("/spec"), "ACR 2 /spec");
check("an AI driver by the player name", command("/spec ai 1"), "ACR 1 /spec ai 1, PLL 4");
check("a player's without its colours", command("/p_dt bob"), "ACR 1 /p_dt bob, PEN 2: 0 2 by 1");
check("to spectate", command("/spec bob"), "ACR 1 /spec bob, PLL 2");
check("the script knows it", carDetails(2), null);
check("who has no car cannot go again", command("/spec bob"), "ACR 2 /spec bob");
playerJoin(2, 2, "^1Bob", "XRG");
news("");
check("back without a penalty", command("/p_dt bob"), "ACR 1 /p_dt bob, PEN 2: 0 2 by 1");
check("kicked: the car, then the connection", command("/kick cem"), "ACR 1 /kick cem, PLL 3, CNL 3 3 2");
check("banned for some days", command("/ban bob 12"), "ACR 1 /ban bob 12, PLL 2, CNL 2 4 1");
check("any name can be kicked", command("/kick bob"), "ACR 1 /kick bob");
check("the host stays", command("/kick host"), "ACR 2 /kick host");
check("other commands are only noted", `${command("/axsave x")} ${messages().at(-1)}`, " /axsave x");
startLfs({ commands: true });
connectionJoin(0, "host", "Host", { remote: true });
connectionJoin(5, "me", "Me");
playerJoin(1, 5, "Me");
seen = 0;
news("");
check("a guest may not", command("/spec me"), "ACR 2 /spec me");

// ================= The race: its length, qualifying, wind, weather, the switches
const setting = (line) => {
  sendCommand(line);
  wait(1);
  return news("ACR STA");
};
const switches = () => {
  wait(250);
  sendPacket("TINY", { ReqI: 5, SubT: 19 });
  wait(1);
  return news("RST");
};
server();
check("only noted at first", setting("/laps 7"), "");
server({ commands: true });
raceEnd();
check("the end of a race", news("STA"), "STA race 0 laps 5 qual 0 weather 0 wind 0");
check("laps", setting("/laps 7"), "ACR 1 /laps 7, STA race 0 laps 7 qual 0 weather 0 wind 0");
check("the same again changes nothing", setting("/laps 7"), "ACR 1 /laps 7");
check("many laps go by tens", setting("/laps 150"), "ACR 1 /laps 150, STA race 0 laps 105 qual 0 weather 0 wind 0");
check("hours", setting("/HOURS 24"), "ACR 1 /HOURS 24, STA race 0 laps 214 qual 0 weather 0 wind 0");
check("a practice", setting("/laps 0"), "ACR 1 /laps 0, STA race 0 laps 0 qual 0 weather 0 wind 0");
check("qualifying", setting("/qual 10"), "ACR 1 /qual 10, STA race 0 laps 0 qual 10 weather 0 wind 0");
check("wind", setting("/wind 2"), "ACR 1 /wind 2, STA race 0 laps 0 qual 10 weather 0 wind 2");
check("a wind there is not", setting("/wind 3"), "ACR 2 /wind 3");
check("no number", setting("/laps many"), "ACR 2 /laps many");
check("LFS 0.8 has no weather", setting("/weather 2"), "ACR 3 /weather 2");
check("the order of the start", setting("/start reverse"), "ACR 1 /start reverse");
check("one there is not", setting("/start backwards"), "ACR 2 /start backwards");
check("asked for: as LFS begins", switches(), "RST laps 0 qual 10 wind 2 flags 4259");
const allSwitches = { midrace: "no", mustpit: "yes", canreset: "no", fcv: "yes", cruise: "yes" };
check("the switches are not told of", Object.entries(allSwitches).map(([name, value]) => setting(`/${name} ${value}`)).join(), /^(ACR 1 \/\w+ (yes|no),?){5}$/);
check("until they are asked for", switches(), "RST laps 0 qual 10 wind 2 flags 4931");
check("neither yes nor no", setting("/mustpit maybe"), "ACR 2 /mustpit maybe");
sendCommand("/mustpit no");
sendPacket("TINY", { ReqI: 5, SubT: 19 });
wait(1);
check("a server tells the old ones a moment longer", news("RST"), "RST laps 0 qual 10 wind 2 flags 4931");
check("then the new ones", switches(), "RST laps 0 qual 10 wind 2 flags 4867");
raceStart("race", 9);
check("a race", news("RST STA"), "RST, STA race 1 laps 9 qual 10 weather 0 wind 2");
carUpdate({ plid: 2, position: 3, lap: 1 });
check("an answer has its laps", switches(), "RST laps 9 qual 0 wind 2 flags 4867");
check("and is no race start: the cars are known as before", racePosition(2), 3);
check("a length counts for the race that runs", setting("/laps 3"), "ACR 1 /laps 3, STA race 1 laps 3 qual 10 weather 0 wind 2");
raceStart("qualifying", { minutes: 5 });
check("qualifying", news("RST STA"), "RST, STA race 2 laps 3 qual 5 weather 0 wind 2");
startLfs({ commands: true });
connectionJoin(0, "host", "Host", { remote: true });
connectionJoin(5, "me", "Me");
seen = 0;
news("");
check("a guest may not set the race", setting("/laps 3"), "ACR 2 /laps 3");
startLfs({ commands: true, host: true });
joinMe();
aiDrivers(1, 5);
raceStart("race", 3);
wait(11000);
sendCommand("/laps 1");
check("the drivers go by it too", waitFor(() => told("FIN").length > 0, 45000));
check("after one lap", told("FIN")[0].LapsDone, 1);

// ================= Setups: SS of a guest
const FBM = "81003203000016440506000014554000010100326062103bc72876216b19f1150000ef7b00001405af47613e00606a4700a08c4500a08c450000fa45000000000d1400002b2b000a03021e149b009b001f856b3e00c82f4700c05a4500409c450050c34600000000083c00003737000602011919a000a000";
server();
playerSetup(2, FBM, 40);
check("switched on: at once, for the car they drive", news("SET NPL"), "SET 2 XRG 40");
check("a race start needs no wait", news("PEN"), "");
check("its values", JSON.parse(runLog().findLast((line) => line.startsWith("setup ")).slice(6)).brakeStrength, 600);
playerJoin(2, 2, "^1Bob", "XFG");
check("behind the car out of the garage", news("SET NPL"), "NPL 2, SET 2 XFG 40");
raceStart("race", 3);
check("as a race starts", news("SET RST"), "RST, SET 2 XFG 40");
playerSetup(2, null);
playerJoin(2, 2, "^1Bob", "XFG");
check("switched off", news("SET NPL"), "NPL 2");
playerSetup(1, FBM);
playerSetup(4, FBM);
raceStart("race", 3);
check("never of the host's own player nor of an AI driver", news("SET"), "");
playerSetup(9, FBM);
playerJoin(9, 3, "Cem");
check("before they join", news("SET NPL"), "NPL 9, SET 9 XFG 50");
startLfs({ host: true });
joinMe();
playerSetup(1, FBM);
raceStart("race", 3);
check("not in single player", told("SET").length, 0);
startLfs();
connectionJoin(0, "host", "Host", { remote: true });
connectionJoin(5, "me", "Me");
playerJoin(1, 5, "Me");
playerSetup(1, FBM);
check("not to a guest", told("SET").length, 0);

// ================= The layout
startLfs("BL1");
joinMe();
const layout = () => {
  sendPacket("TINY", { ReqI: 7, SubT: 25 });
  wait(1);
  return told("AXM").filter((p) => p.ReqI === 7);
};
check("asked for while it is empty: one packet", layout().map((p) => `${p.PMOAction} ${p.PMOFlags} ${p.NumO}`).join(), "4 1 0");
// 252: an InSim checkpoint, its number and half its width; 253: a circle with its radius
const place = (kind, x, y, heading, number, size) => placeObject(kind, x, y, heading, { flags: number | (size << 2) });
place(252, 0, 100, 0, 1, 6);
place(252, 0, 200, 180, 2, 6);
place(253, 0, 300, 0, 0, 5);
wait(1);
const objectsNow = layout().at(-1);
check("then all of it", `${objectsNow.PMOFlags} ${objectsNow.Info.map((o) => `${o.Index}:${o.Y / 16}`).join()}`, "1 252:100,252:200,253:300");
seen = 0;
news("");
const drive = (x, y, more = {}) => {
  carUpdate({ plid: 1, x, y, speed: 90, ...more });
  return news("UCO");
};
check("the first update crosses nothing", drive(0, 90), "");
check("nor one before it", drive(0, 99), "");
check("crossed", drive(0, 101), "fwd 1: 1");
check("once", drive(0, 110), "");
check("backwards", drive(0, 95), "rev 1: 1");
check("on its line it is crossed", drive(0, 100), "fwd 1: 1");
check("and not again behind it", drive(0, 105), "");
check("one that looks the other way", drive(0, 205), "rev 1: 2");
check("into a circle", drive(0, 298), "in 1: 0");
check("about in it", drive(1, 301), "");
check("out of it", drive(0, 310), "out 1: 0");
check("through it in one update", drive(0, 290), "in 1: 0, out 1: 0");
check("all on the way, in their order", drive(0, 80), "fwd 1: 2, rev 1: 1");
drive(-5.5, 80);
check("as wide as it is", drive(-5.5, 120), "fwd 1: 1");
drive(-6.5, 120);
check("not beside it", drive(-6.5, 80), "");
drive(0, 80);
moveCar(1, 0, 150, 0);
wait(1);
check("a car that is put elsewhere crosses nothing", news("UCO"), "");
check("it goes on from there", drive(0, 90), "rev 1: 1");
carUpdate({ plid: 1, x: 0, y: 90 });
wait(500);
carUpdate({ plid: 1, x: 0, y: 102, speed: 90, heading: 0 });
const crossing = told("UCO").at(-1);
check("where, how fast", [crossing.C.X / 16, crossing.C.Y / 16, crossing.C.Speed, crossing.Info.X, crossing.Info.Y / 16].join(), "0,100,25,0,100");
raceStart("race", 3);
carUpdate({ plid: 1, x: 0, y: 90 });
wait(700);
carUpdate({ plid: 1, x: 0, y: 102 });
check("ms since the race's start", told("UCO").at(-1).Time, 700);
removeObject(1);
wait(1);
news("");
check("one taken away is none", drive(0, 90), "");
playerLeave(1);
playerJoin(1, 0, "Me");
check("a car back on the track has no way behind it", drive(0, 210), "");
for (let i = 0; i < 80; i++) placeObject("cone", 50 + 2 * i, 0, 0);
wait(1);
const parts = layout().slice(-2);
check("more than a packet holds", parts.map((p) => `${p.NumO} ${p.PMOFlags}`).join(), "60 0,22 1");
sendPacket("TINY", { ReqI: 6, SubT: 20 });
wait(1);
check("how many there are, without InSim's own", told("AXI").map((p) => `${p.ReqI} ${p.NumO}`).join(), "6 80");
sendPacket("AXM", { PMOAction: 3 });
wait(1);
check("all taken away", `${news("TINY")} ${objects().length}`, "TINY 21 0");
startLfs("BL1");
connectionJoin(0, "", "Me");
placeObject("cone", 5, 5, 0);
seen = 0;
news("");
setTrack("FE1");
check("another track has an empty layout", `${news("STA TINY")} ${objects().length}`, "STA race 1 laps 0 qual 0 weather 0 wind 0 0");
placeObject("cone", 6, 6, 0);
wait(600);
check("what is placed at once is there", objects().length, 1);
wait(100);
check("until it is loaded: single player clears it all", `${news("TINY")} ${objects().length}`, "TINY 21 0");
startLfs({ host: true });
connectionJoin(0, "", "host");
seen = 0;
news("");
for (let i = 0; i < 600; i++) placeObject("cone", i, 0, 0);
wait(1);
setTrack("FE1");
const kept = placeObject("cone", 0, 0, 0); // a project has 600 at most: those of the track before do not count
wait(700);
check("a server says only that it is loaded", `${news("TINY MSO")} ${objects().length}`, '"Track loaded (FE1)" 1');
removeObject(kept);
wait(1);
check("what was placed meanwhile is the project's own", objects().length, 0);

// ================= People, on a server and beside it: the packets of the captures
const everything = "ACR PEN PLL CNL NPL RST STA REO VTN SMALL TINY MSO NCN SLC LAP FIN RES PLH MAL";
startLfs({ host: true, commands: true });
connectionJoin(0, "", "host");
raceEnd();
seen = 0;
news("");
check("the host is an admin", told("NCN").at(-1).Admin, 1);
connectionJoin(2, "bob", "^1Bob", { remote: true, language: "en" });
check("a guest comes", news(everything), '"Bob is connecting...", "Bob connected (bob)", NCN 2 2, STA race 0 laps 0 qual 0 weather 0 wind 0');
playerJoin(1, 2, "^1Bob", "FO8");
check("joins the grid: their car first", news(everything), "SLC 2 FO8, NPL 1, STA race 0 laps 0 qual 0 weather 0 wind 0");
check("as another computer's", told("NPL").at(-1).PType, 4);
sendCommand("/laps 2");
wait(1);
news(everything);
sendCommand("/restart");
wait(1);
check("the race starts", news(everything), "ACR 1 /restart, REO 1, RST, STA race 1 laps 2 qual 0 weather 0 wind 0");
wait(10000);
playerLeave(1);
check("a player spectates", news(everything), '"Bob joined the spectators", PLL 1, STA race 1 laps 2 qual 0 weather 0 wind 0');
playerJoin(3, 2, "^1Bob", "1A2B3C");
check("with a mod, which is told as it is chosen", news("SLC").length > 5);
playerLeave(3);
playerJoin(3, 2, "^1Bob", "1A2B3C");
check("once", news("SLC"), "");
playerLeave(3);
news("");
playerJoin(3, 2, "^1Bob", "FO8");
check("and joins the race", news(everything), 'SLC 2 FO8, "Bob left the pits (FO8)", NPL 3, STA race 1 laps 2 qual 0 weather 0 wind 0');
check("late", told("NPL").at(-1).RIFlags, 1);
sendCommand("/p_30 bob");
wait(1);
check("a penalty", news(everything), 'ACR 1 /p_30 bob, PEN 3: 0 5 by 1, "Bob : 30 SECOND TIME PENALTY"');
sendCommand("/p_clear bob");
wait(1);
check("taken back", news(everything), 'ACR 1 /p_clear bob, PEN 3: 5 0 by 1, "Bob : PENALTY CLEARED"');
sendPacket("PLH", { HCaps: [{ PLID: 3, Flags: 3, H_Mass: 30, H_TRes: 10 }] });
sendCommand("/h_mass bob 20");
wait(1);
check("handicaps: what was given is told", news(everything), "PLH 3: 30 kg 10 %, ACR 1 /h_mass bob 20, PLH 3: 20 kg 0 %");
sendPacket("TINY", { ReqI: 9, SubT: 28 });
wait(1);
check("asked for: all there is", news("PLH"), "PLH 3: 20 kg 10 %");
sendCommand("/pitlane bob");
wait(1);
check("to the pit lane", news(everything), 'ACR 1 /pitlane bob, "Bob returned to the pit lane"');
sendCommand("/clear");
wait(1);
check("not in a race", news(everything), '"Command for race setup screen", ACR 2 /clear');
sendCommand("/spec bob");
wait(1);
check("sent to spectate by the host, without a word", news(everything), "ACR 1 /spec bob, PLL 3, STA race 1 laps 2 qual 0 weather 0 wind 0");
sendCommand("/spec bob");
wait(1);
check("who has no car", news(everything), '"Parameter is not valid", ACR 2 /spec bob');
sendCommand("/pitlane");
wait(1);
check("without a name", news(everything), '"This command needs a parameter", ACR 2 /pitlane');
playerJoin(4, 2, "^1Bob", "XFG");
news("");
sendCommand("/end");
wait(1);
check("the end: decided", news(everything), "ACR 1 /end, VTN 0 1, SMALL 3 1");
wait(2900);
check("a server takes 3 s", news(everything), "");
wait(200);
check("then it is over", news(everything), "TINY 5, TINY 11, STA race 0 laps 2 qual 0 weather 0 wind 0");
sendCommand("/clear");
wait(1);
check("the grid cleared: no packet for each", news(everything), "ACR 1 /clear, TINY 12, STA race 0 laps 2 qual 0 weather 0 wind 0");
check("and nobody is there", carDetails(4), null);
sendCommand("/restart");
wait(1);
check("nothing starts without a car", news(everything), "ACR 1 /restart");
sendCommand("/qualify");
wait(1);
check("nor a qualifying without minutes", news(everything), '"Can\'t qualify - Not enabled", ACR 1 /qualify');
playerJoin(5, 2, "^1Bob", "XFG");
news("");
connectionLeave(2);
check("a guest leaves, their car first", news(everything), '"Bob disconnected (bob)", PLL 5, CNL 2 0 1, STA race 0 laps 2 qual 0 weather 0 wind 0');

// ---- Its cars, mods and track
const carsNow = () => {
  wait(250);
  sendPacket("TINY", { ReqI: 9, SubT: 24 });
  wait(1);
  return told("SMALL").filter((p) => p.ReqI && p.SubT === 8).at(-1).UVal;
};
const carsOf = (line) => {
  sendCommand(line);
  return carsNow();
};
check("all cars at first", carsNow(), 1048575);
check("the groups, as LFS has them", ["ROAD", "RACE", "TBO", "LRF", "GTR"].map((g) => carsOf(`/cars ${g}`)).join(), "1919,1046528,28,1600,229376");
check("some by name", carsOf("/cars XFG+XRG"), 3);
check("one more", carsOf("/cars+=LX4"), 35);
check("one less", carsOf("/cars-=XFG"), 34);
check("a group without one", carsOf("/cars ROAD-UF1"), 1663);
news("");
check("one there is not: nothing changes", carsOf("/cars QQQ"), 1663);
check("refused", news("ACR MSO"), '"Parameter is not valid", ACR 2 /cars QQQ');
sendCommand("/cars XFG");
sendPacket("TINY", { ReqI: 9, SubT: 24 });
wait(1);
check("asked at once a server tells the old ones", told("SMALL").at(-1).UVal, 1663);
sendPacket("SMALL", { SubT: 8, UVal: 5 });
check("by a packet", carsNow(), 5);
news("");
sendCommand("/mods C52608+B7B8DC");
sendCommand("/mods-=C52608");
sendCommand("/mods ALL");
wait(1);
check("mods: told as they change", news("ACR MAL"), "MAL C52608+B7B8DC, ACR 1 /mods C52608+B7B8DC, MAL B7B8DC, ACR 1 /mods-=C52608, MAL , ACR 1 /mods ALL");
sendCommand("/track FE1");
wait(700);
check("another track", news(everything), 'ACR 1 /track FE1, STA race 0 laps 2 qual 0 weather 0 wind 0, "Track loaded (FE1)"');
sendCommand("/track nowhere");
wait(1);
check("one that is none", news(everything), '"Parameter is not valid", ACR 2 /track nowhere');

// ================= Single player: no server's commands, a vote decided after a second
startLfs({ commands: true });
connectionJoin(0, "", "Me");
raceEnd();
const kinds = "ACR PEN PLL NPL RST STA REO VTN SMALL TINY MSO SLC";
seen = 0;
news("");
playerJoin(1, 0, "Me", "XRG");
aiDrivers(2);
check("the grid", news(kinds), ["NPL 1", "NPL 2", "NPL 3"].map((n) => `${n}, STA race 0 laps 0 qual 0 weather 0 wind 0`).join(", "));
for (const line of ["/kick bob", "/cars ALL", "/midrace no"]) sendCommand(line);
wait(1);
check("LFS does not know these", news(kinds), ["/kick bob", "/cars ALL", "/midrace no"].map((c) => `"Unknown command", ACR 3 ${c}`).join(", "));
sendPacket("TINY", { ReqI: 9, SubT: 10 });
wait(1);
check("no server's name", told("ISM").map((p) => `${p.Host} "${p.HName}"`).join(), '0 ""');
raceStart("race", 2);
news("");
sendCommand("/restart");
wait(1);
check("a restart", news(kinds), "ACR 1 /restart, VTN 0 2, SMALL 3 2");
wait(900);
sendPacket("REO", { PLID: [3, 1, 2] });
check("it comes after a second", news(kinds), "");
wait(200);
check("with the grid a program gave meanwhile", news(kinds), "TINY 5, REO 3-1-2, RST, STA race 1 laps 2 qual 0 weather 0 wind 0");
sendPacket("REO", { PLID: [1, 2, 3] });
sendPacket("TINY", { ReqI: 9, SubT: 18 });
wait(1);
check("at another time it counts for nothing", news("REO"), "REO 3-1-2");
finish(2, 100000, 50000, 2);
finish(1, 101000, 50000, 2);
result(2, "AI 1", "XFG", 1, 100000);
result(1, "Me", "XRG", 2, 101000);
check("results", news("FIN STA RES MSO"), 'FIN 2, STA race 1 laps 2 qual 0 weather 0 wind 0, FIN 1, STA race 1 laps 2 qual 0 weather 0 wind 0, RES 2 0 of 2, "AI 1 won the race", RES 1 1 of 2, "Me finished 2nd"');
sendPacket("TINY", { ReqI: 9, SubT: 15 });
wait(1);
check("asked for", news("RES"), "RES 2 0 of 2, RES 1 1 of 2");
raceStart("race", 2);
check("the next grid is by the results", news("REO"), "REO 2-1-3");
result(3, "AI 2", "XFG", 1, 1000);
result(1, "Me", "XRG", 2, 2000);
sendCommand("/start reverse");
raceStart("race", 2);
check("or the other way round", news("REO"), "REO 2-1-3");
sendCommand("/start fixed");
result(3, "AI 2", "XFG", 1, 1000);
raceStart("race", 2);
check("or as it was", news("REO"), "REO 2-1-3");
sendCommand("/end");
wait(500);
sendCommand("/cv");
wait(1000);
check("a vote cancelled", news("TINY STA"), "TINY 5");
sendCommand("/restart");
wait(500);
raceEnd();
news("");
wait(3000);
check("one that a race's end overtook brings nothing more", news("TINY STA RST"), "");

// ================= What a program asks, and LFS answers
const ask = (SubT) => {
  seen = told(Object.keys(SHOWN).join("|")).length;
  const before = runLog().length;
  sendPacket("TINY", { ReqI: 9, SubT });
  wait(1);
  return runLog().slice(before).filter((line) => /^[A-Z]{3,5} \{/.test(line)).map((line) => `${line.slice(0, line.indexOf(" "))}`).join();
};
const ASKED = { 3: "TINY", 6: "CPP", 7: "STA", 8: "SMALL", 10: "ISM", 13: "NCN", 14: "NPL,NPL,NPL", 15: "", 18: "REO", 19: "RST", 20: "AXI", 22: "RIP", 24: "SMALL", 25: "AXM", 26: "", 27: "MAL", 28: "PLH", 29: "", 30: "SMALL" };
check("each request, in single player", Object.keys(ASKED).map((SubT) => `${SubT}: ${ask(+SubT)}`).join(" "), Object.entries(ASKED).map(([k, v]) => `${k}: ${v}`).join(" "));
raceStart("race", 2);
wait(1500);
ask(8);
check("the race's time, from its start on", told("SMALL").at(-1).UVal, 1500);
sendPacket("SMALL", { SubT: 10, UVal: 0x00070005 });
ask(30);
check("this car's lights: what was set", told("SMALL").at(-1).UVal, 0x70000);
setCamera({ x: 10, y: 20, z: 5 });
wait(1);
ask(6);
check("the free camera is where it was put", told("CPP").at(-1).Pos.X, 655360);
check("and told in the state", (told("STA").at(-1).Flags & 8) > 0);
viewCar(1);
sendPacket("SMALL", { ReqI: 7, SubT: 11, UVal: 2 });
wait(1);
check("an AI car", told("AII").map((p) => `${p.ReqI} ${p.PLID} ${p.Gear}`).at(-1), "7 2 2");
const race = told("RST").at(-1);
check("the path of the race: its splits", `${race.Timing} ${race.Finish} ${race.Split1 > 0} ${race.Split2 > race.Split1} ${race.Split3}`, "66 0 true true 65535");
raceStart("race", 0);
check("none without lap timing", `${told("RST").at(-1).Timing} ${told("RST").at(-1).NumNodes}`, "192 0");

// ================= Lines: a program's own are on LFS's screen too
startLfs({ host: true });
connectionJoin(0, "", "host");
connectionJoin(2, "bob", "Bob", { remote: true });
playerJoin(1, 2, "Bob");
seen = 0;
news("");
sendCommand("host talks");
sendPacket("MSX", { Msg: "/laps 9" });
sendMessage(2, "to guest");
sendMessage(255, "to all");
typeLine("hello", 2);
typeLine("!shop 1", 2);
typeLine("/o out");
wait(1);
check("what is written", news("MSO"), '"host : host talks", "host : /laps 9", "to all", "Bob : hello", "Bob : !shop 1", "out"');
const lines = told("MSO").slice(-3);
check("who, how, where their words begin", lines.map((p) => `${p.UCID} ${p.PLID} ${p.UserType} ${p.TextStart}`).join(), "2 1 1 6,2 1 2 6,0 0 3 0");
typeLine("/i test me", 2);
const typed = told("III").at(-1);
check("a command: whose car", `${typed.UCID} ${typed.PLID} ${typed.Msg}`, "2 1 test me");
for (const [name, act] of [["one that shows only", () => click(1)], ["one that is not there", () => click(9)]]) {
  let error = "";
  try {
    act();
  } catch (e) {
    error = String(e);
  }
  check(`no click on ${name}`, error, /Button \d is not/);
}

// ================= Cars as they drive
startLfs("BL1");
joinMe();
playerJoin(2, 0, "AI 1", { ai: true });
seen = 0;
news("");
carUpdate({ plid: 1, x: 0, y: 0, speed: 0 });
carUpdate({ plid: 1, x: 0, y: 5, speed: 20, flags: ["blue"] }, { plid: 2, lap: 3, x: 0, y: -20, speed: 100 });
carUpdate({ plid: 1, x: 0, y: 6, speed: 3 });
carUpdate({ plid: 1, x: 0, y: 6.1, speed: 1 });
check("flags, starting and stopping", news("FLG CSC"), "FLG 1 1 on 2, CSC 1 starts, CSC 2 starts, FLG 1 1 off 0, CSC 1 stops");
contact(2, 1, 10, 9, 1);
const touch = told("CON").at(-1);
check("a contact: the lower number first, where they are", `${touch.A.PLID} ${touch.A.Speed} ${touch.A.Y / 16} | ${touch.B.PLID} ${touch.B.Speed} ${touch.B.Y / 16}`, "1 1 6.125 | 2 9 4.125");

check("nothing of what they do, as nobody drives them", [touch.A, touch.B].map((car) => car.ThrBrk + car.GearSp).join(), "0,0");

// ================= What drivers do as they touch
startLfs("BL1");
joinMe();
const [near, far] = aiDrivers(2);
raceStart("race", 2);
const controls = () => {
  contact(near, far);
  const { Steer, ThrBrk, GearSp, X, Y } = told("CON").at(-1).A;
  return { steer: Steer, throttle: ThrBrk >> 4, brake: ThrBrk & 15, gear: GearSp >> 4, along: trackPosition(X / 16, Y / 16).along };
};
wait(9000);
check("they stand on the grid in first gear", JSON.stringify({ ...controls(), along: 0 }), JSON.stringify({ steer: 0, throttle: 0, brake: 0, gear: 1, along: 0 }));
wait(5000);
const away = controls();
check("away from it on the throttle, straight on", `${away.throttle} ${away.brake} ${away.steer}`, "15 0 0");
const held = [];
waitFor(() => held.push(controls()) && held.at(-1).along > 285 && held.at(-1).along < 300, 60000);
const braking = held.filter(({ brake }) => brake > 0), bend = held.filter(({ along }) => along > 215 && along < 280);
check("they brake for the bend, before it", braking.length > 0 && braking[0].along > 100 && braking[0].along < 205, true);
check("never with both feet", held.every(({ throttle, brake }) => !throttle || !brake), true);
check("faster in a higher gear", Math.max(...held.map(({ gear }) => gear)) > 1, true);
check("to the left round it, as its radius wants", bend.length > 0 && bend.every(({ steer }) => steer <= -3 && steer >= -7), true);

// ================= Drivers: LFS's times
startLfs("BL1");
joinMe();
const [first, second] = aiDrivers(2);
const places = [];
const notePlace = () => places.push(racePosition(first));
raceStart("race", 1);
seen = 0;
news("");
wait(500);
notePlace();
wait(1000);
notePlace();
check("no positions for a second", places.join(), "0,1");
wait(8400);
check("they stand for 10 s", news("CSC"), "");
wait(1500);
check("then they drive", news("CSC"), "CSC 2 starts, CSC 3 starts");
check("one race", waitFor(() => told("RES").length === 2, 60000));
const ends = news("LAP FIN RES MSO");
check("laps, the finish, then all results at once", ends, 'LAP 2 1, FIN 2, LAP 3 1, FIN 3, RES 2 0 of 2, "AI 1 won the race", RES 3 1 of 2, "AI 2 finished 2nd"');
startLfs("BL1");
joinMe();
aiDrivers(2);
raceStart("qualifying", { minutes: 1 });
seen = 0;
wait(100000);
const laps = told("LAP");
check("a qualifying: the first lap has no time", laps.slice(0, 2).map((p) => p.LTime).join(), "3600000,3600000");
check("the others have", laps.slice(2).every((p) => p.LTime < 40000 && p.LTime > 20000));
check("both drive on past the minute", laps.slice(-2).map((p) => p.ETime + 3000 >= 60000).join(), "true,true");
check("on a lap begun in time", laps.slice(2).every((p) => p.ETime - p.LTime + 3000 < 60000));
check("each better one brings a result", told("RES").length >= 2 && told("RES").every((p) => p.BTime < 40000));
check("and nobody finishes", told("FIN").length, 0);
