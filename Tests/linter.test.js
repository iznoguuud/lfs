// The test of the checks of a project (LfsUILint.js): every example project, whether their index lists them all, and
// AGENTS.md the functions of a test; a project without a fault, one with 27 known faults, each of which must be found
// once and nothing else, others with faults in the XML, the script and the file.
// Run it: LfsUIRunnerCon.exe linter.test.js

const EXAMPLES = "..\\Demos\\LfsUIStudio\\.projects\\";

// The events of the runner, as LfsUILint.pas gives them to the checks
const EVENTS = [...readFile("../Source/LfsUIScript.pas").matchAll(/\(Name: '(on\w+)'/g)].map(
  (match) => match[1],
);
const { lintProject } = new Function(`${readFile("../Source/LfsUILint.js")}\nreturn { lintProject };`)();

// What is found, as texts with the line at their end
const lint = (source) =>
  lintProject(source, EVENTS).map((f) => `${f.level} ${f.check}: ${f.where}: ${f.text} @${f.line}`);

// ================= The example projects
check("the runner's events are known", EVENTS.length > 20);
const files = listFiles(`${EXAMPLES}*.lfsproj`);
for (const file of files) {
  check(`${file.replace(/.*\\/, "")} has no error and no warning`, lint(readFile(file)).join(" / "), "");
}

// The projects their README.md links to in its tables, against those of the folder
const listed = [...readFile(`${EXAMPLES}README.md`).matchAll(/^\| \[([^\]]+)\]\(\1\.md\)/gm)].map((match) => match[1]);
const there = files.map((file) => file.replace(/.*\\|\.lfsproj$/g, ""));
const apart = (names, others) => names.filter((name) => !others.includes(name)).join(" ");
check("README.md lists every project", apart(there, listed), "");
check("README.md lists no project that is not there", apart(listed, there), "");

