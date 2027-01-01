// The test of what is read out of LFSLapper (LfsUILapper.js), on small scripts of its language made here: comments and
// includes, what is not certain, each rule and the settings it becomes, which admin and laptimes must have, and the guide
// FromLapper.md, which has to name each setting the rules go by. The project is only the one a test needs

const { lapperServers, RULES } = new Function(
  `${readFile("../Source/LfsUILapper.js")}\nreturn { lapperServers, RULES };`,
)();
const EXAMPLES = "..\\Demos\\LfsUIStudio\\.projects\\";

// The settings a project has, by the comments of its constants
function settingsOf(project) {
  const found = readFile(`${EXAMPLES}${project}.lfsproj`).matchAll(/^const (\w+) = (.*?); \/\/ setting: (.*)$/gm);
  return new Map([...found].map(([, name, own, title]) => [name, { own, limits: /\[(.*)\]$/.exec(title)?.[1] ?? "" }]));
}
const PROJECTS = { admin: settingsOf("admin"), laptimes: settingsOf("laptimes") };

function problemOf(project, name, value) {
  const setting = PROJECTS[project].get(name);
  if (!setting) return `${project} has no ${name}`;
  const range = /^(-?\d+) to (\d+)$/.exec(setting.limits);
  if (range) return Number(value) >= Number(range[1]) && Number(value) <= Number(range[2]) ? "" : `${name} = ${value}`;
  if (setting.limits) return setting.limits.split(", ").includes(value) ? "" : `${name} = ${value}`;
  return /^(true|false)$/.test(setting.own) && !/^(true|false)$/.test(value) ? `${name} = ${value}` : "";
}

const CONFIG = "remotePort=3002;\n#OLD|g|1.1.1.1|1|./old|old.ini\nNight|g|10.0.0.5|29998|./night|my.ini|autowork\n";
const files = {
  "LFSServers.cfg": CONFIG,
  "night/my.ini": '#$password = "no";\n$password = "secret";\n$configFile = "my.lpr";\n',
};

// The one server of a script; more files by their names
function import1(script, more = {}) {
  const all = { ...files, "night/my.lpr": script, ...more };
  const [server] = lapperServers((path) => all[path] ?? null);
  for (const [project, settings] of Object.entries(server.settings))
    for (const [name, value] of Object.entries(settings)) {
      if (value === null) continue; // the rules' names are checked at the end
      const problem = problemOf(project, name, value);
      if (problem) check("a setting the project takes", problem, "");
    }
  return server;
}
// Those of admin that are not its own again
const admin = (script, more) =>
  Object.fromEntries(Object.entries(import1(script, more).settings.admin).filter(([, value]) => value !== null));
const openOf = (server) => server.open.map(({ what, why }) => `${what}: ${why}`).join(" / ");
const event = (name, ...lines) => `Event ${name}( $userName ) # Player event\n${lines.join("\n")}\nEndEvent\n`;
const SPEC = 'cmdLFS( "/spec " . GetCurrentPlayerVar("UserName") );';
const KICK = SPEC.replace("/spec", "/kick");

// ================= The servers
const night = import1("$TCPmode = true;");
check("the server", [night.id, night.address, night.port, night.password].join(), "Night,10.0.0.5,29998,secret");
check("its laps", import1('$GripDatabase = "Databases/GripPB";').records, "night/Databases/GripPB.dbs");
check("no server, no list", lapperServers(() => null).length, 0);
const TWICE = "\ufeff#A|g|1.1.1.1|1\nB|g|1.1.1.1|1\nB|g|2.2.2.2|2\n";
const twice = lapperServers((path) => (path === "LFSServers.cfg" ? TWICE : null));
check("a file with a BOM, an ID that is there twice", twice.map(({ id, port }) => id + port).join(), "B2");
const [lost] = lapperServers((path) => (path === "LFSServers.cfg" ? CONFIG : null));
check("a server without its script: nothing is made up", JSON.stringify(lost.settings), '{"admin":{},"laptimes":{}}');
check("... and it is told", openOf(lost), /my\.ini has none.*LFSLapper\.lpr is not there/);

