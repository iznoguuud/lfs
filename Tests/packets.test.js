// Tests of packets by the names of their fields (packetFields, sendPacket and packet with an object) and of setupValues,
// on packets.lfsproj. Run it: LfsUIRunnerCon.exe packets.test.js

fastClock();
startLfs("BL1");
joinMe();

const last = (type) => {
  const line = runLog().filter((text) => text.startsWith(`${type} {`)).at(-1);
  return line && JSON.parse(line.slice(type.length + 1));
};
const json = JSON.stringify;
const refused = (run) => {
  try {
    run();
    return "";
  } catch (error) {
    return error.message;
  }
};

// ================= Told
check("a packet that came", json(last("NPL")), /"PLID":1,.*"PName":"Me",.*"CName":"XFG"/);
packet("VTN", [0, 0, 0, 0, 5, 1, 0, 0]);
check("its fields, without the spare bytes", json(last("VTN")), '{"ReqI":0,"UCID":5,"Action":1}');
packet("VTN", { UCID: 7, action: 2 });
check("by their names, in any case", json(last("VTN")), '{"ReqI":0,"UCID":7,"Action":2}');
packet("SMALL", { ReqI: 3, SubT: 6, UVal: 4000000000 });
check("a large number without a sign", json(last("SMALL")), '{"ReqI":3,"SubT":6,"UVal":4000000000}');
packet("MAL", { UCID: 2, SkinID: ["C52608", "0000AB"] });
check("a list has its number", json(last("MAL")), '{"ReqI":0,"NumM":2,"UCID":2,"Flags":0,"SkinID":["C52608","0000AB"]}');
packet("MAL", {});
check("an empty one too", json(last("MAL")), '{"ReqI":0,"NumM":0,"UCID":0,"Flags":0,"SkinID":[]}');
packet("SLC", { UCID: 2, CName: "XRG" });
check("a car's code", json(last("SLC")), '{"ReqI":0,"UCID":2,"CName":"XRG"}');
packet("SLC", { UCID: 2 });
check("no car", json(last("SLC")), '{"ReqI":0,"UCID":2,"CName":""}');
packet("CON", { SpClose: 10, Time: 5, A: { PLID: 1, Steer: -20, X: -160 }, B: { PLID: 2, Y: 32 } });
const contact = last("CON");
check("fields in fields", [contact.A.PLID, contact.A.Steer, contact.A.X, contact.B.PLID, contact.B.Y].join(), "1,-20,-160,2,32");
packet("AXM", { PMOAction: 1, Info: [{ X: 16, Y: -16, Index: 20 }, { Heading: 128 }] });
const objects = last("AXM");
check("several of them", `${objects.NumO} ${json(objects.Info[0])} ${objects.Info[1].Heading}`, '2 {"X":16,"Y":-16,"Zbyte":0,"Flags":0,"Index":20,"Heading":0} 128');
packet("ACR", { UCID: 1, Admin: 1, Result: 1, Text: "/restart" });
check("a text", last("ACR").Text, "/restart");
packet("CIM", { UCID: 0, Mode: 3 });
check("one of eight bytes", json(last("CIM")), '{"ReqI":0,"UCID":0,"Mode":3,"SubMode":0,"SelType":0}');
packet("ISM", { Host: 1, HName: "^1Ελλάδα" });
check("a text in another alphabet", last("ISM").HName, "Ελλάδα");
check("the same both ways", json(packetFields("REO", [0, 0, 0, 2, 9, 8])), '{"ReqI":0,"NumP":2,"PLID":[9,8]}');
check("a number with a fraction", packetFields("CPP", { FOV: 45.5, Pos: { Z: -65536 } }).FOV, 45.5);

