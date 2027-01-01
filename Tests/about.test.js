// The test of what a project may do by its <about> (about.lfsproj, which says that it sends packets but not that it gives
// commands): a command is refused also when reading the script does not show it.
// Run it: LfsUIRunnerCon.exe about.test.js

startLfs({ host: true });
connectionJoin(5, "bob", "Bob", true);
messages({ clear: true });

typeLine("command", 5);
check("the command is not sent", messages().join(" / "), "");
check("the log tells what is missing", runLog().join("\n"), /sendCommand: .*commands="true" in its <about>/);

typeLine("packet", 5);
check("the packet is sent", sentPackets().map((packet) => packet.type).join(" "), "MST");
