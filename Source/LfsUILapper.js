// What a server has set in LFSLapper, as settings of LfsUI's projects: lapperServers. LfsUILapper.pas runs it, linked into
// LfsUI Runner by LfsUILapper.rc. Files are read by the function it is given, nothing is written.
// It goes by what LFSLapper 8.0.0.2 does, not by the settings alone: one whose event gives LFS no command (as it comes, some
// are commented out) keeps nobody from anything. What cannot come along, or is not certain, is told.

// ---- LFSLapper's script language
const pathOf = (path) => path.replace(/\\/g, "/");
const folderOf = (path) => path.slice(0, path.lastIndexOf("/") + 1);
const joined = (folder, path) =>
  /^([a-z]:|\/)/i.test(pathOf(path)) ? pathOf(path) : folder + pathOf(path).replace(/^(\.\/)+/, "");

// Before what an included file has, and in the place of one that is not there
const FILE = "FILE__";
const NO_FILE = "NO_FILE__";

// The text of a script with those it includes in the place of the lines that name them, wherever these are, each from the
// folder of the file with the line
function lapperSource(read, path, within = []) {
  const source = within.includes(path) ? null : read(path);
  if (source === null) return `${NO_FILE} "${path}"`;
  const lines = source.split(/\r?\n/).map((line) => {
    const [, name] = /^\s*include[^"]*"([^"]*)"/i.exec(line) ?? [];
    return name === undefined ? line : lapperSource(read, joined(folderOf(path), name), [...within, path]);
  });
  return [`${FILE} "${path}"`, ...lines].join("\n");
}

// The tokens of a script, without comments: # to the end of the line, and /* */, which can be in each other. A text ends
// in its line, and can have \" in it
function lapperTokens(source) {
  const token = /\/\*|#[^\n]*|"(?:\\"|[^"\n])*"|\$\w+|[=!<>]=|\d+(?:\.\d+)?|\w+|[^\s\w]/g;
  const comment = /\/\*|\*\//g;
  const tokens = [];
  for (let found; (found = token.exec(source)); ) {
    const [text] = found;
    if (text === "/*") {
      comment.lastIndex = token.lastIndex;
      for (let depth = 1; depth > 0; ) {
        const mark = comment.exec(source);
        if (!mark) return tokens;
        depth += mark[0] === "/*" ? 1 : -1;
      }
      token.lastIndex = comment.lastIndex;
    } else if (text[0] !== "#") tokens.push(text);
  }
  return tokens;
}

const isText = (token) => token?.[0] === '"';
const textOf = (token) => token.slice(1, -1);

// The value of what is written behind a =, undefined for one that is only known as it runs
function lapperValue(tokens) {
  const [first, second] = tokens;
  if (tokens.length === 2 && first === "-" && /^\d/.test(second)) return -Number(second);
  if (tokens.length === 1 && /^(true|false)$/i.test(first)) return first.toLowerCase() === "true";
  if (tokens.length === 1 && /^\d/.test(first)) return Number(first);
  // Texts joined by a point
  const isJoined = tokens.length % 2 === 1 && tokens.every((one, i) => (i % 2 ? one === "." : isText(one)));
  return isJoined ? tokens.filter(isText).map(textOf).join("") : undefined;
}

// The word a block of these ends with
const BLOCKS = { event: "endevent", catchevent: "endevent", sub: "endsub", lang: "endlang" };

// A script: its settings by their names in small letters, the last one counting, undefined inside an IF; the tokens of its
// events and subs; its files, and those that are not there
function lapperScript(read, path) {
  const script = { settings: new Map(), events: new Map(), subs: new Map(), files: [], missing: [] };
  const tokens = [];
  const marked = lapperTokens(lapperSource(read, path));
  for (let i = 0; i < marked.length; i++)
    if (marked[i] === FILE) script.files.push(textOf(marked[++i]));
    else if (marked[i] === NO_FILE) script.missing.push(textOf(marked[++i]));
    else tokens.push(marked[i]);

  let depth = 0;
  let i = 0;
  // The tokens behind the next two, up to the word end, where i is then
  const upTo = (end) => {
    const from = i + 2;
    while (++i < tokens.length && tokens[i].toLowerCase() !== end);
    return tokens.slice(from, i);
  };
  for (; i < tokens.length; i++) {
    const name = tokens[i];
    const word = name.toLowerCase();
    const next = tokens[i + 1]?.toLowerCase();
    if (Object.hasOwn(BLOCKS, word)) {
      const parts = word === "sub" ? script.subs : script.events;
      const body = upTo(BLOCKS[word]);
      if (word !== "lang") parts.set(next, [...(parts.get(next) ?? []), ...body]);
    } else if (word === "if") depth++;
    else if (word === "endif") depth--;
    else if (word[0] === "$" && next === "=") {
      const value = lapperValue(upTo(";"));
      script.settings.set(word.slice(1), { name, value: depth > 0 ? undefined : value });
    }
  }
  return script;
}

// The commands these tokens, and the subs they name, give LFS, each as far as it is written out: "/spec ". UNKNOWN: one that
// begins with something else than a text
const UNKNOWN = "?";
function lapperCommands(script, tokens = [], seen = new Set()) {
  return tokens.flatMap((token, i) => {
    const word = token.toLowerCase();
    if (word === "cmdlfs") return [isText(tokens[i + 2]) ? textOf(tokens[i + 2]) : UNKNOWN];
    if (!script.subs.has(word) || seen.has(word)) return [];
    seen.add(word);
    return lapperCommands(script, script.subs.get(word), seen);
  });
}

// ---- What becomes of its settings
const CAR = "(?:[A-Z][A-Z0-9]{2}|[0-9A-F]{6})";
const TRACK = "(?:BL|SO|FE|AU|KY|WE|AS|RO|LA)\\d{1,2}[RXY]?";
const fits = (pattern, text) => new RegExp(`^${pattern}$`).test(text);
const fieldsOf = (text, mark) =>
  String(text)
    .split(mark)
    .map((part) => part.trim());
const partsOf = (text, mark = ",") => fieldsOf(text, mark).filter(Boolean);
const within = (value, least, most) => Math.min(Math.max(Math.round(Number(value) || 0), least), most);

// How hard a command is, 0 for one that is no punishment, and what admin calls it
const HARD = [/^\/p_dt\b/i, /^\/p_(30|45|sg)\b/i, /^\/spec\b/i, /^\/(kick|ban)\b/i];
const PENALTIES = ["warning", "drive-through", "30 seconds", "spectate", "spectate"];
const DRIVE_THROUGH = 1;
const SPECTATE = 3; // from here on the driver is sent away
const hardest = (commands) => Math.max(0, ...commands.map((text) => HARD.findIndex((one) => one.test(text)) + 1));

// 1.45.5 is 1 minute, 45 seconds and 5 hundredths there; null for what is no time
function lapTime(text) {
  const [minutes, seconds, hundredths] = text.trim().split(".").map(Number);
  const time = minutes * 6000 + seconds * 100 + hundredths;
  if (!Number.isInteger(time)) return null;
  const two = (value) => String(Math.floor(value)).padStart(2, "0");
  return `${Math.floor(time / 6000)}:${two((time % 6000) / 100)}.${two(time % 100)}`;
}

// The levels of $Auth1 to $Auth10: "Bronze,XFG:BL1:1.45.00 & XRT:SO4:1.20.20 | FBM:BL1:1.30.00", all laps of a way, any of
// the ways. Each { key, name, laps }, but those that cannot be read, which are told
function levelsOf(auths, tell) {
  return Object.entries(auths).flatMap(([key, text]) => {
    if (!text) return [];
    const [label, ways] = text.includes(",") ? text.split(",") : [key.slice(4), text];
    const wrong = [];
    const laps = partsOf(ways, "|").map((way) =>
      partsOf(way, "&")
        .map((lap) => {
          const [car = "", track = "", time = ""] = fieldsOf(lap.toUpperCase(), ":");
          if (!fits(CAR, car) || !fits(TRACK, track) || !lapTime(time)) wrong.push(lap);
          return `${car}:${track}:${lapTime(time)}`;
        })
        .join(" + "),
    );
    if (wrong.length) tell(`$${key}: ${wrong.join(", ")} cannot be taken`);
    if (wrong.length || !laps.length) return [];
    return [{ key: key.toLowerCase(), name: label.replace(/[;=,+@]/g, " ").trim(), laps }];
  });
}

const ONLY_TOLD = "LFSLapper only tells the driver: nobody is sent away for it";
const NOBODY_AWAY = "LFSLapper sends nobody away for it";
const choose = (why, name) => `${why}: choose ${name} in the settings of admin`;

// Each rule: the settings it goes by (from), with the values LFSLapper has without them, and the events whose commands it
// looks at; those of the project (admin, if it names none) it decides on (sets), which are the project's own again when it does
// not make them; and make, which gives them, only called when all it goes by is certain.
// What make gets beside the values: note(text) for the row, tell(why) for what does not come along; acts(event), the
// commands of one of its events, and away(event), how hard the one is that sends a driver away, 0 for none; list(text), the
// entries of a list in the setting or in the file it names; script
const RULES = [
  {
    what: "Idle drivers",
    from: { OnIdleTimeout2: 120, IdleExclude: "" },
    events: "OnIdle2",
    sets: "IDLE_TIME IDLE_SPARED",
    make({ OnIdleTimeout2, IdleExclude }, { away, list, note, script }) {
      if (!away("OnIdle2")) {
        note(NOBODY_AWAY);
        return { IDLE_TIME: 0 };
      }
      // UserGroupFromFile("idleExempt", "./idleexempt.txt")
      const body = script.events.get("onidle2");
      const at = body.findIndex((token) => token.toLowerCase() === "usergroupfromfile");
      const inFile = at >= 0 && isText(body[at + 4]) ? list(`&${textOf(body[at + 4])}`) : [];
      note("The host and admins are spared too");
      return { IDLE_TIME: within(OnIdleTimeout2, 1, 3600), IDLE_SPARED: [...partsOf(IdleExclude), ...inFile].join(", ") };
    },
  },
  {
    what: "Floods and bad words in the chat",
    from: { MaxFloodLines: 4, MaxFloodLinesTime: 5000, SwearWordsList: "", SwearWordsMax: 2 },
    events: "OnFlood OnSwearWords2",
    sets: "FLOOD_LINES BAD_WORDS WARNINGS SENT_AWAY",
    make({ MaxFloodLines, MaxFloodLinesTime, SwearWordsList, SwearWordsMax }, { away, list, note, tell }) {
      const made = { FLOOD_LINES: 0 };
      const ways = [];
      const flood = away("OnFlood");
      const swearing = away("OnSwearWords2");
      // admin counts the lines of 5 seconds, LFSLapper those that follow each other within the time
      if (flood && MaxFloodLinesTime < 5000) {
        tell(choose(`a flood is more than ${MaxFloodLines} lines there, each within ${MaxFloodLinesTime} ms, and here so many in 5 s`, "FLOOD_LINES"));
      } else if (flood) {
        Object.assign(made, { FLOOD_LINES: within(MaxFloodLines, 1, 50), WARNINGS: 0 });
        ways.push(flood);
      }
      const words = swearing ? list(SwearWordsList) : [];
      if (words.length) {
        if (ways.length) note("A flood is warned of as often as bad words are");
        Object.assign(made, { BAD_WORDS: words.join(", "), WARNINGS: within(SwearWordsMax - 1, 0, 20) });
        ways.push(swearing);
      }
      if (!ways.length) note(NOBODY_AWAY);
      else {
        made.SENT_AWAY = ways.includes(SPECTATE) ? "spectate" : "kick";
        note("Admins are spared here, LFSLapper sends them away too");
      }
      if (new Set(ways).size > 1) note("LFSLapper kicks for one and spectates for the other: here it is to spectate for both");
      return made;
    },
  },
  {
    what: "Votes",
    from: { VoteRestart: -1, VoteQualify: -1, VoteEnd: -1, InRaceLapsVoteMinMax: "-" },
    sets: "VOTE_RESTART VOTE_QUALIFY VOTE_END VOTE_FROM VOTE_LAPS",
    make({ InRaceLapsVoteMinMax, ...shares }, { note, tell }) {
      const names = { VoteRestart: "VOTE_RESTART", VoteQualify: "VOTE_QUALIFY", VoteEnd: "VOTE_END" };
      const made = {};
      for (const [name, share] of Object.entries(shares)) if (share >= 0) made[names[name]] = within(share, 1, 50);
      if (Object.values(shares).some((share) => share > 50)) note("LFS itself decides at more than half: 50 %");
      const [from = "", to = ""] = fieldsOf(InRaceLapsVoteMinMax || "-", "-");
      if (to === "0") tell("no votes at all in a race: LFS has that itself, /vote no");
      else if (to) made.VOTE_LAPS = within(Number(to) + 1, 1, 1000);
      if (Number(from)) made.VOTE_FROM = within(from, 1, 1000);
      return made;
    },
  },
  {
    what: "The next race by itself, tracks and cars in turn",
    from: { AutoRestartRaceSec: 0, AutoRestartOnFirstFinished: false, EnableRotation: false, RotateTracks: "", RotateCars: "", RotateEveryNbRaces: 4 },
    sets: "NEXT_RACE TRACKS CARS TRACK_RACES",
    make({ AutoRestartRaceSec, AutoRestartOnFirstFinished, EnableRotation, RotateTracks, RotateCars, RotateEveryNbRaces }, { note, tell }) {
      if (!(AutoRestartRaceSec > 0)) {
        if (EnableRotation) tell("tracks in turn need $AutoRestartRaceSec, which is 0: LFSLapper changes nothing either");
        return {};
      }
      const made = { NEXT_RACE: within(AutoRestartRaceSec, 1, 600) };
      if (AutoRestartRaceSec > 600) note("600 seconds at most");
      if (AutoRestartOnFirstFinished) note("Counted from the last car home, or 3 minutes after the winner");
      if (!EnableRotation) return made;
      const [tracks, cars] = [RotateTracks, RotateCars].map((list) => partsOf(String(list).toUpperCase()));
      const wrong = [
        ...tracks.filter((entry) => !fits(TRACK, entry)),
        ...cars.filter((entry) => !fits("(?=.{3,57}$)[A-Z0-9]{3,4}([+-][A-Z0-9]{3,4})*", entry)),
      ];
      // Both lists go on together: without one entry each track behind it would have other cars
      if (wrong.length) tell(choose(`${wrong.join(", ")} cannot be taken`, "TRACKS, CARS and MODS"));
      else Object.assign(made, { TRACKS: tracks.join(", "), CARS: cars.join(", "), TRACK_RACES: within(RotateEveryNbRaces, 1, 100) });
      return made;
    },
  },
  {
    what: "Handicaps",
    from: { HandicapCars: "", HandicapCarsTracks: "", HandicapUsers: "" },
    events: "OnToLowHandicap",
    sets: "HANDICAPS",
    make({ HandicapCars, HandicapCarsTracks, HandicapUsers }, { away, list, note, tell }) {
      const isAsked = away("OnToLowHandicap");
      const right = [];
      const take = (entry, pattern) => {
        const [whose, mass, restriction] = fieldsOf(entry, ":");
        const [kg, percent] = [parseInt(mass) || 0, parseInt(restriction) || 0];
        const isRight = fits(pattern, whose) && kg >= 0 && kg <= 200 && percent >= 0 && percent <= 50;
        if (isRight) right.push(`${whose}:${kg}:${percent}`);
        else tell(`${entry} cannot be taken`);
      };
      for (const entry of partsOf(HandicapCars)) take(entry.toUpperCase(), CAR);
      for (const entry of partsOf(HandicapCarsTracks)) take(entry.toUpperCase(), `${CAR}/${TRACK}`);
      for (const entry of list(HandicapUsers)) take(`@${entry}`, "@.+");
      if (!right.length) return {};
      if (!isAsked) return tell(ONLY_TOLD);
      note("Given to the driver, not asked for");
      return { HANDICAPS: right.join(", ") };
    },
  },
  {
    what: "Licences, and a lap time asked for to join",
    from: {
      ...Object.fromEntries(Array.from({ length: 10 }, (_, i) => [`Auth${i + 1}`, ""])),
      AuthAllowPlayer: "All",
      AuthMinPlayer: 0,
    },
    events: "OnAuthNotAllowed",
    sets: "LEVELS ENTRY ENTRY_FROM",
    make({ AuthAllowPlayer, AuthMinPlayer, ...auths }, { away, note, tell }) {
      const isAsked = away("OnAuthNotAllowed");
      const levels = levelsOf(auths, tell);
      const made = levels.length ? { LEVELS: levels.map(({ name, laps }) => `${name} = ${laps.join(", ")}`).join("; ") } : {};
      if (/^\s*all\s*$/i.test(AuthAllowPlayer)) return made;
      const missing = [];
      const asked = partsOf(AuthAllowPlayer, "|").flatMap((part) => {
        if (part.startsWith("@")) return partsOf(part.slice(1)).map((user) => `@${user}`);
        const level = levels.find(({ key }) => key === part.toLowerCase());
        if (!level) missing.push(part);
        return level ? [level.name] : [];
      });
      if (missing.length) tell(choose(`$AuthAllowPlayer asks for ${missing.join(", ")}`, "ENTRY"));
      else if (!isAsked) tell(ONLY_TOLD);
      else {
        note("Who has a higher licence may drive too");
        Object.assign(made, { ENTRY: asked.join(", "), ENTRY_FROM: within(AuthMinPlayer, 0, 47) });
      }
      return made;
    },
  },
  {
    what: "Pit stops outside a window, car resets",
    from: { PitWindowStart: 0, PitWindowStop: 0, MaxCarResets: 0 },
    events: "OnNotPitWindow OnCarReset OnMaxCarResets",
    sets: "PIT_FROM PIT_TO RESETS PENALTY",
    make({ PitWindowStart, PitWindowStop, MaxCarResets }, { acts, tell }) {
      const made = {};
      const pit = hardest(acts("OnNotPitWindow"));
      const each = acts("OnCarReset");
      const beyond = hardest(acts("OnMaxCarResets"));
      const last = MaxCarResets > 0 ? beyond : 0;
      let way = null;
      if (PitWindowStop > 0) {
        Object.assign(made, { PIT_FROM: within(PitWindowStart, 0, 1000), PIT_TO: within(PitWindowStop, 1, 1000) });
        way = pit;
      }
      // Each reset has the first event, from the last one allowed on the second. A drive-through comes with 30 seconds for
      // the last lap, which admin gives by itself
      if (hardest(each)) {
        made.RESETS = 0;
        way = each.some((text) => HARD[0].test(text)) ? DRIVE_THROUGH : hardest(each);
        if (last && PENALTIES[last] !== PENALTIES[way]) tell(`the reset number ${MaxCarResets} brings "${PENALTIES[last]}" there: admin has one penalty for all`);
      } else if (last) {
        made.RESETS = within(MaxCarResets - 1, 0, 100);
        way = last;
      }
      if (way === null) return {};
      made.PENALTY = PENALTIES[way];
      if (PitWindowStop > 0 && PENALTIES[pit] !== made.PENALTY) tell(`a pit stop outside the window brings "${PENALTIES[pit]}" there: admin has one penalty for both`);
      return made;
    },
  },
  {
    what: "Too fast in the pit lane",
    from: { MaxFastDriveOnPit: 99999 },
    events: "OnMaxFastDriveOnPit",
    sets: "PIT_SPEEDING",
    make({ MaxFastDriveOnPit }, { away, note }) {
      if (!away("OnMaxFastDriveOnPit") || MaxFastDriveOnPit > 100) return {};
      note("Then to spectate");
      return { PIT_SPEEDING: within(MaxFastDriveOnPit - 1, 0, 100) };
    },
  },
  {
    what: "Controls asked for or not allowed",
    from: { SwapSide: "*", AutoGears: "*", Shifter: "*", HelpBrake: "*", AxisClutch: "*", AutoClutch: "*", Mouse: "*", KbNoHelp: "*", KbStabilised: "*", CustomView: "*" },
    events: "OnNotMatchFlags",
    sets: "CONTROLS",
    make(values, { away, tell }) {
      const isAsked = away("OnNotMatchFlags");
      const names = { AutoGears: "autoGears", Shifter: "shifter", HelpBrake: "brakeHelp", AxisClutch: "axisClutch", AutoClutch: "autoClutch", Mouse: "mouse", CustomView: "customView" };
      const sign = (name) => ({ Y: "+", N: "-" })[String(values[name]).toUpperCase()] ?? "";
      const controls = Object.keys(names).flatMap((name) => (sign(name) ? [sign(name) + names[name]] : []));
      const keyboards = sign("KbNoHelp") + sign("KbStabilised");
      if (keyboards === "--") controls.push("-keyboard");
      else if (keyboards) tell("$KbNoHelp, $KbStabilised: the two kinds of keyboard are one here");
      if (sign("SwapSide")) tell("$SwapSide: the side of the steering wheel is not looked at");
      if (!controls.length) return {};
      return isAsked ? { CONTROLS: controls.join(", ") } : tell(ONLY_TOLD);
    },
  },
  {
    what: "The order of the grid",
    from: { ReorderGrid: "LFS" },
    sets: "GRID",
    make({ ReorderGrid }, { note, tell }) {
      const order = String(ReorderGrid).toUpperCase();
      if (order === "LFS") return {};
      if (order !== "PB") return tell(choose("by the world records there is none", "GRID"));
      note("LFSLapper 8.0.0.2 reads it, but gives LFS no order");
      return { GRID: "best laps first" };
    },
  },
  {
    what: "Qualifying groups",
    from: { QualUsers: "" },
    sets: "GROUP_SIZE GROUP_LEAST GROUP_USERS",
    make({ QualUsers }, { list, note }) {
      const users = list(QualUsers);
      const scheme = users.find((user) => user.includes("DefGroup"));
      // DefGroup:5:6:2, the most groups, drivers in one, least in the last; in a file with ; too
      const [, , size, least] = scheme?.replace(/;/g, ":").split(":") ?? [];
      if (!(size > 0)) return {};
      note("Any number of groups. An admin begins with /i group 1");
      const names = users.filter((user) => user !== scheme).map((user) => user.split(":")[0]);
      return { GROUP_SIZE: within(size, 1, 47), GROUP_LEAST: within(least, 1, 47), GROUP_USERS: names.join(", ") };
    },
  },
  {
    what: "AI drivers",
    from: { DisableAI: -1 },
    sets: "AI_DRIVERS",
    make: ({ DisableAI }) => (DisableAI > 0 ? { AI_DRIVERS: false } : {}),
  },
  {
    what: "Commands by the clock",
    from: {},
    sets: "DAILY",
    make(values, { script, tell }) {
      const lines = clockLines(script, tell);
      return lines.length ? { DAILY: lines.join("; ") } : {};
    },
  },
  {
    what: "The gap to the best lap at a split",
    from: { ShowSplitPB: true },
    project: "laptimes",
    sets: "SPLIT_TIME",
    make: ({ ShowSplitPB }) => (ShowSplitPB === false ? { SPLIT_TIME: 0 } : {}),
  },
  // ---- What the user has to do
  {
    what: "Drivers who are too slow",
    from: { MaxAllowedLapTime2: -1 },
    events: "OnMaxAllowedLapTime2",
    make({ MaxAllowedLapTime2 }, { away, tell }) {
      if (away("OnMaxAllowedLapTime2") && MaxAllowedLapTime2 > 0)
        tell(choose("LFSLapper goes by the times of trackInfo.cfg, admin by the record on the track", "SLOW_LAP, such as 150 %,"));
    },
  },
  ...Object.entries({
    adminEmail: ["A mail when it fails", "LfsUI Runner writes to a Discord channel or a phone: Tell errors at, in the server list"],
    FtpServer: ["Files sent by FTP", "LfsUI has none"],
    DiscordToken: ["Discord", "add the project discord, whose settings take the same bot"],
    RestAPIClientID: ["LFS's list of mods", "add the project mods, whose settings take the same ID and secret"],
    PubStatIdk: ["LFS World", "the settings of laptimes take the same key"],
  }).map(([name, [what, why]]) => ({ what, from: { [name]: "" }, make: (values, { tell }) => values[name] && tell(why) })),
];

const eventsOf = ({ events = "" }) => partsOf(events, " ");
// The events a rule has looked at; those of lines typed, among them the commands of admins, and the start, whose actions by
// the clock are a rule
const LOOKED = new Set(["onmso", "onlapperstart", ...RULES.flatMap(eventsOf).map((event) => event.toLowerCase())]);

const WEEKDAYS = "Sun Mon Tue Wed Thu Fri Sat".split(" ");
const MONTHS = "Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec".split(" ");
const ordinal = (n) => n + ((n - (n % 10)) % 100 === 10 ? "th" : ([, "st", "nd", "rd"][n % 10] ?? "th"));

// RegisterScheduleAction("0 30 21 5 * * *", Sub), an ID before it if wanted, as lines of DAILY. The time is second, minute,
// hour, day of the week, day, month, year
function clockLines(script, tell) {
  const body = script.events.get("onlapperstart") ?? [];
  return body.flatMap((token, i) => {
    if (token.toLowerCase() !== "registerscheduleaction") return [];
    const given = body.slice(i + 2, body.indexOf(")", i)).filter((one) => one !== ",");
    const [when, sub] = given.slice(-2).map((one) => (isText(one) ? textOf(one) : one));
    const [, minute, hour, weekday, date, month, year] = when.match(/\d+|\*/g) ?? [];
    const tokens = script.subs.get(sub?.toLowerCase()) ?? [];
    const commands = lapperCommands(script, tokens);
    // Nothing but commands, each written out whole
    const isPlain = !tokens.includes(".") && tokens.every((one) => !/^[a-z_]\w*$/i.test(one) || one.toLowerCase() === "cmdlfs");
    const isDaily = fits("\\d+", minute) && fits("\\d+", hour) && year === "*";
    if (!commands.length || !isPlain || !isDaily || commands.some((text) => text.includes(";") || text === UNKNOWN)) {
      tell(`${sub} at "${when}": DAILY of admin takes commands at a time of the day, on days of the week, the month or the year`);
      return [];
    }
    // All of them have to fit, there and here
    const days = [
      weekday !== "*" && WEEKDAYS[weekday % 7],
      date !== "*" && ordinal(Number(date)),
      month !== "*" && MONTHS[(month - 1) % 12],
    ].filter(Boolean);
    return commands.map((command) => [...days, `${hour}:${minute.padStart(2, "0")}`, command.trim()].join(" "));
  });
}

// The files LFSLapper's own configuration consists of as it comes: any other one was added
const SHIPPED = new Set([
  ..."consts addonsused utils myinc drifttop layoutlist safetycar ctrack guiconfig file_system usertop".split(" "),
  ..."cif info_tops info_who config_membership config_handicaps help_general help_admin help_stats help_custom"
    .split(" ")
    .map((name) => `cif/${name}`),
]);
const FOR_ASSISTANT = "the AI assistant of LfsUI Studio can make a project of it";

// ---- A server
// The keys of the .ini, as LFSLapper takes them: $password = "...";
function iniOf(text) {
  const keys = {};
  for (const line of text.split(/\r?\n/)) {
    const [key, value] = line.split("=");
    if (line[0] !== "#" && value !== undefined) keys[key.trim().toLowerCase()] = value.replace(/[;"]/g, " ").trim();
  }
  return keys;
}

// A rule applied to the script of a server
function applyRule(server, rule, { read, folder, script }) {
  const { what, project = "admin", from, sets = "", make } = rule;
  const given = Object.keys(from).flatMap((name) => {
    const set = script.settings.get(name.toLowerCase());
    return set ? [{ ...set, key: name }] : [];
  });
  const commands = new Map(eventsOf(rule).map((event) => [event, lapperCommands(script, script.events.get(event.toLowerCase()))]));

  // Nothing is made of what is only known as it runs, and what is here stays
  const unknown = [
    ...given.filter(({ value }) => value === undefined).map(({ name }) => name),
    ...eventsOf(rule).filter((event) => commands.get(event).includes(UNKNOWN)).map((event) => `a command of ${event}`),
  ];
  if (unknown.length) return void server.open.push({ what, why: `${unknown.join(", ")}: known only as LFSLapper runs` });

  const notes = [];
  const tell = (why) => void server.open.push({ what, why });
  const acts = (event) => commands.get(event);
  const made = make({ ...from, ...Object.fromEntries(given.map(({ key, value }) => [key, value])) }, {
    script,
    tell,
    acts,
    note: (text) => notes.push(text),
    away(event) {
      const way = hardest(acts(event));
      if (way && way < SPECTATE) tell(`LFSLapper gives a penalty for it (${event}), admin can only send away`);
      return way < SPECTATE ? 0 : way;
    },
    list(text) {
      if (!String(text).startsWith("&")) return partsOf(String(text).replace(/^@/, ""));
      const file = read(joined(folder, text.slice(1)));
      if (file === null) tell(`its file ${text.slice(1)} is not there`);
      return partsOf((file ?? "").replace(/\r?\n/g, ","));
    },
  });
  const own = server.settings[project];
  for (const name of partsOf(sets, " ")) own[name] = null;
  const rows = Object.entries(made ?? {});
  for (const [name, value] of rows) own[name] = String(value);
  if (!rows.length) return;
  // Those set to something else than LFSLapper has without them, if there are any
  const others = given.filter(({ key, value }) => value !== from[key]);
  const shown = (others.length ? others : given).map(({ name, value }) => `${name} = ${typeof value === "string" ? `"${value}"` : value}`);
  const to = rows.map(([name, value]) => `${name} = ${value === "" ? '""' : value}`).join(", ");
  server.taken.push({ what, from: shown.join(", "), to, note: notes.join(". ") });
}

function serverOf(read, [id, , address, port, workDir, ini]) {
  const folder = joined("", `${(workDir || ".").replace(/[\\/]+$/, "")}/`);
  const server = { id, address, port: Number(port), password: "", records: "", settings: { admin: {}, laptimes: {} }, taken: [], open: [] };
  const tell = (what, why) => server.open.push({ what, why });
  const { $password = "", $configfile } = iniOf(read(folder + ini) ?? "");
  server.password = $password;
  if (!$password) tell("The admin password", `${ini || "its .ini"} has none: enter it in the server list`);

  const main = joined(folder, $configfile || "LFSLapper.lpr");
  const script = lapperScript(read, main);
  if (script.missing.includes(main)) {
    tell("All settings", `${main} is not there`);
    return server;
  }
  for (const file of script.missing) tell(file.slice(folder.length), "it is not there");

  for (const rule of RULES) applyRule(server, rule, { read, folder, script });
  for (const [event, tokens] of script.events) {
    const commands = LOOKED.has(event) ? [] : lapperCommands(script, tokens);
    if (hardest(commands)) tell(`Event ${event}`, `it gives ${[...new Set(commands.map((text) => text.trim()))].join(", ")}: ${FOR_ASSISTANT}`);
  }
  for (const path of script.files) {
    const file = path.slice(folder.length);
    if (path !== main && !SHIPPED.has(file.toLowerCase().replace(/^includes\/|\.lpr$/g, "")))
      tell(file, `not one LFSLapper starts with: ${FOR_ASSISTANT}`);
  }
  server.records = `${joined(folder, String(script.settings.get("gripdatabase")?.value ?? "./Databases/PBgrip"))}.dbs`;
  return server;
}

// The servers of LFSServers.cfg, each { id, address, port, password, records, settings: { admin, laptimes }, taken, open }:
// its settings as texts, null for the project's own again; what comes along (what, from, to, note) and what does not (what,
// why); records is the file of its laps. read(path): the text of a file from LFSLapper's folder on, null for none
function lapperServers(read) {
  const readText = (path) => read(path)?.replace(/^\ufeff/, "") ?? null;
  const lines = (readText("LFSServers.cfg") ?? "")
    .split(/\r?\n/)
    .filter((line) => line.trim() && !/^(#|remoteport|timeoutscript)/i.test(line))
    .map((line) => fieldsOf(line, "|"))
    .filter(([id, , address, port]) => id && address && Number(port));
  // Of two with one ID the last one counts
  return [...new Map(lines.map((parts) => [parts[0], parts])).values()].map((parts) => serverOf(readText, parts));
}