// ================= Sent
const sent = (type, fields) => {
  sentPackets({ clear: true });
  sendPacket(type, fields);
  const [one] = sentPackets();
  return `${one.type} ${one.data.length} ${json(packetFields(one.type, one.data))}`;
};
check("sent by names", sent("SCC", { ViewPLID: 5, InGameCam: 255 }), 'SCC 8 {"ReqI":0,"ViewPLID":5,"InGameCam":255}');
check("a text as long as it is", sent("MTC", { UCID: 0, Msg: "hello" }), /^MTC 16 .*"Msg":"hello"/);
check("a list", sent("MAL", { SkinID: ["C52608"] }), 'MAL 12 {"ReqI":0,"NumM":1,"UCID":0,"Flags":0,"SkinID":["C52608"]}');
check("handicaps", sent("PLH", { HCaps: [{ PLID: 1, Flags: 3, H_Mass: 20 }] }), /^PLH 8 .*"H_Mass":20/);
check("inputs", sent("AIC", { PLID: 9, Inputs: [{ Input: 1, Value: 500 }, { Input: 2 }] }), /^AIC 12 .*"Value":500/);
check("true is 1", sent("SFP", { Flag: 8, OffOn: true }), 'SFP 8 {"ReqI":0,"Flag":8,"OffOn":1}');
check("the grid keeps its size", sent("REO", { PLID: [3, 1, 2] }), /^REO 52 .*"NumP":3,"PLID":\[3,1,2\]/);
check("the bytes as ever", sent("TTC", [0, 0, 5, 1]), /^TTC 8 {"ReqI":5,"SubT":1/);

// ================= Refused
check("a name there is not", refused(() => sendPacket("SCC", { Plid: 5 })), /"Plid" is none of ViewPLID, InGameCam, ReqI/);
check("too large", refused(() => sendPacket("SCC", { ViewPLID: 256 })), /ViewPLID is 256, not a whole number from 0 to 255/);
check("half a one", refused(() => sendPacket("SCC", { ViewPLID: 1.5 })), /ViewPLID is 1[.,]5, not a whole number/);
check("a text for a number", refused(() => sendPacket("SCC", { ViewPLID: "me" })), /ViewPLID is "me", no number/);
check("a text too long", refused(() => sendPacket("MST", { Msg: "x".repeat(64) })), /Msg has 63 bytes at most, not 64/);
check("a list too long", refused(() => sendPacket("MAL", { SkinID: Array(121).fill("C52608") })), /at most|more than/);
check("no list", refused(() => sendPacket("MAL", { SkinID: "C52608" })), /SkinID takes an array/);
check("no object", refused(() => packet("CON", { A: 5 })), /A takes an object/);
check("the end of the connection", refused(() => sendPacket("TINY", { SubT: 2 })), /this would end the connection/);
check("the program's own", refused(() => sendPacket("ISI", { Admin: "x" })), /this would end the connection/);
check("one LFS does not take", refused(() => sendPacket("LAP", { PLID: 1 })), /LFS takes no packet "LAP"/);
check("one there is not", refused(() => sendPacket("XYZ", { PLID: 1 })), /LFS takes no packet "XYZ"/);
check("its fields neither", refused(() => packetFields("XYZ", [])), /there is no packet "XYZ"/);
check("neither object nor array", refused(() => packetFields("VTN", "x")), /an object of its fields or an array/);

// ================= A setup: LFS's own FBM_RACE_blackwood
const FBM = "81003203000016440506000014554000010100326062103bc72876216b19f1150000ef7b00001405af47613e00606a4700a08c4500a08c450000fa45000000000d1400002b2b000a03021e149b009b001f856b3e00c82f4700c05a4500409c450050c34600000000083c00003737000602011919a000a000";
setup(1, "FBM", 40, FBM);
const fbm = last("setup");
check("what it says of the car", [fbm.symmetricWheels, fbm.abs, fbm.tyreMaker, fbm.brakeStrength, fbm.brakeBalance].join(), "true,false,Michelin,600,64");
check("its gears", `${fbm.gears.join()} ${fbm.finalDrive}`, "3.19,2.115,1.615,1.415,1.195,1.1,0.5 3.889");
check("an axle", [fbm.front.stiffness, fbm.front.toe, fbm.front.tyre, fbm.front.camber.join("/"), fbm.rear.pressure.join("/")].join(), /^45,-0.1,R1,1\/1,\d+\/\d+$/);
check("nobody beside the driver", json(fbm.passengers), '{"front":"","rearLeft":"","rearMiddle":"","rearRight":""}');
check("cut short", refused(() => setupValues(FBM.slice(2))), /a setup has 240 digits/);
check("no digits", refused(() => setupValues("x".repeat(240))), /hexadecimal digits only/);