// ================= The language
const FLOOD = event("OnFlood", KICK);
check("a setting", admin(`${FLOOD}$MaxFloodLines = 7; # lines`).FLOOD_LINES, "7");
check("commented out", admin(`${FLOOD}#$MaxFloodLines = 7;`).FLOOD_LINES, "4");
check("... in a block, with another in it", admin(`${FLOOD}/* # " \n/* */ $MaxFloodLines = 7; */`).FLOOD_LINES, "4");
check("the last one counts, in any case", admin(`${FLOOD}$MaxFloodLines = 7;$maxfloodlines=8;`).FLOOD_LINES, "8");
const INCLUDED = { "night/includes/a.lpr": 'include("./b.lpr");', "night/includes/b.lpr": "$MaxFloodLines = 9;" };
const including = import1(`${FLOOD}include( "./includes/a.lpr" );`, INCLUDED);
check("an included file, from the folder of the one that names it", including.settings.admin.FLOOD_LINES, "9");
check("a file of the user's own is told", openOf(including), /includes\/a\.lpr: not one LFSLapper starts with/);
const BACK = { "night/includes/a.lpr": 'include(".\\b.lpr");', "night/includes/b.lpr": "$MaxFloodLines = 9;" };
check("... with backslashes", admin(`${FLOOD}include(".\\includes\\a.lpr");`, BACK).FLOOD_LINES, "9");
const PASTED = { "night/kick.lpr": KICK };
check("... inside an event", admin(`Event OnFlood( $u )\ninclude("./kick.lpr");\nEndEvent`, PASTED).SENT_AWAY, "kick");
check("... none in a comment", openOf(import1('/*\ninclude("./kick.lpr");\ninclude("./no.lpr");\n*/', PASTED)), "");
check("one that is not there", openOf(import1('include("./no.lpr");')), "no.lpr: it is not there");
check("LFSLapper's own are not", openOf(import1('include("./includes/utils.lpr");', { "night/includes/utils.lpr": "" })), "");
const unsure = import1(`${FLOOD}IF( $x == 1 ) THEN\n$MaxFloodLines = 7;\nENDIF`);
check("inside an IF: not certain", unsure.settings.admin.FLOOD_LINES, undefined);
check("... and it is told", openOf(unsure), /chat: \$MaxFloodLines: known only as LFSLapper runs/);
check("... what is here stays", "BAD_WORDS" in unsure.settings.admin, false);
const made = import1(`${event("OnFlood", 'cmdLFS( $way . " " . $user );')}`);
check("so is a command made as it runs", openOf(made), /a command of OnFlood: known only as LFSLapper runs/);
check("texts joined", admin(`${event("OnSwearWords2", SPEC)}$SwearWordsList = "darn," . "heck";`).BAD_WORDS, "darn, heck");

