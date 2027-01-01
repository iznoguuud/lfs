// The static checks of a project file, from its XML to what its actions and texts name: lintProject. LfsUILint.pas runs it,
// linked into the programs by LfsUILint.rc.

// ---- Reading XML

const CDATA_END = "]]>";

const ENTITIES = { amp: "&", lt: "<", gt: ">", quot: '"', apos: "'" };

function decodeText(text) {
  return text.replace(/&(#x?[0-9a-f]+|\w+);/gi, (all, name) => {
    if (name[0] !== "#") return ENTITIES[name] ?? all;
    const code = /^#x/i.test(name) ? parseInt(name.slice(2), 16) : parseInt(name.slice(1), 10);
    return String.fromCodePoint(code);
  });
}

// A function giving the line of an offset, by a binary search in the line starts
function lineFinder(text) {
  const starts = [0];
  for (let at = text.indexOf("\n"); at >= 0; at = text.indexOf("\n", at + 1)) starts.push(at + 1);
  return (offset) => {
    let low = 0;
    let high = starts.length - 1;
    while (low < high) {
      const middle = (low + high + 1) >> 1;
      if (starts[middle] <= offset) low = middle;
      else high = middle - 1;
    }
    return low + 1;
  };
}

function xmlError(text, line) {
  return Object.assign(new Error(text), { xmlLine: line });
}

// The attributes in the text of a tag
function parseAttributes(text, line) {
  const attrs = {};
  const rest = text.replace(/([\w:.-]+)\s*=\s*(?:"([^"]*)"|'([^']*)')/g, (all, name, double, single) => {
    const value = double ?? single;
    if (name in attrs) throw xmlError(`attribute ${name} twice`, line);
    if (value.includes("<")) throw xmlError(`"<" in attribute ${name}: write &lt;`, line);
    if (/&(?!(#\d+|#x[0-9a-f]+|amp|lt|gt|quot|apos);)/i.test(value)) {
      throw xmlError(`"&" in attribute ${name}: write &amp;`, line);
    }
    attrs[name] = decodeText(value);
    return "";
  });
  if (rest.trim() !== "") throw xmlError(`not an attribute: ${rest.trim().slice(0, 40)}`, line);
  return attrs;
}