// The functions of a test, against the tables of AGENTS.md's section on testing: "| `lap(plid, ...)`, `split(...)` | ..."
const tester = readFile("../Source/LfsUIProjectTester.pas");
const inner = /InnerFunctions = \[(.*?)\]/s.exec(tester)[1].toLowerCase().split(/,\s*/);
const testFunctions = [...tester.matchAll(/\(Name: '(\w+)';\s+Params:/g)]
  .map((match) => match[1])
  .filter((name) => !inner.includes(`t${name.toLowerCase()}`));
const testing = /^## 8\..*?(?=^## 9\.)/ms.exec(readFile("../Demos/LfsUIStudio/AGENTS.md"))[0];
const cells = [...testing.matchAll(/^\| (`\w+\(.*?) \| /gm)].map((match) => match[1]);
const told = cells.flatMap((cell) => [...cell.matchAll(/`(\w+)\(/g)].map((match) => match[1]));
check("the functions of a test are known", testFunctions.length > 80);
check("AGENTS.md tells of every function of a test", apart(testFunctions, told), "");
check("AGENTS.md tells of no function a test has not", apart(told, testFunctions), "");
// What each says of itself is what README.md tells of it: its group, its description, whether it suits host mode
const index = readFile(`${EXAMPLES}README.md`);
const [, hosting] = /## Host mode\s([^]*?)The others are/.exec(index);
let group = "";
for (const line of index.split(/\r?\n/)) {
  group = /^## (.*)/.exec(line)?.[1] ?? group;
  const [, name, description] = /^\| \[([^\]]+)\]\(\1\.md\) \| (.*?) \| /.exec(line) ?? [];
  if (!name) continue;
  const about = /<about .*\/>/.exec(readFile(`${EXAMPLES}${name}.lfsproj`))?.[0] ?? "";
  const fact = (key) => new RegExp(` ${key}="([^"]*)"`).exec(about)?.[1].replaceAll("&quot;", '"') ?? "";
  check(`${name}: described as in README.md`, fact("description"), description.replace(/[*`]/g, ""));
  check(`${name}: in the group of README.md`, fact("group"), group);
  check(`${name}: for hosts as in README.md`, fact("host") === "true", hosting.includes(`\`${name}\``));
}

const crlf = (text) => text.replaceAll("\n", "\r\n");

// A project of parts, whole and without a fault unless they bring one
function project({ values = "", elements = "", screens = "", code = "" } = {}) {
  return crlf(`<?xml version="1.0" encoding="UTF-8"?>
<project>
  <value name="cash" value="0"/>${values}
  <screen name="Shop" kind="menu" command="shop">
    <ui>
      <element type="panel" id="0" left="30" top="40" width="140" height="60" bstyle="32">
        <element type="text" id="1" left="34" top="44" width="60" height="8" bstyle="64" text="Cash {cash} &amp; {player}"/>
        <element type="button" id="2" left="34" top="62" width="40" height="10" bstyle="43" text="Buy" onclick="buyClick;goto:Shop"/>
        <element type="button" id="3" left="122" top="84" width="44" height="12" bstyle="45" text="Close" onclick="close"/>${elements}
      </element>
    </ui>
  </screen>${screens}
  <script><![CDATA[
// a comment with ' and { and function hidden() {
function buyClick(ucid) {
  const price = /[/"{]/.test("a{b") ? 1 / 2 : \`{\${ucid}\`;
  setValue(ucid, "cash", price);
}
${code}
]]></script>
</project>
`);
}

// An element inside the panel of project(), its place given unless the attributes have one
function element(attributes) {
  const place = /left=/.test(attributes) ? "" : ' left="40" top="80" width="40" height="10"';
  return `\n<element ${attributes}${place}/>`;
}

// The number of the line that holds a text
const lineOf = (source, text) => source.slice(0, source.indexOf(text)).split("\n").length;

function checkFound(name, source, pattern) {
  const found = lint(source);
  check(name, found.filter((text) => pattern.test(text)).length === 1 ? "found once" : found.join(" / "), "found once");
}

// ================= A project without a fault, and one with 27
const good = project();
check("a project without a fault has no finding", lint(good).join(" / "), "");
const events = "function onPhysics() {}\nfunction onSetup() {}\nfunction onAiInfo() {}\nfunction onCarFlag() {}";
check(
  "events of the car's physics, setups, AI cars and flags are known",
  lint(project({ code: events })).join(" / "),
  "",
);
const debug = `  <debug>\r\n    <script><breakpoint line="2" condition="price &gt; 1"/></script>\r\n  </debug>\r\n`;
check("nor one with breakpoints", lint(good.replace("</project>", debug + "</project>")).join(" / "), "");
check("nor one from a file", lint(readFile("linter.lfsproj")).join(" / "), "");

// ================= What a project says of itself
const saying = (facts, code) =>
  lint(project({ code }).replace("<project>", `<project>\r\n  <about ${facts}/>`))
    .map((text) => text.replace(/^error about: about: | @\d+$/g, ""))
    .join(" / ");
const FACTS = 'description="Sells cars" group="Tools" author="me" licence="MIT"';
const GREET = 'function greet() {\n  sendCommand("/msg hello");\n  sendPacket("IS_TINY", {});\n}';
check("a project that says what it is", saying(`${FACTS} version="1.2" needs="1.4.0.0" host="true"`), "");
check("what is missing", saying('description=" " group="Tools"'), "has no description / has no author / has no version / has no licence");
check("a part there is not", saying(`${FACTS} version="1" colour="red"`), 'has no part "colour"');
check("a group there is not", saying(`${FACTS.replace("Tools", "Fun")} version="1"`), /^group "Fun": one of First steps, .*, Tools expected$/);
check("a version of letters", saying(`${FACTS} version="new"`), 'version "new": numbers with points expected, such as 1.0');
check(
  "commands and packets it does not say it sends",
  saying(`${FACTS} version="1"`, GREET),
  'the script calls sendCommand, which needs commands="true" / the script calls sendPacket, which needs packets="true"',
);
check("those it says", saying(`${FACTS} version="1" commands="true" packets="true"`, GREET), "");

const faulty = project({
  values: `
  <value name="unused" value=""/>
  <value name="CASH" value="1"/>`,
  elements: [
    'type="text" id="1" bstyle="64" text="{nothing}"',
    'type="button" id="10" bstyle="43" text="a" onclick="sellClick"',
    'type="button" id="11" bstyle="43" text="b" onclick="BuyClick"',
    'type="button" id="12" bstyle="43" text="c" onclick="goto:Bank;overlay:Shop"',
    'type="button" id="13" bstyle="43" text="d" onclick="arrowClick"',
    'type="button" id="14" bstyle="35" text="e" onclick="buyClick"',
    'type="text" id="240" left="390" top="80" width="40" height="10" bstyle="300" text="f"',
    'type="button" id="15" bstyle="43" text="g" typein="100" onclick="close"',
    `type="text" id="16" bstyle="64" text="${"long text ".repeat(5)}"`,
    `type="text" id="17" bstyle="64" text="${"x".repeat(250)}"`,
    'type="button" id="18" bstyle="43" text="h" typein="20" ontype="set:payTo"',
    'type="text" id="19" bstyle="64" text="{payTo}"',
  ]
    .map(element)
    .join(""),
  screens: `
  <screen name="Hud" kind="overlay" command="SHOP"><ui><element type="text" id="2" left="0" top="0" width="50" height="8" bstyle="32" text="x"/></ui></screen>
  <screen name="Hud" kind="window"><ui><element type="text" id="200" left="0" top="0" width="50" height="8" bstyle="32" text="x"/></ui></screen>`,
  code: `const arrowClick = () => 1;
function onLapp() { show(0, "Nowhere"); }
const onTimer = () => 1;`,
});
const EXPECTED = [
  "error references: value CASH: is declared twice",
  "warning references: value unused: is used by no text",
  "error ids: screen Shop, element 1: its ID is also",
  "error references: screen Shop, element 1: {nothing} is no value",
  "error references: screen Shop, element 10: onclick sellClick: the script has no such function",
  "error references: screen Shop, element 11: onclick BuyClick: the script has no such function (it has buyClick)",
  "error references: screen Shop, element 12: onclick goto:Bank: there is no screen Bank",
  "error references: screen Shop, element 12: onclick overlay:Shop: it is a menu",
  "error references: screen Shop, element 13: onclick arrowClick: it is a const or let",
  "error layout: screen Shop, element 14: bstyle 35 is not clickable",
  'error ids: screen Shop, element 240: id "240"',
  "error layout: screen Shop, element 240: goes past",
  "warning layout: screen Shop, element 240: is not inside its panel",
  'error layout: screen Shop, element 240: bstyle "300"',
  "error layout: screen Shop, element 15: typein over 95",
  "warning references: screen Shop, element 15: a type-in button without ontype",
  "warning references: screen Shop, element 15: a type-in button sends no click",
  "warning layout: screen Shop, element 16: its text needs about",
  "error layout: screen Shop, element 17: text and caption take over 240",
  "warning layout: screen Shop, element 17: its text needs about",
  "warning references: screen Shop, element 19: {payTo} is set but not declared",
  "error references: screen Hud: command shop is Shop's too",
  "error references: screen Hud: has the name of another screen",
  'error xml: screen Hud: kind "window"',
  "error references: script: show: there is no screen Nowhere",
  "warning script: script: onLapp is no event",
  "error script: script: onTimer is a const or let",
];
const found = lint(faulty);
for (const text of EXPECTED) check(`finds: ${text}`, found.filter((line) => line.startsWith(text)).length, 1);
check("and nothing else", found.filter((line) => !EXPECTED.some((text) => line.startsWith(text))).join(" / "), "");
checkFound("a finding has its line", faulty, new RegExp(`sellClick.*@${lineOf(faulty, "sellClick")}$`));
checkFound("one in the script too", faulty, new RegExp(`onLapp is no event @${lineOf(faulty, "onLapp")}$`));

// Where a program goes for a finding: the line of the code it is in, or the screen and the element
const faultyFindings = lintProject(faulty, EVENTS);
const placeOf = (pattern) => {
  const { screen, element, code, codeLine } = faultyFindings.find((finding) => pattern.test(finding.text)) ?? {};
  return [screen, element, code, codeLine].filter((part) => part !== undefined).join(" ");
};
const codeOf = (source) => source.slice(source.indexOf("<![CDATA["));
check("a finding of an element has its screen and ID", placeOf(/sellClick/), "Shop 10");
check("one of a screen has the screen", placeOf(/^kind "window"/), "Hud");
check("one in the script has the script's line", placeOf(/onLapp/), `script ${lineOf(codeOf(faulty), "onLapp")}`);

check(
  "a screen is found whatever the case of its name",
  lint(project({ code: 'function go() {\n  show(0, "shop");\n}' }).replace("goto:Shop", "goto:SHOP")).join(" / "),
  "",
);

// ================= Values that onPlaceholder gives
const placeholder = (code) =>
  project({
    elements: `<element type="text" id="4" left="34" top="74" width="60" height="8" bstyle="64" text="{nick}"/>`,
    code: `function setNick(ucid) {\n  setValue(ucid, "nick", "x");\n}\n${code}`,
  });
check("a value that it names needs no <value>", lint(placeholder('function onPlaceholder(ucid, name) {\n  return name === "nick" ? "-" : "";\n}')).join(), "");
// The texts of setTexts are a screen's {name} too
const worded = (names, code, values = "") =>
  project({
    values,
    elements: names.map((name, i) => element(`type="text" id="${30 + i}" bstyle="64" text="{${name}}"`)).join(""),
    code,
  });
const TABLE = `const TEXTS = {
  close: { en: "Close it", de: "Zu" },
  many: { en: ({ n }) => n + " cars", de: "viele" },
  "pit stop": { en: "pit stop", de: "Boxenstopp" },
  brand: "Tote",
  frame: ({ what }) => "^3" + what,
};
setTexts(TEXTS, "en");`;
check("texts on a screen", lint(worded(["close", "many", "pit stop", "brand", "frame"], TABLE)).join(" / "), "");
checkFound("a name that is no text", worded(["closed"], TABLE), /^error references: .*\{closed\} is no value/);
checkFound("a table that is not given to setTexts", worded(["close"], TABLE.replace("setTexts(", "log(")), /\{close\} is no value/);
checkFound(
  "a value that hides a text",
  worded(["close"], TABLE, '\n  <value name="Close" value="Close it"/>'),
  /^warning references: value Close: hides the text of that name/,
);
checkFound("an empty one too", worded(["close"], TABLE, '\n  <value name="close" value=""/>'), /value close: hides the text/);
check(
  "but not one that the script sets",
  lint(worded(["close"], `${TABLE}\nsetGlobal("close", ["many", { n: 2 }]);`, '\n  <value name="close" value=""/>')).join(" / "),
  "",
);
check("the table in the call", lint(worded(["close"], 'setTexts({ close: { en: "Close" } });')).join(" / "), "");

checkFound("without it one that is set does", placeholder(""), /^warning references: .*\{nick\} is set but not declared/);

// ================= Other faults
const ownCommand = good.replace('command="shop"', 'command="run"');
checkFound(
  "a screen with the runner's own command",
  ownCommand,
  /^warning references: screen Shop: command run is LfsUI Runner's own/,
);
const settings = project({
  code: [
    `const LONG = 1; // setting: ${"long ".repeat(16)}[1 to 1000]`,
    `const FITS = 1; // setting: ${"long ".repeat(14)}[1 to 1000]`,
    `const LIST = "a"; // setting: ${"long ".repeat(16)}[a, b, c, d, e]`,
    'const API_KEY = ""; // setting: Your key',
    'const HOOK_SECRET = ""; // secret: Its secret',
    "const KEY = 5; // setting: Number of a key",
    'const KEYS = ""; // setting: Keys to press',
  ].join("\n"),
});
checkFound(
  "a setting's title that the dialog cuts, its range counted",
  settings,
  /^warning script: script: the title of setting LONG has 91 /,
);
check(
  "not one that fits, nor for its values",
  lint(settings).some((text) => /FITS|LIST/.test(text)),
  false,
);
checkFound("a key that the log would tell", settings, /API_KEY is told in the log: mark it with \/\/ secret:/);
check("no other setting", lint(settings).length, 2);
const ownInScript = project({
  code: 'function onCommand(ucid, word) {\n  if (word.toLowerCase() === "run") return true;\n  return false;\n}',
});
checkFound(
  "or a script that waits for it",
  ownInScript,
  new RegExp(`^warning references: script: command run is LfsUI Runner's own.*@${lineOf(ownInScript, '=== "run"')}$`),
);
checkFound(
  "an overlay that shares an ID with a menu",
  project({
    screens: `
  <screen name="Hud" kind="overlay"><ui><element type="text" id="2" left="0" top="0" width="50" height="8" bstyle="32" text="x"/></ui></screen>`,
  }),
  /^error ids: screen Shop: shares ID 2 with screen Hud/,
);
const broken = project({ code: "function broken() {\n  const a = ;\n}" });
checkFound(
  "a script that does not compile, with its line",
  broken,
  new RegExp(`^error script: script: .*@${lineOf(broken, "const a = ;")}$`),
);
checkFound(
  "nor does the line change when the script is indented, as the studio saves it",
  broken.replace("<script><!", "<script>\r\n    <!"),
  new RegExp(`^error script: script: .*@${lineOf(broken, "const a = ;") + 1}$`),
);
checkFound(
  "a test that does not compile",
  good.replace("</project>", "<test>check(;</test>\r\n</project>"),
  /^error script: test: /,
);
checkFound("an & not escaped", good.replace("&amp;", "&"), /^error xml: file: "&" in attribute text: write &amp; @7$/);
checkFound(
  "an element left open",
  good.replace("    </ui>", ""),
  /^error xml: file: <\/screen> closes <ui> of line 5 @/,
);
const unix = good.replaceAll("\r", "").replace("<project>", '<project version="1">');
checkFound("line ends that are not CRLF", unix, /^warning xml: file: has LF line ends/);
checkFound("a root with attributes", unix, /^warning xml: project: the root has attributes/);
checkFound("a BOM", `\uFEFF${good}`, /^warning xml: file: starts with a BOM/);