// ================= The rules
check("an idle event without a command", admin(event("OnIdle2", 'privMsg("wake up");')).IDLE_TIME, "0");
const IDLE = event("OnIdle2", 'UserGroupFromFile( "idle", "./idle.txt" );', SPEC);
const idle = admin(`${IDLE}$OnIdleTimeout2 = 90;$IdleExclude = "Ann,bob";`, { "night/idle.txt": "carl,dora\r\n\r\nemil" });
check("idle drivers, those spared in a file too", `${idle.IDLE_TIME} ${idle.IDLE_SPARED}`, "90 Ann, bob, carl, dora, emil");
const SWEAR = `${event("OnSwearWords2", SPEC)}$SwearWordsList = "&./words.txt";$SwearWordsMax = 3;`;
const chat = import1(FLOOD + SWEAR, { "night/words.txt": "darn\nheck\n" });
check("bad words of a file", chat.settings.admin.BAD_WORDS, "darn, heck");
check("the third one sends away: two warnings", chat.settings.admin.WARNINGS, "2");
check("kicked for one, spectated for the other: the milder", chat.settings.admin.SENT_AWAY, "spectate");
check("... which is told", chat.taken.map(({ note }) => note).join(), /spectate for both/);
check("admins, who are spared here, too", chat.taken.map(({ note }) => note).join(), /Admins are spared here/);
check("... not told where nobody is sent away", import1("").taken.some(({ note }) => /Admins are spared here/.test(note)), false);
check("a flood alone: kicked at once", Object.values(admin(FLOOD)).join(), "0,4,0,kick");
const quick = import1(`${FLOOD}$MaxFloodLinesTime = 1000;`);
check("lines counted in another time: not guessed", quick.settings.admin.FLOOD_LINES, "0");
check("... but told", openOf(quick), /each within 1000 ms, and here so many in 5 s: choose FLOOD_LINES/);
const slap = import1(event("OnFlood", 'cmdLFS( "/p_dt " . $u );'));
check("a penalty where admin has none", openOf(slap), /gives a penalty for it \(OnFlood\)/);
const early = import1(event("OnIdle1", SPEC));
check("a command no rule has looked at", openOf(early), /^Event onidle1: it gives \/spec:/);
const votes = admin('$VoteRestart = 66;$VoteEnd = 0;$InRaceLapsVoteMinMax = "2-5";');
check("votes, half of the drivers at most", `${votes.VOTE_RESTART} ${votes.VOTE_END} ${votes.VOTE_QUALIFY}`, "50 1 undefined");
check("... from a lap to a lap, that one too", `${votes.VOTE_FROM} ${votes.VOTE_LAPS}`, "2 6");
const TURN = '$EnableRotation = true;$RotateTracks = "SO6R,bl1";$RotateCars = "XFG+UF1,TBO";$RotateEveryNbRaces = 2;';
const turn = admin(`$AutoRestartRaceSec = 45;${TURN}`);
check("tracks and cars in turn", `${turn.NEXT_RACE} ${turn.TRACKS} ${turn.CARS} ${turn.TRACK_RACES}`, "45 SO6R, BL1 XFG+UF1, TBO 2");
check("... not without races by themselves, as there", openOf(import1(TURN)), /which is 0/);
const uneven = import1(`$AutoRestartRaceSec = 45;${TURN.replace("bl1", "XX1")}`);
check("... none when one cannot be taken: the others would go with other cars", uneven.settings.admin.TRACKS, null);
check("... which is told, the race comes all the same", `${uneven.settings.admin.NEXT_RACE} ${openOf(uneven)}`, /^45 .*XX1 cannot be taken/);
const LOW = event("OnToLowHandicap", SPEC);
const HAND = '$HandicapCars = "XRT:50:10,FXO:20";$HandicapCarsTracks = "XRT/AS1:60:5";$HandicapUsers = "@bob:20:10,ann:500:3";';
check("handicaps", admin(LOW + HAND).HANDICAPS, "XRT:50:10, FXO:20:0, XRT/AS1:60:5, @bob:20:10");
check("... one that is too heavy is told", openOf(import1(LOW + HAND)), /@ann:500:3 cannot be taken/);
check("... that nobody is held to", `${admin(HAND).HANDICAPS} ${openOf(import1(HAND))}`, /^undefined .*only tells the driver/);
check("... taken out there: the project's own again", import1(LOW).settings.admin.HANDICAPS, null);
const AUTH = '$Auth1 = "Bronze,XFG:BL1:1.45.5 | XRT:SO4:1.20.20";$Auth2 = "Silver,XFG:BL1:1.40.00&XRT:SO4:1.20.20";';
const levels = "Bronze = XFG:BL1:1:45.05, XRT:SO4:1:20.20; Silver = XFG:BL1:1:40.00 + XRT:SO4:1:20.20";
check("licences, 5 there are hundredths", admin(AUTH).LEVELS, levels);
check("... asked of nobody", admin(AUTH).ENTRY, undefined);
const ASKED = `${AUTH}$AuthAllowPlayer = "Auth2|@bob,Ann";$AuthMinPlayer = 8;`;
const OUT = event("OnAuthNotAllowed", SPEC);
const entry = admin(OUT + ASKED);
check("... asked for", `${entry.ENTRY} from ${entry.ENTRY_FROM}`, "Silver, @bob, @Ann from 8");
check("... whose event sends nobody away", `${admin(ASKED).ENTRY} ${openOf(import1(ASKED))}`, /^undefined .*only tells the driver/);
const half = import1((OUT + ASKED).replace("1.40.00", "1.40"));
check("... one that cannot be read: nobody is kept out by the rest", half.settings.admin.ENTRY, null);
check("... and both are told", openOf(half), /\$Auth2: XFG:BL1:1\.40 cannot be taken.*asks for Auth2: choose ENTRY/);
const PENALTY = 'Sub Punish( $userName )\ncmdLFS( "/p_30 " . $userName );\ncmdLFS( "/p_dt " . $userName );\nEndSub\n';
const resets = admin(`${PENALTY}${event("OnCarReset", "privdelayedcommand( 4, Punish);")}$MaxCarResets = 5;`);
check("a penalty for each reset, by a sub called later", `${resets.RESETS} ${resets.PENALTY}`, "0 drive-through");
const both = `${event("OnCarReset", 'cmdLFS("/p_dt " . $u);')}${event("OnMaxCarResets", SPEC)}$MaxCarResets = 5;`;
check("... another one from the fifth on is told", openOf(import1(both)), /the reset number 5 brings "spectate" there/);
const last = admin(`${event("OnCarReset", 'globalMsg("reset");')}${event("OnMaxCarResets", SPEC)}$MaxCarResets = 5;`);
check("... for the fifth one alone", `${last.RESETS} ${last.PENALTY}`, "4 spectate");
const pit = admin(`${event("OnNotPitWindow", 'privMsg("no");')}$PitWindowStart = 3;$PitWindowStop = 10;`);
check("a pit window that is only told of", `${pit.PIT_FROM} ${pit.PIT_TO} ${pit.PENALTY}`, "3 10 warning");
const lane = `${event("OnMaxFastDriveOnPit", KICK)}$MaxFastDriveOnPit = 2;`;
check("too fast in the pit lane", admin(lane).PIT_SPEEDING, "1");
check("... whose command is commented out", admin(lane.replace("cmdLFS", "#cmdLFS")).PIT_SPEEDING, undefined);
const FLAGS = '$Mouse = "N";$Shifter = "y";$KbNoHelp = "N";$KbStabilised = "N";$HelpBrake = "*";';
check("controls", admin(event("OnNotMatchFlags", SPEC) + FLAGS).CONTROLS, "+shifter, -mouse, -keyboard");
check("... which are only told of", openOf(import1(FLAGS)), /nobody is sent away/);
check("the grid", admin('$ReorderGrid = "PB";').GRID, "best laps first");
const groups = admin('$QualUsers = "@DefGroup:5:6:2,Ann,bob:XFR";');
check("qualifying groups", `${groups.GROUP_SIZE} ${groups.GROUP_LEAST} ${groups.GROUP_USERS}`, "6 2 Ann, bob");
const inFile = admin('$QualUsers = "&./q.txt";', { "night/q.txt": "@DefGroup;5;6;2\nAnn\nbob" });
check("... of a file, with ; too", `${inFile.GROUP_SIZE} ${inFile.GROUP_LEAST} ${inFile.GROUP_USERS}`, "6 2 Ann, bob");
check("AI drivers", admin("$DisableAI = 1;").AI_DRIVERS, "false");
check("the gap at a split", import1("$ShowSplitPB = false;").settings.laptimes.SPLIT_TIME, "0");
const CLOCK = `Sub Go()\ncmdLFS("/restart");\nEndSub\nSub Hello()\nglobalRcm("hello");\nEndSub\nEvent OnLapperStart()
RegisterScheduleAction( "0 5 21 5 * * *", Go );RegisterScheduleAction( "mine", "0 30 9 * * * *", Go );
RegisterScheduleAction( "0 0 0 * * * *", Hello );RegisterScheduleAction( "0 0 0 * 1 1 *", Go );
RegisterScheduleAction( "0 0 20 0 22 * *", Go );RegisterScheduleAction( "0 0 0 * 1 1 2027", Go );\nEndEvent\n`;
const CLOCKED = "Fri 21:05 /restart; 9:30 /restart; 1st Jan 0:00 /restart; Sun 22nd 20:00 /restart";
check("commands by the clock, on days of the week, the month and the year", admin(CLOCK).DAILY, CLOCKED);
check("... another action, one year alone", openOf(import1(CLOCK)), /^Commands by the clock: Hello at .* Go at "0 0 0 \* 1 1 2027/);
const dates = [2, 3, 4, 11, 12, 13, 21, 23, 30, 31].map((date) => CLOCK.replace("* 1 1 *", `* ${date} * *`));
check("... the days' endings", dates.map((text) => admin(text).DAILY.split("; ")[2].split(" ")[0]).join(), "2nd,3rd,4th,11th,12th,13th,21st,23rd,30th,31st");
check("an event of its own", openOf(import1(event("OnAngleVelocity", KICK))), /onanglevelocity: it gives \/kick:/);
const slow = `${event("OnMaxAllowedLapTime2", SPEC)}$MaxAllowedLapTime2 = 150;`;
check("what the user has to choose", openOf(import1(slow)), /SLOW_LAP/);

// ================= The guide names them all
const guide = readFile("../Demos/LfsUIStudio/FromLapper.md").toLowerCase();
const names = RULES.flatMap(({ from }) => Object.keys(from)).filter((name) => !/^Auth\d/.test(name));
const decided = RULES.map(({ project = "admin", sets = "" }) => [project, sets.split(" ").filter(Boolean)]);
const unknown = decided.flatMap(([project, sets]) => sets.filter((name) => !PROJECTS[project].has(name)));
check("each rule decides on settings there are", unknown.join(" "), "");
check("FromLapper.md has each setting", names.filter((name) => !guide.includes(name.toLowerCase())).join(" "), "");