// The root element of an XML text, as { name, attrs, children, text, line, textLine }; throws with xmlLine
function parseXml(text) {
  const lineAt = lineFinder(text);
  const root = { name: "", attrs: {}, children: [], text: "", line: 1 };
  const open = [root];
  let at = 0;
  // The end of a construct that starts at `at` and ends with `mark`
  const endOf = (mark, what) => {
    const end = text.indexOf(mark, at);
    if (end < 0) throw xmlError(`${what} without its ${mark}`, lineAt(at));
    return end;
  };
  while (at < text.length) {
    const parent = open[open.length - 1];
    const tag = text.indexOf("<", at);
    const between = text.slice(at, tag < 0 ? text.length : tag);
    if (between.trim() !== "" && open.length === 1) {
      throw xmlError("text outside the root element", lineAt(at));
    }
    parent.text += decodeText(between);
    if (tag < 0) break;
    at = tag;
    if (text.startsWith("<!--", at)) at = endOf("-->", "a comment") + 3;
    else if (text.startsWith("<![CDATA[", at)) {
      const end = endOf(CDATA_END, "a CDATA section");
      if (parent.textLine === undefined) {
        // The indent before it is no part of the text
        if (parent.text.trim() === "") parent.text = "";
        parent.textLine = lineAt(at);
      }
      parent.text += text.slice(at + 9, end);
      at = end + 3;
    } else if (text.startsWith("<?", at)) at = endOf("?>", "a declaration") + 2;
    else if (text.startsWith("<!", at)) at = endOf(">", "a declaration") + 1;
    else {
      // The tag's end is the first ">" outside quotes
      const match = /^<(\/?)([\w:.-]+)((?:"[^"]*"|'[^']*'|[^"'>])*)>/.exec(text.slice(at, at + 20000));
      if (!match) throw xmlError(`not a tag: ${text.slice(at, at + 30).split("\n")[0]}`, lineAt(at));
      const [all, closing, name] = match;
      let inside = match[3];
      const line = lineAt(at);
      if (closing) {
        if (open.length === 1 || parent.name !== name) {
          throw xmlError(
            `</${name}> closes ${open.length === 1 ? "nothing" : `<${parent.name}> of line ${parent.line}`}`,
            line,
          );
        }
        open.pop();
      } else {
        const alone = inside.endsWith("/");
        if (alone) inside = inside.slice(0, -1);
        const node = { name, attrs: parseAttributes(inside, line), children: [], text: "", line };
        parent.children.push(node);
        if (!alone) open.push(node);
      }
      at += all.length;
    }
  }
  if (open.length > 1) {
    const last = open[open.length - 1];
    throw xmlError(`<${last.name}> is not closed`, last.line);
  }
  if (root.children.length !== 1) throw xmlError(`${root.children.length} root elements, 1 expected`, 1);
  return root.children[0];
}

// ---- Reading the script

// A "/" after one of these starts a regular expression, not a division
const BEFORE_REGEX = /(^|[=(,:;!&|?{}[+\-*%~^<>]|\b(return|typeof|case|in|of|do|else|void|delete))$/;

const functionCalled = (code, name) => new RegExp(`\\b${name}\\s*\\(`).test(code);

// The script with its comments and the insides of its strings blanked (same length, same lines), its string literals
// as { at, end, value }, and at each offset how many braces are open
function scanScript(source) {
  const out = source.split("");
  const strings = [];
  const templates = []; // the brace depth outside each template expression being read
  let depth = 0;
  let at = 0;
  let code = ""; // the last of the code before `at`, to tell a regular expression from a division
  const blank = (from, to) => {
    for (let i = from; i < to; i++) if (out[i] !== "\n") out[i] = " ";
  };
  // Reads a template's text from `from` up to its end or its next ${
  const template = (from) => {
    let i = from;
    while (i < source.length && source[i] !== "`" && !(source[i] === "$" && source[i + 1] === "{")) {
      i += source[i] === "\\" ? 2 : 1;
    }
    blank(from, i);
    if (source[i] === "`" || i >= source.length) {
      strings.push({ at: from - 1, end: i + 1, value: source.slice(from, i), part: true });
      code = "x";
      return i + 1;
    }
    templates.push(depth);
    depth++;
    code = "{";
    return i + 2;
  };
  while (at < source.length) {
    const c = source[at];
    if (c === "/" && source[at + 1] === "/") {
      const end = source.indexOf("\n", at) < 0 ? source.length : source.indexOf("\n", at);
      blank(at, end);
      at = end;
    } else if (c === "/" && source[at + 1] === "*") {
      const end = source.indexOf("*/", at + 2) < 0 ? source.length : source.indexOf("*/", at + 2) + 2;
      blank(at, end);
      at = end;
    } else if (c === '"' || c === "'") {
      let i = at + 1;
      while (i < source.length && source[i] !== c && source[i] !== "\n") i += source[i] === "\\" ? 2 : 1;
      strings.push({ at, end: i + 1, value: source.slice(at + 1, i).replace(/\\(.)/g, "$1") });
      blank(at + 1, i);
      code = "x";
      at = i + 1;
    } else if (c === "`") at = template(at + 1);
    else if (c === "/" && BEFORE_REGEX.test(code.trimEnd())) {
      let i = at + 1;
      for (let set = false; i < source.length && source[i] !== "\n" && (set || source[i] !== "/"); i++) {
        if (source[i] === "\\") i++;
        else if (source[i] === "[") set = true;
        else if (source[i] === "]") set = false;
      }
      blank(at + 1, i);
      code = "x";
      at = i + 1;
    } else {
      if (c === "{") depth++;
      if (c === "}") {
        depth--;
        if (templates.length && templates[templates.length - 1] === depth) {
          templates.pop();
          at = template(at + 1);
          continue;
        }
      }
      if (c.trim() !== "") code = (code + c).slice(-10);
      else if (/\w$/.test(code)) code += " ";
      at++;
    }
  }
  return { code: out.join(""), strings };
}

// The functions a script's top level defines: name -> { at, constant }. A const or let is no property of the global
// object, where the runner looks for the functions it calls: buttons and events reach only the others
function scriptFunctions(code) {
  const functions = new Map();
  const pattern =
    /[{}]|\b(?:async\s+)?function\s*\*?\s*(\w+)\s*\(|\b(const|let|var)\s+(\w+)\s*=\s*(?:async\s*)?(?:function\b|\([^()]*\)\s*=>|\w+\s*=>)/g;
  let depth = 0;
  for (let match = pattern.exec(code); match; match = pattern.exec(code)) {
    if (match[0] === "{") depth++;
    else if (match[0] === "}") depth--;
    else if (depth === 0)
      functions.set(match[1] ?? match[3], { at: match.index, constant: /const|let/.test(match[2] ?? "") });
  }
  return functions;
}

// The calls of the functions `names` (a regular expression's alternatives) whose arguments end in a string literal
// or have one as their argument `index`: [{ name, value, at }]
function literalArguments(script, names, index) {
  const found = [];
  const pattern = new RegExp(`(?<![\\w.])(${names})\\s*\\(`, "g");
  for (let match = pattern.exec(script.code); match; match = pattern.exec(script.code)) {
    let depth = 1;
    let i = match.index + match[0].length;
    let start = i;
    let argument = 0;
    for (; i < script.code.length && depth > 0; i++) {
      const c = script.code[i];
      if ("([{".includes(c)) depth++;
      else if (")]}".includes(c)) depth--;
      if ((c === "," && depth === 1) || depth === 0) {
        if (argument === index) break;
        argument++;
        start = i + 1;
      }
    }
    if (argument !== index) continue;
    const literal = script.strings.find((s) => s.at >= start && s.end <= i && !s.part);
    if (literal && script.code.slice(start, i).trim().length === literal.end - literal.at) {
      found.push({ name: match[1], value: literal.value, at: match.index });
    }
  }
  return found;
}

// The line of a syntax error of a script given to `new Function`, null when the engine does not tell. The engine
// counts from the function it makes around the script: a script wrong in its first line shows by how much
function compileError(source) {
  const attempt = (text) => {
    try {
      new Function(text);
      return null;
    } catch (e) {
      const place = /:(\d+)(:\d+)?\)?\s*$/m.exec(String(e.stack || ""));
      return { text: e.message, line: e.lineNumber ?? (place ? parseInt(place[1], 10) : null) };
    }
  };
  const error = attempt(source);
  if (!error) return null;
  const first = attempt("@");
  if (error.line !== null && first.line !== null) error.line -= first.line - 1;
  else error.line = null;
  return error;
}

// ---- The checks

// A byte order mark at the start of a file
const BOM = /^\uFEFF/;

const RUNNER_COMMAND = "run"; // /i run switches the projects
const OWN_COMMAND = `command ${RUNNER_COMMAND} is LfsUI Runner's own: it does not reach the project there`;
const MAX_ID = 239;
const SCREEN_SIZE = 400; // in the half units of a layout
const MAX_TEXT = 240; // bytes of a button's text and caption
const MAX_TYPE_IN = 95; // characters, + 128 to start with the button's text
const NARROW = 0.8; // a text this much wider than its button is told
const MAX_TITLE = 90; // characters of a setting's title and range that the settings' dialog has room for
const SECRET_NAME = /(^|_)(KEY|SECRET|PASSWORD|TOKEN|WEBHOOK)$/; // of a constant whose value is for nobody else
const BUILT_IN_VALUES = ["user", "player", "units"];

// What a project can say of itself, the attributes of its <about>, written as a script's settings: LfsUI Studio's dialog of
// them is made of this text (aboutFacts)
const ABOUT = `
const description = ""; // setting: What it does, in one sentence
const group = "Races"; // setting: Group it is listed in [First steps, Servers and communities, Races, Driving, The car, Tools]
const author = ""; // setting: Author, as others are to see it
const version = "1.0"; // setting: Version, higher each time it is given to others
const licence = "MIT"; // setting: Licence it is given under [MIT, GPL-3.0-or-later, GPL-3.0-only, Apache-2.0, BSD-3-Clause, CC0-1.0]
const needs = ""; // setting: Version of LfsUI it needs at least, such as 1.0.0.0; empty: any
const host = false; // setting: Suits every player of a server (host mode)
const commands = false; // setting: May give LFS commands (sendCommand)
const packets = false; // setting: May send LFS packets of its own (sendPacket)
`;
const ABOUT_FACTS = new Map(
  [...ABOUT.matchAll(/^const (\w+) = (.*); \/\/ setting: .*?(?: \[(.*)\])?$/gm)].map(([, name, own, choices]) => [
    name,
    { choices: own === "false" ? ["true", "false"] : choices?.split(", ") },
  ]),
);
const ABOUT_NEEDED = ["description", "group", "author", "version", "licence"];
const ABOUT_VERSIONS = ["version", "needs"];
const VERSION = /^\d+(\.\d+){0,3}$/;
// The facts without which the runner refuses a function to a project that has an <about> (TLfsUIProject.Allows)
const RIGHTS = { commands: "sendCommand", packets: "sendPacket" };

function aboutFacts() {
  return ABOUT;
}

// The bytes of a text in UTF-8
function byteLength(text) {
  return unescape(encodeURIComponent(text)).length;
}

// About how many units wide LFS draws a text at a height
function textWidth(text, height) {
  const each = height <= 8 ? 2.5 * (height / 8) : height <= 10 ? 3 : 4;
  return text.replace(/\^\d/g, "").length * each;
}

// The {names} in a text
function placeholders(text) {
  return [...String(text || "").matchAll(/\{([^{}\s]+)\}/g)].map((match) => match[1]);
}

// The static checks of a project's text: [{ level: "error" | "warning", check, where, line, text }], errors first. A
// program goes to the place by its screen and element (an ID), or by its code ("script" or "test") and codeLine.
// `events` are the names of a script's events
function lintProject(source, events) {
  const findings = [];
  const add = (level, check, where, line, text, place) =>
    findings.push({ level, check, where, line: line || 0, text, ...place });
  const done = () => findings.sort((a, b) => a.level.localeCompare(b.level) || a.line - b.line);

  // The file and its XML
  if (BOM.test(source)) add("warning", "xml", "file", 1, "starts with a BOM: save it as UTF-8 without one");
  if (/[^\r]\n/.test(source)) add("warning", "xml", "file", 0, "has LF line ends: the studio writes CRLF");
  let root;
  try {
    root = parseXml(source.replace(BOM, ""));
  } catch (e) {
    if (e.xmlLine === undefined) throw e;
    add("error", "xml", "file", e.xmlLine, e.message);
    return done();
  }
  if (root.name !== "project") {
    add("error", "xml", "file", root.line, `the root is <${root.name}>, <project> expected`);
    return done();
  }
  if (Object.keys(root.attrs).length) add("warning", "xml", "project", root.line, "the root has attributes");
  const order = ["about", "value", "screen", "script", "test", "debug"];
  let last = 0;
  for (const node of root.children) {
    const place = order.indexOf(node.name);
    if (place < 0) add("error", "xml", "project", node.line, `<${node.name}> is no part of a project`);
    else if (place < last) add("warning", "xml", "project", node.line, `<${node.name}> after a <${order[last]}>`);
    last = Math.max(last, place);
  }

  // The script: what it defines and names
  const scripts = root.children.filter((node) => node.name === "script");
  if (scripts.length !== 1) add("error", "xml", "project", 0, `${scripts.length} <script> sections, 1 expected`);
  const scriptNode = scripts[0] || { text: "", line: 0 };
  const firstLine = scriptNode.textLine ?? scriptNode.line;
  const script = { source: scriptNode.text, ...scanScript(scriptNode.text) };
  const scriptLine = lineFinder(script.source);
  // At a line of the script or the test (null: not known), whose text starts on the line `first` of the file
  const addCode = (level, check, code, first, codeLine, text) =>
    add(level, check, code, codeLine && first + codeLine - 1, text, { code, codeLine: codeLine ?? 0 });
  const addScript = (level, check, offset, text) =>
    addCode(level, check, "script", firstLine, scriptLine(offset), text);
  const functions = scriptFunctions(script.code);
  const literals = new Set(script.strings.map((s) => s.value.toLowerCase()));
  const error = compileError(script.source);
  if (error) addCode("error", "script", "script", firstLine, error.line, error.text);

  // What the project says of itself, and what its script may do by it
  const abouts = root.children.filter((node) => node.name === "about");
  if (abouts.length > 1) add("error", "about", "project", 0, `${abouts.length} <about> sections, 1 at most`);
  for (const { attrs, line } of abouts) {
    const problem = (text) => add("error", "about", "about", line, text);
    for (const name of ABOUT_NEEDED) if (!attrs[name]?.trim()) problem(`has no ${name}`);
    for (const [name, value] of Object.entries(attrs)) {
      const fact = ABOUT_FACTS.get(name);
      if (!fact) problem(`has no part "${name}"`);
      else if (value && fact.choices && !fact.choices.includes(value)) {
        problem(`${name} "${value}": one of ${fact.choices.join(", ")} expected`);
      } else if (value && ABOUT_VERSIONS.includes(name) && !VERSION.test(value)) {
        problem(`${name} "${value}": numbers with points expected, such as 1.0`);
      }
    }
    for (const [right, called] of Object.entries(RIGHTS)) {
      if (functionCalled(script.code, called) && attrs[right] !== "true") {
        problem(`the script calls ${called}, which needs ${right}="true"`);
      }
    }
  }

  // The test: whether it compiles
  const tests = root.children.filter((node) => node.name === "test");
  if (tests.length > 1) add("error", "xml", "project", 0, `${tests.length} <test> sections, 1 at most`);
  for (const node of tests) {
    const wrong = compileError(node.text);
    if (wrong) addCode("error", "script", "test", node.textLine ?? node.line, wrong.line, wrong.text);
  }

  // The values
  const values = new Map();
  for (const node of root.children.filter((child) => child.name === "value")) {
    const key = (node.attrs.name || "").toLowerCase();
    if (!key) add("error", "xml", "value", node.line, "has no name");
    else if (values.has(key)) add("error", "references", `value ${node.attrs.name}`, node.line, "is declared twice");
    values.set(key, { value: node.attrs.value || "", line: node.line, name: node.attrs.name, used: false });
  }
  // The texts of setTexts, written as `name: { en: "..."`: each is a screen's {name} too, in the player's language
  const texts = new Map();
  if (functionCalled(script.code, "setTexts")) {
    for (const [, quoted, plain, text] of script.source.matchAll(
      /(?:"([^"]+)"|\b(\w+)):\s*\{\s*en:\s*(?:"((?:[^"\\]|\\.)*)")?/g,
    )) {
      texts.set((quoted ?? plain).toLowerCase(), text ?? "");
    }
    // One that is the same in every language: `name: "..."` or a function, on a line of its own in the table
    const [, table] = /\bsetTexts\(\s*(\w+)/.exec(script.source) ?? [];
    const [, own] = (table && new RegExp(`\\b${table}\\s*=\\s*\\{([^]*?)\\n\\}`).exec(script.source)) || [];
    for (const [, quoted, plain] of (own ?? "").matchAll(/^ *(?:"([^"]+)"|(\w+)): *(?:["`(]|function\b)/gm)) {
      const name = (quoted ?? plain).toLowerCase();
      if (!texts.has(name)) texts.set(name, "");
    }
  }
  const setNames = new Set(
    [...literalArguments(script, "setValue", 1), ...literalArguments(script, "setGlobal", 0)].map((call) =>
      call.value.toLowerCase(),
    ),
  );
  for (const [key, value] of values) {
    if (texts.has(key) && !setNames.has(key) && ["", texts.get(key)].includes(value.value)) {
      add("warning", "references", `value ${value.name}`, value.line, "hides the text of that name: remove the <value>");
    }
  }

  // The screens
  // By their names in small letters: the program finds a screen whatever the case
  const screens = new Map();
  const screenNamed = (name) => screens.get(name.toLowerCase());
  const commands = new Map();
  const actionNames = new Set();
  const typedValues = new Set(); // the names set: gives a value
  for (const node of root.children.filter((child) => child.name === "screen")) {
    const name = node.attrs.name || "";
    const where = `screen ${name || "?"}`;
    const problem = (check, text, line = node.line) => add("error", check, where, line, text, { screen: name });
    if (!name) problem("xml", "has no name");
    else if (screenNamed(name)) problem("references", "has the name of another screen");
    if (!["menu", "overlay"].includes(node.attrs.kind)) {
      problem("xml", `kind "${node.attrs.kind ?? ""}": menu or overlay expected`);
    }
    const command = (node.attrs.command || "").toLowerCase();
    if (command && commands.has(command)) {
      problem("references", `command ${command} is ${commands.get(command)}'s too`);
    }
    if (command) commands.set(command, name);
    if (command === RUNNER_COMMAND) add("warning", "references", where, node.line, OWN_COMMAND, { screen: name });
    const screen = {
      name,
      where,
      line: node.line,
      menu: node.attrs.kind === "menu",
      ids: new Map(),
      elements: [],
      closes: false,
    };
    screens.set(name.toLowerCase(), screen);
    const layouts = node.children.filter((child) => child.name === "ui");
    if (layouts.length !== 1) problem("xml", `${layouts.length} <ui> layouts, 1 expected`);
    const walk = (parent, panel) => {
      for (const child of parent.children) {
        if (child.name !== "element") {
          problem("xml", `<${child.name}> in a layout`, child.line);
          continue;
        }
        const element = checkElement(child, panel, screen, add);
        screen.elements.push(element);
        walk(child, element);
      }
    };
    layouts.forEach((ui) => walk(ui, null));
  }

  // What the elements name
  for (const screen of screens.values()) {
    for (const { node, problem } of screen.elements) {
      for (const [key, isType] of [
        ["onclick", false],
        ["ontype", true],
      ]) {
        for (const action of (node.attrs[key] || "").split(";").map((part) => part.trim())) {
          if (!action) continue;
          const [verb, target] = action.includes(":")
            ? [action.split(":")[0], action.slice(action.indexOf(":") + 1)]
            : [action, null];
          if (verb === "goto" || verb === "overlay") {
            const aim = screenNamed(target);
            if (!aim) problem("error", "references", `${key} ${action}: there is no screen ${target}`);
            else if (verb === "overlay" && aim.menu) problem("error", "references", `${key} ${action}: it is a menu`);
          } else if (verb === "set") {
            if (!isType && !target.includes("=")) problem("error", "references", `${key} ${action}: no =value`);
            typedValues.add(target.split("=")[0].toLowerCase());
          } else if (target !== null) problem("error", "references", `${key} ${action}: no such action`);
          else if (action === "close" || action === "back") screen.closes = true;
          else {
            actionNames.add(action);
            const known = functions.get(action);
            if (known && !known.constant) continue;
            if (known) {
              problem("error", "references", `${key} ${action}: it is a const or let, write function ${action}()`);
              continue;
            }
            const near = [...functions.keys()].find((name) => name.toLowerCase() === action.toLowerCase());
            problem(
              "error",
              "references",
              `${key} ${action}: the script has no such function${near ? ` (it has ${near})` : ""}`,
            );
          }
        }
      }
    }
  }
  for (const screen of screens.values()) {
    for (const { node, problem } of screen.elements) {
      for (const name of [...placeholders(node.attrs.text), ...placeholders(node.attrs.caption)]) {
        const key = name.toLowerCase();
        const value = values.get(key);
        if (value) value.used = true;
        else if (BUILT_IN_VALUES.includes(key) || texts.has(key)) continue;
        // One that onPlaceholder names has to be without a <value>, which would come before it
        else if (functions.has("onPlaceholder") && literals.has(key)) continue;
        else if (setNames.has(key) || typedValues.has(key)) {
          problem("warning", "references", `{${name}} is set but not declared: add a <value>`);
        } else if (!functions.has("onPlaceholder")) problem("error", "references", `{${name}} is no value`);
        else problem("warning", "references", `{${name}} is no value, and onPlaceholder does not name it`);
      }
      const shown = (node.attrs.text || "").replace(
        /\{([^{}\s]+)\}/g,
        (all, name) => values.get(name.toLowerCase())?.value ?? texts.get(name.toLowerCase()) ?? "",
      );
      const wide = textWidth(shown, parseInt(node.attrs.height, 10));
      const width = parseInt(node.attrs.width, 10);
      if (wide * NARROW > width) {
        problem("warning", "layout", `its text needs about ${Math.round(wide)} units, it has ${width}`);
      }
    }
  }
  for (const value of values.values()) {
    if (!value.used && !literals.has(value.name.toLowerCase())) {
      add("warning", "references", `value ${value.name}`, value.line, "is used by no text and not named in the script");
    }
  }

  // Overlays share the screen with every menu and with each other
  const list = [...screens.values()];
  list.forEach((screen, i) => {
    if (screen.menu && screen.elements.length && !screen.closes) {
      add("warning", "layout", screen.where, screen.line, "a menu with no button that closes it", {
        screen: screen.name,
      });
    }
    for (const other of list.slice(i + 1)) {
      if (screen.menu && other.menu) continue;
      const shared = [...screen.ids.keys()].filter((id) => other.ids.has(id));
      if (shared.length) {
        add(
          "error",
          "ids",
          screen.where,
          screen.line,
          `shares ID ${shared.slice(0, 5).join(", ")} with ${other.where}, shown together`,
          { screen: screen.name, element: shared[0] },
        );
      }
    }
  });

  // What the script names
  // onCommand's name compared with it, whatever the parameter is called
  const commandName = /function\s+onCommand\s*\(\s*\w+\s*,\s*(\w+)/.exec(script.source)?.[1];
  const own =
    commandName && new RegExp(`\\b${commandName}\\b[^;\\n]*[!=]==?\\s*["']${RUNNER_COMMAND}["']`).exec(script.source);
  if (own) addScript("warning", "references", own.index, OWN_COMMAND);

  // The settings: constants with a comment that says so
  for (const setting of script.source.matchAll(/^const (\w+) = (.*?); *\/\/ (setting|secret): *(.*?)\s*$/gm)) {
    const [, name, value, mark, comment] = setting;
    const title = comment.replace(/ *\[(.*)\]$/, (all, limits) => (/ to /.test(limits) ? ` (${limits})` : ""));
    if (title.length > MAX_TITLE) {
      const text = `the title of setting ${name} has ${title.length} characters: the dialog cuts it behind some ${MAX_TITLE}`;
      addScript("warning", "script", setting.index, text);
    }
    if (mark === "setting" && /^["']/.test(value) && SECRET_NAME.test(name)) {
      addScript("warning", "script", setting.index, `${name} is told in the log: mark it with // secret: if nobody may see it`);
    }
  }

  for (const call of literalArguments(script, "show|hide|showing", 1)) {
    if (!screenNamed(call.value)) {
      addScript("error", "references", call.at, `${call.name}: there is no screen ${call.value}`);
    }
  }
  for (const [name, { at, constant }] of functions) {
    if (constant && events.includes(name))
      addScript("error", "script", at, `${name} is a const or let: write function ${name}()`);
    if (!/^on[A-Z]/.test(name) || events.includes(name) || actionNames.has(name)) continue;
    addScript("warning", "script", at, `${name} is no event`);
  }
  return done();
}

// The checks of an element on its own: its numbers, its ID, its place in its panel, its typing in
function checkElement(node, panel, screen, add) {
  const attrs = node.attrs;
  const where = `${screen.where}, element ${attrs.id ?? "?"}`;
  const place = { screen: screen.name, element: parseInt(attrs.id, 10) };
  const problem = (level, check, text) => add(level, check, where, node.line, text, place);
  const number = (key, low, high) => {
    const value = /^-?\d+$/.test(attrs[key] ?? "") ? parseInt(attrs[key], 10) : NaN;
    if (!(value >= low && value <= high)) {
      problem(
        "error",
        key === "id" ? "ids" : "layout",
        `${key} "${attrs[key] ?? ""}": a whole number ${low} to ${high} expected`,
      );
    }
    return value;
  };
  if (!["panel", "button", "text"].includes(attrs.type)) problem("error", "layout", `type "${attrs.type ?? ""}"`);
  const id = number("id", 0, MAX_ID);
  if (screen.ids.has(id)) problem("error", "ids", `its ID is also the element's of line ${screen.ids.get(id)}`);
  else screen.ids.set(id, node.line);
  const [left, top, width, height] = ["left", "top", "width", "height"].map((key) => number(key, 0, SCREEN_SIZE));
  const box = { left, top, right: left + width, bottom: top + height };
  if (box.right > SCREEN_SIZE || box.bottom > SCREEN_SIZE)
    problem("error", "layout", "goes past the screen's 400 units");
  if (panel) {
    const outer = panel.box;
    if (left < outer.left || top < outer.top || box.right > outer.right || box.bottom > outer.bottom) {
      problem("warning", "layout", "is not inside its panel");
    }
  }
  const style = number("bstyle", 0, 255);
  const clicks = (style & 8) !== 0;
  if (byteLength((attrs.text || "") + (attrs.caption || "")) > MAX_TEXT) {
    problem("error", "layout", `text and caption take over ${MAX_TEXT} bytes`);
  }
  const typeIn = attrs.typein !== undefined && attrs.typein !== "0";
  if (typeIn) {
    if (number("typein", 1, 128 + MAX_TYPE_IN) % 128 > MAX_TYPE_IN)
      problem("error", "layout", `typein over ${MAX_TYPE_IN} characters`);
    if (!attrs.ontype) problem("warning", "references", "a type-in button without ontype");
    if (attrs.onclick) problem("warning", "references", "a type-in button sends no click: its onclick never runs");
  } else if (attrs.ontype) problem("warning", "references", "ontype without typein");
  if ((attrs.onclick || typeIn) && !clicks) problem("error", "layout", `bstyle ${style} is not clickable: add 8`);
  if (attrs.type === "button" && clicks && !attrs.onclick && !typeIn)
    problem("warning", "references", "a button that does nothing");
  return { node, problem, box };
}
