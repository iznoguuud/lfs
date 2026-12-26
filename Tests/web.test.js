// The test of requests to the web (web.lfsproj), none of which is sent: what a script may ask for, who has to allow it, and
// what an answer brings.
// Run it: LfsUIRunnerCon.exe web.test.js

const ask = (name, ...takes) => projectMessage("test", name, takes);
const lastLine = () => runLog().pop();
const asked = () => webRequests({ clear: true });

// ================= Not allowed: as every project comes
startLfs();
ask("news", "https://one.example.com/a");
check("an address nobody allowed", lastLine(), /one\.example\.com is not allowed in the project's settings/);
ask("news", "https://three.example.com/a");
check("one the script does not name", lastLine(), /does not name three\.example\.com: const WEB = false; \/\/ web: three/);
check("nothing is asked for", asked().length, 0);

// ================= Allowed: one of the two
settings({ WEB_ONE: true });
startLfs();
ask("news", "https://one.example.com/a?b=1#c");
const [first] = asked();
check("the request", `${first.name} ${first.data.method} ${first.data.url}`, "news GET https://one.example.com/a?b=1#c");
check("without a body", first.data.body, "");
ask("news", "https://two.example.com:8443/a");
check("the other one is not allowed by it", lastLine(), /two\.example\.com:8443 is not allowed/);

// ---- Addresses that only look like the one that is allowed
for (const url of [
  "http://one.example.com/a",
  "https://one.example.com@evil.example.com/a",
  "https://one.example.com:444/a",
  "https://evil.example.com/one.example.com",
  "https://one.example.com.evil.example.com/",
  "https://evil.example.com\\@one.example.com/",
  "https://evil.example.com#@one.example.com/",
  "https://one.example.com /a",
  "one.example.com",
  "",
]) {
  ask("news", url);
  check(`not to ${url}`, `${asked().length} ${lastLine()}`, /^0 .*(not allowed|does not name|begins with https)/);
}
ask("news", "HTTPS://One.Example.com:443/A");
check("small or capital letters, and the port it has anyway", asked()[0]?.data.url, "HTTPS://One.Example.com:443/A");

// ---- What is sent
ask("result", "https://one.example.com/", { driver: "Νίκος", place: 1 });
const [sent] = asked();
check("an object goes with POST", sent.data.method, "POST");
check("as JSON, its letters as they are", sent.data.body, '{"driver":"Νίκος","place":1}');
ask("result", "https://one.example.com/", "a text\nof two lines", "put", { "X-Key": "abc" });
const [text] = asked();
check("a text, another method", `${text.data.method} ${text.data.body}`, "PUT a text\nof two lines");
check("and headers", text.data.headers["X-Key"], "abc");
ask("result", "https://one.example.com/", null, "steal");
check("no other method", lastLine(), /"STEAL" is none of GET, POST/);
ask("result", "https://one.example.com/", "x", "POST", { Host: "evil.example.com" });
check("nor another host in the headers", lastLine(), /the header Host cannot be sent/);
ask("result", "https://one.example.com/", "x", "POST", { "X-A": "1\r\nHost: evil" });
check("nor a second header in one", lastLine(), /the header X-A cannot be sent/);
ask("result", "https://one.example.com/", "x".repeat(1100000));
check("nor too much", lastLine(), /the body is larger than 1 MB/);
check("none of these was asked for", asked().length, 0);

// ================= The answer
webAnswer("news", 200, "Ω ok");
check("comes as an event", lastLine(), /ANSWER news 200 4 Ω ok/);
webAnswer("news", 0, "no answer in time");
check("and so does none", lastLine(), /ANSWER news 0 17 no answer in time/);
