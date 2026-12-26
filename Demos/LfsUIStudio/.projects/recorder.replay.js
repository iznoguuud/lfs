// recorder.replay.js: runs a project on a race that was driven in LFS: plays a recording exported by recorder.lfsproj
// into it, in the LFS Emulator, then prints the project's messages and the buttons it left on the screen. A script
// error is a check that fails.
// Run it: LfsUIRunnerCon.exe recorder.replay.js server=Local project=coach.lfsproj speed=4
//   server=   the server of insim.ini it was recorded on: the exports are in recorder.data\<server> beside this file
//   project=  the project to run, else recorder.lfsproj itself
//   number=   the recording's number, else the newest one exported
//   speed=    how many times faster than driven, else 1
//   data=     the folder of the rec_<number>.json files, in the place of server=

include("recording.js");

if (!param("data") && !param("server")) throw new Error("Name the server it was recorded on (server=) or the folder (data=)");
const data = param("data") ? fullPath(param("data")) : `recorder.data\\${param("server")}`;
const exported = listFiles(`${data}\\rec_*.json`).map((file) => Number(/rec_(\d+)\.json$/i.exec(file)?.[1] ?? 0));
const number = Number(param("number", Math.max(0, ...exported)));
if (!number) throw new Error(`No recording is exported in ${data}`);

const recording = readRecording((name) => readFile(`${data}\\${name}.json`), number);
startLfs(recording.session.track);
playRecording(recording, Number(param("speed", 1)));
wait(500);

print("---- Messages");
for (const text of messages()) print(text);
print("---- Buttons");
for (const { clickId, text } of buttons().sort((a, b) => a.clickId - b.clickId)) print(`${clickId} ${text}`);
check(`recording ${number} played: ${recording.items.length} items`, true);
