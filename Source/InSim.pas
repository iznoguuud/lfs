{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit InSim;

// InSim of LFS 0.8D: https://www.lfs.net/programmer/insim

interface

uses
  Types, WinSock;

const
  // Version of the InSim protocol (LFS 0.8B and later). LFS does not send IS_CON, IS_OBH,
  // IS_HLV, IS_RIP, IS_REO and IS_PLH to a program asking for an older version.
  INSIM_VERSION = 10;

type
  Vector = packed record
    X, Y, Z: single; // 3D vector representation using single-precision floats
  end;

  Vec = packed record
    X, Y, Z: integer; // 3D vector representation using integers
  end;

type
  TPacketHeader = packed record
    Size: byte; // Size of the packet
    _Type: byte; // Packet type (should be ISP_ISI)
    ReqI: byte; // Request ID (0 unless this is a reply to a request)
    Zero: byte; // Always zero
  end;

  IS_ISI = packed record
    Size: byte; // Size of the packet
    _Type: byte; // Packet type (should be ISP_ISI)
    ReqI: byte; // Request ID (0 unless this is a reply to a request)
    Zero: byte; // Always zero
    UDPPort: word; // Port for UDP replies from LFS (0 to use TCP only)
    Flags: word; // Bit flags for options (e.g., NLP, MCI, CON)
    InSimVer: byte; // Version of InSim protocol
    Prefix: byte; // Special host message prefix character
    Interval: word; // Time in ms between NLP or MCI packets (0 = none)
    Admin: array[0..15] of AnsiChar; // Admin password (if needed)
    IName: array[0..15] of AnsiChar; // A short name for your program
  end;

const
  // Bit flags for the Flags field in IS_ISI
  ISF_RES_0 = 1;
  ISF_RES_1 = 2;
  ISF_LOCAL = 4;
  ISF_MSO_COLS = 8;
  ISF_NLP = 16;
  ISF_MCI = 32;
  ISF_CON = 64;
  ISF_OBH = 128;
  ISF_HLV = 256;
  ISF_AXM_LOAD = 512;
  ISF_AXM_EDIT = 1024;
  ISF_REQ_JOIN = 2048;
  ISF_SET = 4096; // receive IS_SET when a player sends a setup

const
  // Packet types
  ISP_NONE = 0;
  ISP_ISI = 1;
  ISP_VER = 2;
  ISP_TINY = 3;
  ISP_SMALL = 4;
  ISP_STA = 5;
  ISP_SCH = 6;
  ISP_SFP = 7;
  ISP_SCC = 8;
  ISP_CPP = 9;
  ISP_ISM = 10;
  ISP_MSO = 11;
  ISP_III = 12;
  ISP_MST = 13;
  ISP_MTC = 14;
  ISP_MOD = 15;
  ISP_VTN = 16;
  ISP_RST = 17;
  ISP_NCN = 18;
  ISP_CNL = 19;
  ISP_CPR = 20;
  ISP_NPL = 21;
  ISP_PLP = 22;
  ISP_PLL = 23;
  ISP_LAP = 24;
  ISP_SPX = 25;
  ISP_PIT = 26;
  ISP_PSF = 27;
  ISP_PLA = 28;
  ISP_CCH = 29;
  ISP_PEN = 30;
  ISP_TOC = 31;
  ISP_FLG = 32;
  ISP_PFL = 33;
  ISP_FIN = 34;
  ISP_RES = 35;
  ISP_REO = 36;
  ISP_NLP = 37;
  ISP_MCI = 38;
  ISP_MSX = 39;
  ISP_MSL = 40;
  ISP_CRS = 41;
  ISP_BFN = 42;
  ISP_AXI = 43;
  ISP_AXO = 44;
  ISP_BTN = 45;
  ISP_BTC = 46;
  ISP_BTT = 47;
  ISP_RIP = 48;
  ISP_SSH = 49;
  ISP_CON = 50;
  ISP_OBH = 51;
  ISP_HLV = 52;
  ISP_PLC = 53;
  ISP_AXM = 54;
  ISP_ACR = 55;
  ISP_HCP = 56;
  ISP_NCI = 57;
  ISP_JRR = 58;
  ISP_UCO = 59;
  ISP_OCO = 60;
  ISP_TTC = 61;
  ISP_SLC = 62;
  ISP_CSC = 63;
  ISP_CIM = 64;
  ISP_MAL = 65;
  ISP_PLH = 66;
  ISP_IPB = 67;
  ISP_AIC = 68;
  ISP_AII = 69;
  ISP_SET = 70;

const
  // The packet types by their names, without ISP_
  ISP_NAMES: array[ISP_NONE..ISP_SET] of string = (
    'NONE', 'ISI', 'VER', 'TINY', 'SMALL', 'STA', 'SCH', 'SFP', 'SCC', 'CPP', 'ISM', 'MSO', 'III', 'MST', 'MTC',
    'MOD', 'VTN', 'RST', 'NCN', 'CNL', 'CPR', 'NPL', 'PLP', 'PLL', 'LAP', 'SPX', 'PIT', 'PSF', 'PLA', 'CCH', 'PEN',
    'TOC', 'FLG', 'PFL', 'FIN', 'RES', 'REO', 'NLP', 'MCI', 'MSX', 'MSL', 'CRS', 'BFN', 'AXI', 'AXO', 'BTN', 'BTC',
    'BTT', 'RIP', 'SSH', 'CON', 'OBH', 'HLV', 'PLC', 'AXM', 'ACR', 'HCP', 'NCI', 'JRR', 'UCO', 'OCO', 'TTC', 'SLC',
    'CSC', 'CIM', 'MAL', 'PLH', 'IPB', 'AIC', 'AII', 'SET');

  // Descriptions for each packet type
  ISP_DESC: array[ISP_NONE..ISP_SET] of string = (
    'not used',
    'insim initialise',
    'version info',
    'multi purpose',
    'multi purpose',
    'state info',
    'single AnsiCharacter',
    'state flags pack',
    'set car camera',
    'cam pos pack',
    'start multiplayer',
    'message out',
    'hidden /i message',
    'type message or /command',
    'message to a connection',
    'set screen mode',
    'vote notification',
    'race start',
    'new connection',
    'connection left',
    'connection renamed',
    'new player (joined race)',
    'player pit (keeps slot in race)',
    'player leave (spectate - loses slot)',
    'lap time',
    'split x time',
    'pit stop start',
    'pit stop finish',
    'pit lane enter / leave',
    'camera changed',
    'penalty given or cleared',
    'take over car',
    'flag (yellow or blue)',
    'player flags (help flags)',
    'finished race',
    'result confirmed',
    'reorder (info or instruction)',
    'node and lap packet',
    'multi car info',
    'type message',
    'message to local computer',
    'car reset',
    'delete buttons / receive button requests',
    'autocross layout information',
    'hit an autocross object',
    'show a button on local or remote screen',
    'sent when a user clicks a button',
    'sent after typing into a button',
    'replay information packet',
    'screenshot',
    'contact between cars (collision report)',
    'contact car + object (collision report)',
    'report incidents that would violate HLVC',
    'player cars',
    'autocross multiple objects',
    'admin command report',
    'car handicaps',
    'new connection - extra info for host',
    'reply to a join request (allow / disallow)',
    'report InSim checkpoint / InSim circle',
    'object control (currently used for lights)',
    'multi purpose - target to connection',
    'connection selected a car',
    'car state changed',
    'connection interface mode',
    'set mods allowed',
    'set player handicaps',
    'set IP bans',
    'set AI control value',
    'info about AI car',
    'output a sent setup'
    );

const
  // Subtypes for TINY packets
  TINY_NONE = 0;
  TINY_VER = 1;
  TINY_CLOSE = 2;
  TINY_PING = 3;
  TINY_REPLY = 4;
  TINY_VTC = 5;
  TINY_SCP = 6;
  TINY_SST = 7;
  TINY_GTM = 8; // get time in ms (SMALL_RTP)
  TINY_GTH = TINY_GTM; // its name before InSim 10
  TINY_MPE = 9;
  TINY_ISM = 10;
  TINY_REN = 11;
  TINY_CLR = 12;
  TINY_NCN = 13;
  TINY_NPL = 14;
  TINY_RES = 15;
  TINY_NLP = 16;
  TINY_MCI = 17;
  TINY_REO = 18;
  TINY_RST = 19;
  TINY_AXI = 20;
  TINY_AXC = 21;
  TINY_RIP = 22;
  TINY_NCI = 23;
  TINY_ALC = 24;
  TINY_AXM = 25;
  TINY_SLC = 26;
  TINY_MAL = 27;
  TINY_PLH = 28;
  TINY_IPB = 29;
  TINY_LCL = 30; // send a SMALL_LCL for the local car's lights

const
  // Subtypes for SMALL packets
  SMALL_NONE = 0;
  SMALL_SSP = 1;
  SMALL_SSG = 2;
  SMALL_VTA = 3;
  SMALL_TMS = 4;
  SMALL_STP = 5;
  SMALL_RTP = 6; // race time in ms (hundredths before InSim 10)
  SMALL_NLI = 7;
  SMALL_ALC = 8;
  SMALL_LCS = 9;
  SMALL_LCL = 10;
  SMALL_AII = 11; // get local AI info (IS_AII); UVal: PLID of a local car

const
  // Subtypes for TTC (Target To Connection) packets
  TTC_NONE = 0;
  TTC_SEL = 1;
  TTC_SEL_START = 2;
  TTC_SEL_STOP = 3;

type
  IS_TINY = packed record
    Size: byte; // Size of packet (4 bytes)
    _Type: byte; // Always ISP_TINY
    ReqI: byte; // Request ID (0 unless this is a reply to a request)
    SubT: byte; // Subtype (e.g., TINY_PING)
  end;

  IS_SMALL = packed record
    Size: byte; // Size of packet (8 bytes)
    _Type: byte; // Always ISP_SMALL
    ReqI: byte; // Request ID (0 unless this is a reply to a request)
    SubT: byte; // Subtype (e.g., SMALL_SSP)
    UVal: dword; // Value (e.g., for SMALL_SSP: Packed Flags)
  end;

  IS_TTC = packed record
    Size: byte; // Size of packet (8 bytes)
    _Type: byte; // Always ISP_TTC
    ReqI: byte; // Request ID (0 unless this is a reply to a request)
    SubT: byte; // Subtype (e.g., TTC_SEL)
    UCID: byte; // Connection's unique id (0 = local)
    B1: byte; // Byte 1
    B2: byte; // Byte 2
    B3: byte; // Byte 3
  end;

  IS_VER = packed record
    Size: byte; // 20 bytes
    _Type: byte; // ISP_VER
    ReqI: byte; // ReqI as received in the request packet
    Zero: byte; // 0
    Version: array[0..7] of AnsiChar; // LFS version, e.g. "0.3G"
    Product: array[0..5] of AnsiChar; // Product name: "DEMO", "S1", "S2", "S3"
    InSimVer: byte; // InSim Version
    Spare: byte; // 0
  end;

  IS_STA = packed record
    Size: byte; // 28 bytes
    _Type: byte; // ISP_STA
    ReqI: byte; // ReqI if replying to a request packet
    Zero: byte; // 0
    ReplaySpeed: single; // 1.0 is normal speed
    Flags: word; // State flags (see below)
    InGameCam: byte; // Which type of camera is selected (see below)
    ViewPLID: byte; // Unique ID of viewed player (0 = none)
    NumP: byte; // Number of players in race
    NumConns: byte; // Number of connections including host
    NumFinished: byte; // Number finished or qualified
    RaceInProg: byte; // 0 - Race not in progress / 1 - Race in progress / 2 - Qualifying
    QualMins: byte; // Qualifying duration (0 if no qualifying)
    RaceLaps: byte; // Race length (laps or minutes; 255: no lap timing)
    Sp2: byte; // 0
    ServerStatus: byte; // 0 - Inactive / 1 - Running
    Track: array[0..5] of AnsiChar; // Short track name
    Weather: byte; // Weather type
    Wind: byte; // Wind speed
  end;

const
  // State flags for IS_STA
  ISS_GAME = 1;
  ISS_REPLAY = 2;
  ISS_PAUSED = 4;
  ISS_SHIFTU = 8;
  ISS_DIALOG = 16;
  ISS_SHIFTU_FOLLOW = 32;
  ISS_SHIFTU_NO_OPT = 64;
  ISS_SHOW_2D = 128;
  ISS_FRONT_END = 256;
  ISS_MULTI = 512;
  ISS_MPSPEEDUP = 1024;
  ISS_WINDOWED = 2048;
  ISS_SOUND_MUTE = 4096;
  ISS_VIEW_OVERRIDE = 8192;
  ISS_VISIBLE = 16384;
  ISS_TEXT_ENTRY = 32768;

type
  IS_SFP = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_SFP
    ReqI: byte; // ReqI if replying to a request packet
    Zero: byte; // 0
    Flag: word; // The state to set or clear
    OffOn: byte; // 0 = off / 1 = on
    Sp3: byte; // 0
  end;

  IS_MOD = packed record
    Size: byte; // 20 bytes
    _Type: byte; // ISP_MOD
    ReqI: byte; // ReqI if replying to a request packet
    Zero: byte; // 0
    Bits16: longint; // Set these bits in the 32-bit palette
    RR: longint; // Reposition range (1 - 5)
    Width: longint; // Width of the interface (640 or 800)
    Height: longint; // Height of the interface (480 or 600)
  end;

  IS_MSO = packed record
    Size: byte; // 12 to 136 bytes
    _Type: byte; // ISP_MSO
    ReqI: byte; // ReqI if replying to a request packet
    MSOData: byte; // Bits 0-3 (MSOData and $0F): code page of the message (LID_x)
    UCID: byte; // Connection's unique id (0 = host)
    PLID: byte; // Player's unique id (if zero, use UCID)
    UserType: byte; // Set to 1 to simulate user message
    TextStart: byte; // Where text starts (2 or 3 normally)
    Msg: array[0..127] of AnsiChar; // The message (128 characters)
  end;

const
  // Message types for IS_MSO
  MSO_SYSTEM = 0;
  MSO_USER = 1;
  MSO_PREFIX = 2;
  MSO_O = 3;
  MSO_NUM = 4;

const
  // Code pages (MSOData of IS_MSO), with their Windows code page
  LID_LATIN = 0; // 1252
  LID_EUROPEAN = 1; // 1250
  LID_TURKISH = 2; // 1254
  LID_BALTIC = 3; // 1257
  LID_JAPANESE = 4; // 932
  LID_CYRILLIC = 5; // 1251
  LID_GREEK = 6; // 1253
  LID_TRADITIONAL_CHINESE = 7; // 950
  LID_SIMPLIFIED_CHINESE = 8; // 936
  LID_KOREAN = 9; // 949
  LID_NUM_CP = 10;
  LID_CODE_PAGES: array[0..LID_NUM_CP - 1] of Word = (1252, 1250, 1254, 1257, 932, 1251, 1253, 950, 936, 949);

type
  IS_III = packed record
    Size: byte; // 72 bytes
    _Type: byte; // ISP_III
    ReqI: byte; // ReqI if replying to a request packet
    Zero: byte; // 0
    UCID: byte; // Connection's unique id (0 = host)
    PLID: byte; // Player's unique id (if zero, use UCID)
    Sp2: byte;
    Sp3: byte;
    Msg: array[0..63] of AnsiChar; // 64 characters - last byte must be zero
  end;

  IS_ACR = packed record
    Size: byte; // 72 bytes
    _Type: byte; // ISP_ACR
    ReqI: byte; // 0
    Zero: byte; // 0
    UCID: byte; // Connection's unique id (0 = host)
    Admin: byte; // Set if user is an admin
    Result: byte; // 1 - processed / 2 - rejected / 3 - unknown command
    Sp3: byte;
    Text: array[0..63] of AnsiChar; // 64 characters - last byte must be zero
  end;

  IS_MST = packed record
    Size: byte; // 68 bytes
    _Type: byte; // ISP_MST
    ReqI: byte; // 0
    Zero: byte; // 0
    Msg: array[0..63] of AnsiChar; // 64 characters - last byte must be zero
  end;

  IS_MSX = packed record
    Size: byte; // 100 bytes
    _Type: byte; // ISP_MSX
    ReqI: byte; // 0
    Zero: byte; // 0
    Msg: array[0..95] of AnsiChar; // 96 characters - last byte must be zero
  end;

  IS_MSL = packed record
    Size: byte; // 132 bytes
    _Type: byte; // ISP_MSL
    ReqI: byte; // 0
    Sound: byte; // Sound effect (see Message Sounds below)
    Msg: array[0..127] of AnsiChar; // 128 characters - last byte must be zero
  end;

  IS_MTC = packed record
    Size: byte; // 8 + TEXT_SIZE (TEXT_SIZE = 4, 8, 12... 128)
    _Type: byte; // ISP_MTC
    ReqI: byte; // 0
    Sound: byte; // Sound effect (see Message Sounds below)
    UCID: byte; // Connection's unique id (0 = host / 255 = all)
    PLID: byte; // Player's unique id (if zero, use UCID)
    Sp2: byte;
    Sp3: byte;
    Msg: array[0..127] of AnsiChar; // Up to 128 characters of text - last byte must be zero
  end;

const
  // Message Sounds (for Sound byte)
  SND_SILENT = 0;
  SND_MESSAGE = 1;
  SND_SYSMESSAGE = 2;
  SND_INVALIDKEY = 3;
  SND_ERROR = 4;
  SND_NUM = 5;

type
  IS_SCH = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_SCH
    ReqI: byte; // 0
    Zero: byte; // 0
    CharB: byte; // Key to press
    Flags: byte; // Bit 0: SHIFT / Bit 1: CTRL
    Spare2: byte;
    Spare3: byte;
  end;

const
  // Switches bits for SMALL_LCS
  LCS_SET_SIGNALS = 1;
  LCS_SET_FLASH = 2;
  LCS_SET_HEADLIGHTS = 4;
  LCS_SET_HORN = 8;
  LCS_SET_SIREN = $10;

const
  // Switches bits for SMALL_LCL
  LCL_SET_SIGNALS = 1;
  LCL_SPARE_2 = 2;
  LCL_SET_LIGHTS = 4;
  LCL_SPARE_8 = 8;
  LCL_SET_FOG_REAR = $10;
  LCL_SET_FOG_FRONT = $20;
  LCL_SET_EXTRA = $40;

type
  IS_ISM = packed record
    Size: byte; // 40 bytes
    _Type: byte; // ISP_ISM
    ReqI: byte; // Usually 0 / or if a reply: ReqI as received in the TINY_ISM
    Zero: byte; // 0
    Host: byte; // 0 = guest / 1 = host
    Sp1: byte;
    Sp2: byte;
    Sp3: byte;
    HName: array[0..31] of AnsiChar; // The name of the host joined or started
  end;

const
  // Vote Actions
  VOTE_NONE = 0;
  VOTE_END = 1;
  VOTE_RESTART = 2;
  VOTE_QUALIFY = 3;
  VOTE_NUM = 4;

type
  IS_VTN = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_VTN
    ReqI: byte; // 0
    Zero: byte; // 0
    UCID: byte; // Connection's unique id
    Action: byte; // VOTE_X (Vote Action as defined above)
    Spare2: byte;
    Spare3: byte;
  end;

  IS_PLC = packed record
    Size: byte; // 12 bytes
    _Type: byte; // ISP_PLC
    ReqI: byte; // 0
    Zero: byte; // 0
    UCID: byte; // Connection's unique id (0 = host / 255 = all)
    Sp1: byte;
    Sp2: byte;
    Sp3: byte;
    Cars: dword; // Allowed cars - see below
  end;

  CarHCP = packed record
    H_Mass: byte; // 0 to 200 - added mass (kg)
    H_TRes: byte; // 0 to 50 - intake restriction
  end;

  IS_HCP = packed record
    Size: byte; // 68 bytes
    _Type: byte; // ISP_HCP
    ReqI: byte; // 0
    Zero: byte; // 0
    Info: array[0..31] of CarHCP; // H_Mass and H_TRes for each car: XF GTI = 0 / XR GT = 1 etc
  end;

  PlayerHCap = packed record
    PLID: byte; // Player's unique id
    Flags: byte; // Bit 0: set Mass / Bit 1: set TRes (e.g. Flags=3 to set both) / Bit 7: silent
    H_Mass: byte; // 0 to 200 - added mass (kg)
    H_TRes: byte; // 0 to 50 - intake restriction
  end;

const
  PLH_MAX_PLAYERS = 48;

type
  IS_PLH = packed record
    Size: byte; // 4 + NumP * 4
    _Type: byte; // ISP_PLH
    ReqI: byte; // 0 unless this is a reply to a TINY_PLH request
    NumP: byte; // Number of players in this packet
    HCaps: array[0..(PLH_MAX_PLAYERS) - 1] of PlayerHCap; // 0 to PLH_MAX_PLAYERS (NumP)
  end;

  IS_RST = packed record
    Size: byte; // 28 bytes
    _Type: byte; // ISP_RST
    ReqI: byte; // 0 unless this is a reply to an TINY_RST request
    Zero: byte; // 0
    RaceLaps: byte; // 0 if qualifying / 255: no lap timing
    QualMins: byte; // 0 if race
    NumP: byte; // Number of players in race
    Timing: byte; // Lap timing (see below)
    Track: array[0..5] of AnsiChar; // Short track name
    Weather: byte;
    Wind: byte;
    Flags: word; // Race flags (must pit, can reset, etc - see below)
    NumNodes: word; // Total number of nodes in the path
    Finish: word; // Node index - finish line
    Split1: word; // Node index - split 1
    Split2: word; // Node index - split 2
    Split3: word; // Node index - split 3
  end;

const
  // Race flags (Flags of IS_RST)
  HOSTF_CAN_VOTE = 1;
  HOSTF_CAN_SELECT = 2;
  HOSTF_MID_RACE = 32;
  HOSTF_MUST_PIT = 64;
  HOSTF_CAN_RESET = 128;
  HOSTF_FCV = $100;
  HOSTF_CRUISE = $200;
  HOSTF_SHOW_FUEL = $400;
  HOSTF_CAN_REFUEL = $800;
  HOSTF_ALLOW_MODS = $1000;
  HOSTF_UNAPPROVED = $2000;
  HOSTF_TEAMARROWS = $4000;
  HOSTF_NO_FLOOD = $8000;

type
  IS_NCN = packed record
    Size: byte; // 56 bytes
    _Type: byte; // ISP_NCN
    ReqI: byte; // 0 unless this is a reply to a TINY_NCN request
    UCID: byte; // New connection's unique id (0 = host)
    UName: array[0..23] of AnsiChar; // Username
    PName: array[0..23] of AnsiChar; // Nickname
    Admin: byte; // 1 if admin
    Total: byte; // Number of connections including host
    Flags: byte; // Bit 2: remote
    Sp3: byte;
  end;

const
  // Flags byte of IS_NCN
  NCN_REMOTE = 4; // another computer's

type
  IS_NCI = packed record
    Size: byte; // 16 bytes
    _Type: byte; // ISP_NCI
    ReqI: byte; // 0 unless this is a reply to a TINY_NCI request
    UCID: byte; // Connection's unique id (0 = host)
    Language: byte; // See below: Languages
    License: byte; // 0:demo / 1:S1 ...
    Sp2: byte;
    Sp3: byte;
    UserID: dword; // LFS UserID
    IPAddress: dword;
  end;

  IS_SLC = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_SLC
    ReqI: byte; // 0 unless this is a reply to a TINY_SLC request
    UCID: byte; // Connection's unique id (0 = host)
    CName: array[0..3] of AnsiChar; // Car name
  end;

const
  MAL_MAX_MODS = 120;

type
  IS_MAL = packed record
    Size: byte; // 8 + NumM * 4
    _Type: byte; // ISP_MAL
    ReqI: byte; // 0 unless this is a reply to a TINY_MAL request
    NumM: byte; // Number of mods in this packet
    UCID: byte; // Unique id of the connection that updated the list
    Flags: byte; // Zero (for now)
    Sp2: byte;
    Sp3: byte;
    SkinID: array[0..(MAL_MAX_MODS) - 1] of dword; // SkinID of each mod in compressed format, 0 to MAL_MAX_MODS (NumM)
  end;

const
  IPB_MAX_BANS = 120;

type
  IS_IPB = packed record
    Size: byte; // 8 + NumB * 4
    _Type: byte; // ISP_IPB
    ReqI: byte; // 0 unless this is a reply to a TINY_IPB request
    NumB: byte; // Number of bans in this packet
    Sp0: byte;
    Sp1: byte;
    Sp2: byte;
    Sp3: byte;
    BanIPs: array[0..(IPB_MAX_BANS) - 1] of in_addr; // IP addresses, 0 to IPB_MAX_BANS (NumB)
  end;

  IS_CIM = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_CIM
    ReqI: byte; // 0
    UCID: byte; // Connection's unique id (0 = local)
    Mode: byte; // Mode identifier (see below)
    SubMode: byte; // Submode identifier (see below)
    SelType: byte; // Selected object type (see below)
    Sp3: byte;
  end;

const
  // Mode identifiers
  CIM_NORMAL = 0;
  CIM_OPTIONS = 1;
  CIM_HOST_OPTIONS = 2;
  CIM_GARAGE = 3;
  CIM_CAR_SELECT = 4;
  CIM_TRACK_SELECT = 5;
  CIM_SHIFTU = 6;
  CIM_NUM = 7;

const
  // Submode identifiers for CIM_NORMAL
  NRM_NORMAL = 0;
  NRM_WHEEL_TEMPS = 1;
  NRM_WHEEL_DAMAGE = 2;
  NRM_LIVE_SETTINGS = 3;
  NRM_PIT_INSTRUCTIONS = 4;
  NRM_NUM = 5;

const
  // Submode identifiers for CIM_GARAGE
  GRG_INFO = 0;
  GRG_COLOURS = 1;
  GRG_BRAKE_TC = 2;
  GRG_SUSP = 3;
  GRG_STEER = 4;
  GRG_DRIVE = 5;
  GRG_TYRES = 6;
  GRG_AERO = 7;
  GRG_PASS = 8;
  GRG_NUM = 9;

const
  // Submode identifiers for CIM_SHIFTU
  FVM_PLAIN = 0;
  FVM_BUTTONS = 1;
  FVM_EDIT = 2;
  FVM_NUM = 3;

const
  MARSH_IS_CP = 252;
  MARSH_IS_AREA = 253;
  MARSH_MARSHAL = 254;
  MARSH_ROUTE = 255;

type
  IS_CNL = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_CNL
    ReqI: byte; // 0
    UCID: byte; // Unique id of the connection which left
    Reason: byte; // Leave reason (see below)
    Total: byte; // Number of connections including host
    Sp2: byte;
    Sp3: byte;
  end;

  IS_CPR = packed record
    Size: byte; // 36 bytes
    _Type: byte; // ISP_CPR
    ReqI: byte; // 0
    UCID: byte; // Unique id of the connection
    PName: array[0..23] of AnsiChar; // New name
    Plate: array[0..7] of AnsiChar; // Number plate - NO ZERO AT END!
  end;

  IS_NPL = packed record
    Size: byte; // 76 bytes
    _Type: byte; // ISP_NPL
    ReqI: byte; // 0 unless this is a reply to an TINY_NPL request
    PLID: byte; // Player's newly assigned unique id
    UCID: byte; // Connection's unique id
    PType: byte; // Bit 0: female / Bit 1: AI / Bit 2: remote
    Flags: word; // Player flags
    PName: array[0..23] of AnsiChar; // Nickname
    Plate: array[0..7] of AnsiChar; // Number plate - NO ZERO AT END!
    CName: array[0..3] of AnsiChar; // Car name
    SName: array[0..15] of AnsiChar; // Skin name - MAX_CAR_TEX_NAME
    Tyres: array[0..3] of byte; // Compounds
    H_Mass: byte; // Added mass (kg)
    H_TRes: byte; // Intake restriction
    Model: byte; // Driver model
    Pass: byte; // Passengers byte
    RWAdj: byte; // Low 4 bits: tyre width reduction (rear)
    FWAdj: byte; // Low 4 bits: tyre width reduction (front)
    RIFlags: byte; // Racer info flags: RIF_x
    Sp3: byte;
    SetF: byte; // Setup flags (see below)
    NumP: byte; // Number in race - ZERO if this is a join request
    Config: byte; // Configuration (see below)
    Fuel: byte; // /showfuel yes: fuel percent / no: 255
  end;

const
  // PType byte of IS_NPL
  PTYPE_FEMALE = 1;
  PTYPE_AI = 2;
  PTYPE_REMOTE = 4;

const
  // Setup flags (for SetF byte)
  SETF_SYMM_WHEELS = 1;
  SETF_TC_ENABLE = 2;
  SETF_ABS_ENABLE = 4;

const
  // RIFlags byte of IS_NPL: racer info flags
  RIF_LATE_START = 1; // joined after the race started
  RIF_RESERVED_2 = 2;
  RIF_RESERVED_4 = 4;
  RIF_SAI_NON_SOLID = 8; // unmovable object without collision
  RIF_SAI_0 = $10; // SAI type, two bits: (RIFlags and RIF_SAI_MASK) shr RIF_SAI_SHIFTS
  RIF_SAI_1 = $20;
  RIF_SAI_MASK = RIF_SAI_0 or RIF_SAI_1;
  RIF_SAI_SHIFTS = 4;

  // SAI type (static AI / unmovable objects)
  SAI_MOVE = 0; // movable
  SAI_FLOAT = 1; // unmovable, floating
  SAI_GROUND = 2; // unmovable, at ground level
  SAI_ANGLE = 3; // unmovable, at ground level and ground angle
  SAI_NUM = 4;

type
  IS_PLP = packed record
    Size: byte; // 4 bytes
    _Type: byte; // ISP_PLP
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
  end;

  IS_PLL = packed record
    Size: byte; // 4 bytes
    _Type: byte; // ISP_PLL
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
  end;

  IS_CRS = packed record
    Size: byte; // 4 bytes
    _Type: byte; // ISP_CRS
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
  end;

  IS_LAP = packed record
    Size: byte; // 20 bytes
    _Type: byte; // ISP_LAP
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    LTime: dword; // Lap time (ms)
    ETime: dword; // Total time (ms)
    LapsDone: word; // Laps completed
    Flags: word; // Player flags
    Sp0: byte;
    Penalty: byte; // Current penalty value (see below)
    NumStops: byte; // Number of pit stops
    Fuel200: byte; // /showfuel yes: double fuel percent / no: 255
  end;

  IS_SPX = packed record
    Size: byte; // 16 bytes
    _Type: byte; // ISP_SPX
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    STime: dword; // Split time (ms)
    ETime: dword; // Total time (ms)
    Split: byte; // Split number 1, 2, 3
    Penalty: byte; // Current penalty value (see below)
    NumStops: byte; // Number of pit stops
    Fuel200: byte; // /showfuel yes: double fuel percent / no: 255
  end;

  IS_PIT = packed record
    Size: byte; // 24 bytes
    _Type: byte; // ISP_PIT
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    LapsDone: word; // Laps completed
    Flags: word; // Player flags
    FuelAdd: byte; // /showfuel yes: fuel added percent / no: 255
    Penalty: byte; // Current penalty value (see below)
    NumStops: byte; // Number of pit stops
    Sp3: byte;
    Tyres: array[0..3] of byte; // Tyres changed
    Work: dword; // Pit work
    Spare: dword;
  end;

  IS_PSF = packed record
    Size: byte; // 12 bytes
    _Type: byte; // ISP_PSF
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    STime: dword; // Stop time (ms)
    Spare: dword;
  end;

  IS_PLA = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_PLA
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    Fact: byte; // Pit lane fact (see below)
    Sp1: byte;
    Sp2: byte;
    Sp3: byte;
  end;

  IS_CCH = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_CCH
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    Camera: byte; // View identifier (see below)
    Sp1: byte;
    Sp2: byte;
    Sp3: byte;
  end;

  IS_PEN = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_PEN
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    OldPen: byte; // Old penalty value (see below)
    NewPen: byte; // New penalty value (see below)
    Reason: byte; // Penalty reason (see below)
    Sp3: byte;
  end;

  IS_TOC = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_TOC
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    OldUCID: byte; // Old connection's unique id
    NewUCID: byte; // New connection's unique id
    Sp2: byte;
    Sp3: byte;
  end;

  IS_FLG = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_FLG
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    OffOn: byte; // 0 = off / 1 = on
    Flag: byte; // 1 = given blue / 2 = causing yellow
    CarBehind: byte; // Unique id of obstructed player
    Sp3: byte;
  end;

  IS_PFL = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_PFL
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    Flags: word; // Player flags (see below)
    Spare: word;
  end;

  IS_FIN = packed record
    Size: byte; // 20 bytes
    _Type: byte; // ISP_FIN
    ReqI: byte; // 0
    PLID: byte; // Player's unique id (0 = player left before result was sent)
    TTime: dword; // Race time (ms)
    BTime: dword; // Best lap (ms)
    SpA: byte;
    NumStops: byte; // Number of pit stops
    Confirm: byte; // Confirmation flags: disqualified etc - see below
    SpB: byte;
    LapsDone: word; // Laps completed
    Flags: word; // Player flags: help settings etc - see below
  end;

  IS_RES = packed record
    Size: byte; // 84 bytes
    _Type: byte; // ISP_RES
    ReqI: byte; // 0 unless this is a reply to a TINY_RES request
    PLID: byte; // Player's unique id (0 = player left before result was sent)
    UName: array[0..23] of AnsiChar; // Username
    PName: array[0..23] of AnsiChar; // Nickname
    Plate: array[0..7] of AnsiChar; // Number plate - NO ZERO AT END!
    CName: array[0..3] of AnsiChar; // Skin prefix
    TTime: dword; // (ms) Race or autocross: total time / qualify: session time
    BTime: dword; // (ms) Best lap
    SpA: byte;
    NumStops: byte; // Number of pit stops
    Confirm: byte; // Confirmation flags: disqualified etc - see below
    SpB: byte;
    LapsDone: word; // Laps completed
    Flags: word; // Player flags: help settings etc - see below
    ResultNum: byte; // Finish or qualify pos (0 = win / 255 = not added to table)
    NumRes: byte; // Total number of results (qualify doesn't always add a new one)
    PSeconds: word; // Penalty time in seconds (already included in race time)
  end;

const
  REO_MAX_PLAYERS = 48;

type
  IS_REO = packed record
    Size: byte; // 52 bytes
    _Type: byte; // ISP_REO
    ReqI: byte; // 0 unless this is a reply to an TINY_REO request
    NumP: byte; // Number of players in race
    PLID: array[0..REO_MAX_PLAYERS - 1] of byte; // All PLIDs in new order
  end;

const
  // Pit Lane Facts
  PITLANE_EXIT = 0;
  PITLANE_ENTER = 1;
  PITLANE_NO_PURPOSE = 2;
  PITLANE_DT = 3;
  PITLANE_SG = 4;
  PITLANE_NUM = 5;

const
  // Pit Work Flags
  PSE_NOTHING = 0;
  PSE_STOP = 1;
  PSE_FR_DAM = 2;
  PSE_FR_WHL = 3;
  PSE_LE_FR_DAM = 4;
  PSE_LE_FR_WHL = 5;
  PSE_RI_FR_DAM = 6;
  PSE_RI_FR_WHL = 7;
  PSE_RE_DAM = 8;
  PSE_RE_WHL = 9;
  PSE_LE_RE_DAM = 10;
  PSE_LE_RE_WHL = 11;
  PSE_RI_RE_DAM = 12;
  PSE_RI_RE_WHL = 13;
  PSE_BODY_MINOR = 14;
  PSE_BODY_MAJOR = 15;
  PSE_SETUP = 16;
  PSE_REFUEL = 17;
  PSE_NUM = 18;

const
  // View identifiers
  VIEW_FOLLOW = 0;
  VIEW_HELI = 1;
  VIEW_CAM = 2;
  VIEW_DRIVER = 3;
  VIEW_CUSTOM = 4;
  VIEW_MAX = 5;

const
  VIEW_ANOTHER = 255;

const
  // Languages
  LFS_ENGLISH = 0;
  LFS_DEUTSCH = 1;
  LFS_PORTUGUESE = 2;
  LFS_FRENCH = 3;
  LFS_SUOMI = 4;
  LFS_NORSK = 5;
  LFS_NEDERLANDS = 6;
  LFS_CATALAN = 7;
  LFS_TURKISH = 8;
  LFS_CASTELLANO = 9;
  LFS_ITALIANO = 10;
  LFS_DANSK = 11;
  LFS_CZECH = 12;
  LFS_RUSSIAN = 13;
  LFS_ESTONIAN = 14;
  LFS_SERBIAN = 15;
  LFS_GREEK = 16;
  LFS_POLSKI = 17;
  LFS_CROATIAN = 18;
  LFS_HUNGARIAN = 19;
  LFS_BRAZILIAN = 20;
  LFS_SWEDISH = 21;
  LFS_SLOVAK = 22;
  LFS_GALEGO = 23;
  LFS_SLOVENSKI = 24;
  LFS_BELARUSSIAN = 25;
  LFS_LATVIAN = 26;
  LFS_LITHUANIAN = 27;
  LFS_TRADITIONAL_CHINESE = 28;
  LFS_SIMPLIFIED_CHINESE = 29;
  LFS_JAPANESE = 30;
  LFS_KOREAN = 31;
  LFS_BULGARIAN = 32;
  LFS_LATINO = 33;
  LFS_UKRAINIAN = 34;
  LFS_INDONESIAN = 35;
  LFS_ROMANIAN = 36;
  LFS_NUM_LANG = 37;

const
  // Leave reasons
  LEAVR_DISCO = 0;
  LEAVR_TIMEOUT = 1;
  LEAVR_LOSTCONN = 2;
  LEAVR_KICKED = 3;
  LEAVR_BANNED = 4;
  LEAVR_SECURITY = 5;
  LEAVR_CPW = 6;
  LEAVR_OOS = 7;
  LEAVR_JOOS = 8;
  LEAVR_HACK = 9;
  LEAVR_NUM = 10;

const
  // Penalty values (VALID means the penalty can now be cleared)
  PENALTY_NONE = 0;
  PENALTY_DT = 1;
  PENALTY_DT_VALID = 2;
  PENALTY_SG = 3;
  PENALTY_SG_VALID = 4;
  PENALTY_30 = 5;
  PENALTY_45 = 6;
  PENALTY_NUM = 7;

const
  // Penalty reasons
  PENR_UNKNOWN = 0;
  PENR_ADMIN = 1;
  PENR_WRONG_WAY = 2;
  PENR_FALSE_START = 3;
  PENR_SPEEDING = 4;
  PENR_STOP_SHORT = 5;
  PENR_STOP_LATE = 6;
  PENR_NUM = 7;

const
  // Player flags
  PIF_LEFTSIDE = 1;
  PIF_RESERVED_2 = 2;
  PIF_RESERVED_4 = 4;
  PIF_AUTOGEARS = 8;
  PIF_SHIFTER = 16;
  PIF_FLEXIBLE_STEER = 32;
  PIF_HELP_B = 64;
  PIF_AXIS_CLUTCH = 128;
  PIF_INPITS = 256;
  PIF_AUTOCLUTCH = 512;
  PIF_MOUSE = 1024;
  PIF_KB_NO_HELP = 2048;
  PIF_KB_STABILISED = 4096;
  PIF_CUSTOM_VIEW = 8192;

const
  // Tyre compounds (4 byte order: rear L, rear R, front L, front R)
  TYRE_R1 = 0;
  TYRE_R2 = 1;
  TYRE_R3 = 2;
  TYRE_R4 = 3;
  TYRE_ROAD_SUPER = 4;
  TYRE_ROAD_NORMAL = 5;
  TYRE_HYBRID = 6;
  TYRE_KNOBBLY = 7;
  TYRE_NUM = 8;

const
  NOT_CHANGED = 255;

const
  // Confirmation flags
  CONF_MENTIONED = 1;
  CONF_CONFIRMED = 2;
  CONF_PENALTY_DT = 4;
  CONF_PENALTY_SG = 8;
  CONF_PENALTY_30 = 16;
  CONF_PENALTY_45 = 32;
  CONF_DID_NOT_PIT = 64;

const
  CONF_DISQ = (CONF_PENALTY_DT or CONF_PENALTY_SG) or CONF_DID_NOT_PIT;
  CONF_TIME = CONF_PENALTY_30 or CONF_PENALTY_45;

type
  ObjectInfo = packed record
    X: smallint;
    Y: smallint;
    Zbyte: byte;
    Flags: byte;
    Index: byte;
    Heading: byte;
  end;

  IS_JRR = packed record
    Size: byte; // 16 bytes
    _Type: byte; // ISP_JRR
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    UCID: byte; // Connection's unique id
    JRRAction: byte; // 1 - allow / 0 - reject (should send message to user)
    Sp2: byte;
    Sp3: byte;
    StartPos: ObjectInfo; // 0: use default start point / Flags = 0x80: set start point
  end;

const
  // Flags of IS_JRR's StartPos: a place given
  OBJECT_POSITION = $80;

const
  // Values for JRRAction byte
  JRR_REJECT = 0;
  JRR_SPAWN = 1;
  JRR_2 = 2;
  JRR_3 = 3;
  JRR_RESET = 4;
  JRR_RESET_NO_REPAIR = 5;
  JRR_6 = 6;
  JRR_7 = 7;

type
  IS_AXI = packed record
    Size: byte; // 40 bytes
    _Type: byte; // ISP_AXI
    ReqI: byte; // 0 unless this is a reply to an TINY_AXI request
    Zero: byte;
    AXStart: byte; // Autocross start position
    NumCP: byte; // Number of checkpoints
    NumO: word; // Number of objects
    LName: array[0..31] of AnsiChar; // The name of the layout last loaded (if loaded locally)
  end;

  IS_AXO = packed record
    Size: byte; // 4 bytes
    _Type: byte; // ISP_AXO
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
  end;

type
  NodeLap = packed record
    Node: word; // Current path node
    Lap: word; // Current lap
    PLID: byte; // Player's unique id
    Position: byte; // Current race position: 0 = unknown, 1 = leader, etc...
  end;

const
  NLP_MAX_CARS = 48;

type
  IS_NLP = packed record
    Size: byte; // 4 + NumP * 6 (PLUS 2 if needed to make it a multiple of 4)
    _Type: byte; // ISP_NLP
    ReqI: byte; // 0 unless this is a reply to an TINY_NLP request
    NumP: byte; // Number of players in race
    Info: array[0..(NLP_MAX_CARS) - 1] of NodeLap; // Node and lap of each player, 1 to NLP_MAX_CARS (NumP)
  end;

  CompCar = packed record
    Node: word; // Current path node
    Lap: word; // Current lap
    PLID: byte; // Player's unique id
    Position: byte; // Current race position: 0 = unknown, 1 = leader, etc...
    Info: byte; // Flags and other info - see below
    Sp3: byte;
    X: integer; // X map (65536 = 1 metre)
    Y: integer; // Y map (65536 = 1 metre)
    Z: integer; // Z alt (65536 = 1 metre)
    Speed: word; // Speed (32768 = 100 m/s)
    Direction: word; // Car's motion if Speed > 0: 0 = world y direction, 32768 = 180 deg
    Heading: word; // Direction of forward axis: 0 = world y direction, 32768 = 180 deg
    AngVel: smallint; // Signed, rate of change of heading: (16384 = 360 deg/s)
  end;

const
  // Info byte - the bits in this byte have the following meanings:
  CCI_BLUE = 1; // This car is in the way of a driver who is a lap ahead
  CCI_YELLOW = 2; // This car is slow or stopped and in a dangerous place
  CCI_OOB = 4; // This car is outside the path
  CCI_RETIRED = 8; // This car has retired (in CompCar only)
  CCI_LAG = 32; // This car is lagging (missing or delayed position packets)
  CCI_FIRST = 64; // This is the first compcar in this set of MCI packets
  CCI_LAST = 128; // This is the last compcar in this set of MCI packets

const
  MCI_MAX_CARS = 16;

type
  IS_MCI = packed record
    Size: byte; // 4 + NumC * 28
    _Type: byte; // ISP_MCI
    ReqI: byte; // 0 unless this is a reply to an TINY_MCI request
    NumC: byte; // Number of valid CompCar structs in this packet
    Info: array[0..(MCI_MAX_CARS) - 1] of CompCar; // Car info for each player, 1 to MCI_MAX_CARS (NumC)
  end;

  CarContact = packed record
    PLID: byte;
    Info: byte; // Like Info byte in CompCar (CCI_BLUE / CCI_YELLOW / CCI_LAG)
    Sp2: byte; // Spare
    Steer: AnsiChar; // Front wheel steer in degrees (right positive)
    ThrBrk: byte; // High 4 bits: throttle / low 4 bits: brake (0 to 15)
    CluHan: byte; // High 4 bits: clutch / low 4 bits: handbrake (0 to 15)
    GearSp: byte; // High 4 bits: gear (15=R) / low 4 bits: spare
    Speed: byte; // m/s
    Direction: byte; // Car's motion if Speed > 0: 0 = world y direction, 128 = 180 deg
    Heading: byte; // Direction of forward axis: 0 = world y direction, 128 = 180 deg
    AccelF: AnsiChar; // m/s^2 longitudinal acceleration (forward positive)
    AccelR: AnsiChar; // m/s^2 lateral acceleration (right positive)
    X: smallint; // Position (1 metre = 16)
    Y: smallint; // Position (1 metre = 16)
  end;

  IS_CON = packed record
    Size: byte; // 44 bytes
    _Type: byte; // ISP_CON
    ReqI: byte; // 0
    Zero: byte;
    SpClose: word; // High 4 bits: reserved / low 12 bits: closing speed (10 = 1 m/s)
    SpW: word;
    Time: dword; // ms since the race was reset (like TINY_GTM)
    A: CarContact;
    B: CarContact;
  end;

  CarContOBJ = packed record
    Direction: byte; // Car's motion if Speed > 0: 0 = world y direction, 128 = 180 deg
    Heading: byte; // Direction of forward axis: 0 = world y direction, 128 = 180 deg
    Speed: byte; // m/s
    Zbyte: byte;
    X: smallint; // Position (1 metre = 16)
    Y: smallint; // Position (1 metre = 16)
  end;

  IS_OBH = packed record
    Size: byte; // 28 bytes
    _Type: byte; // ISP_OBH
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    SpClose: word; // High 4 bits: reserved / low 12 bits: closing speed (10 = 1 m/s)
    SpW: word;
    Time: dword; // ms since the race was reset (like TINY_GTM)
    C: CarContOBJ;
    X: smallint; // As in ObjectInfo
    Y: smallint; // As in ObjectInfo
    Zbyte: byte; // If OBH_LAYOUT is set: Zbyte as in ObjectInfo
    Sp1: byte;
    Index: byte; // AXO_x as in ObjectInfo or zero if it is an unknown object
    OBHFlags: byte; // See below
  end;

const
  // OBHFlags byte
  OBH_LAYOUT = 1; // An added object
  OBH_CAN_MOVE = 2; // A movable object
  OBH_WAS_MOVING = 4; // Was moving before this hit
  OBH_ON_SPOT = 8; // Object in original position

type
  IS_HLV = packed record
    Size: byte; // 20 bytes
    _Type: byte; // ISP_HLV
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    HLVC: byte; // 0: ground / 1: wall / 4: speeding / 5: out of bounds
    Sp1: byte;
    SpW: word;
    Time: dword; // ms since the race was reset (like TINY_GTM)
    C: CarContOBJ;
  end;

  IS_UCO = packed record
    Size: byte; // 28 bytes
    _Type: byte; // ISP_UCO
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    Sp0: byte;
    UCOAction: byte;
    Sp2: byte;
    Sp3: byte;
    Time: dword; // ms since start (as in SMALL_RTP)
    C: CarContOBJ;
    Info: ObjectInfo; // Info about the checkpoint or circle (see below)
  end;

const
  // UCOAction byte
  UCO_CIRCLE_ENTER = 0;
  UCO_CIRCLE_LEAVE = 1;
  UCO_CP_FWD = 2;
  UCO_CP_REV = 3;

type
  IS_CSC = packed record
    Size: byte; // 20 bytes
    _Type: byte; // ISP_CSC
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    Sp0: byte;
    CSCAction: byte;
    Sp2: byte;
    Sp3: byte;
    Time: dword; // ms since start (as in SMALL_RTP)
    C: CarContOBJ;
  end;

const
  // CSCAction byte
  CSC_STOP = 0;
  CSC_START = 1;

type
  IS_OCO = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_OCO
    ReqI: byte; // 0
    Zero: byte;
    OCOAction: byte; // See below
    Index: byte; // See below
    Identifier: byte; // Identify particular start lights objects (0 to 63 or 255 = all)
    Data: byte; // See below
  end;

const
  // OCOAction byte
  OCO_ZERO = 0;
  OCO_1 = 1;
  OCO_2 = 2;
  OCO_3 = 3;
  OCO_LIGHTS_RESET = 4;
  OCO_LIGHTS_SET = 5;
  OCO_LIGHTS_UNSET = 6;
  OCO_NUM = 7;

const
  // Index: the start lights of a layout, of three kinds, and those of the track
  AXO_START_LIGHTS1 = 149;
  AXO_START_LIGHTS2 = 150;
  AXO_START_LIGHTS3 = 151;
  OCO_INDEX_MAIN = 240;

const
  AXM_MAX_OBJECTS = 60;

type
  IS_AXM = packed record
    Size: byte; // 8 + NumO * 8
    _Type: byte; // ISP_AXM
    ReqI: byte; // 0 unless this is a reply to a TINY_AXM request
    NumO: byte; // Number of objects in this packet
    UCID: byte; // Unique id of the connection that sent the packet
    PMOAction: byte; // See below
    PMOFlags: byte; // See below
    Sp3: byte;
    Info: array[0..(AXM_MAX_OBJECTS) - 1] of ObjectInfo; // Info about each object, 0 to AXM_MAX_OBJECTS (NumO)
  end;

const
  // Values for PMOAction byte
  PMO_LOADING_FILE = 0;
  PMO_ADD_OBJECTS = 1;
  PMO_DEL_OBJECTS = 2;
  PMO_CLEAR_ALL = 3;
  PMO_TINY_AXM = 4;
  PMO_TTC_SEL = 5;
  PMO_SELECTION = 6;
  PMO_POSITION = 7;
  PMO_GET_Z = 8;
  PMO_NUM = 9;

const
  // Info about the PMOFlags byte
  PMO_FILE_END = 1;
  PMO_MOVE_MODIFY = 2;
  PMO_SELECTION_REAL = 4;
  PMO_AVOID_CHECK = 8;

type
  IS_SCC = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_SCC
    ReqI: byte; // 0
    Zero: byte;
    ViewPLID: byte; // Unique ID of player to view
    InGameCam: byte; // InGameCam (as reported in StatePack)
    Sp2: byte;
    Sp3: byte;
  end;

  IS_CPP = packed record
    Size: byte; // 32 bytes
    _Type: byte; // ISP_CPP
    ReqI: byte; // Instruction: 0 / or reply: ReqI as received in the TINY_SCP
    Zero: byte;
    Pos: Vec; // Position vector
    H: word; // Heading - 0 points along Y axis
    P: word; // Pitch
    R: word; // Roll
    ViewPLID: byte; // Unique ID of viewed player (0 = none)
    InGameCam: byte; // InGameCam (as reported in StatePack)
    FOV: single; // FOV in degrees
    Time: word; // Time in ms to get there (0 means instant)
    Flags: word; // ISS state flags (see below)
  end;

type
  IS_RIP = packed record
    Size: byte; // 80 bytes
    _Type: byte; // ISP_RIP
    ReqI: byte; // Request: non-zero / reply: same value returned
    Error: byte; // 0 or 1 = OK / other values are listed below
    MPR: byte; // 0 = SPR / 1 = MPR
    Paused: byte; // Request: pause on arrival / reply: paused state
    Options: byte; // Various options - see below
    Sp3: byte;
    CTime: Cardinal; // (ms) request: destination / reply: position
    TTime: Cardinal; // (ms) request: zero / reply: replay length
    RName: array[0..63] of AnsiChar; // Zero or replay name - last byte must be zero
  end;

const
  // Error codes returned in IS_RIP replies:
  RIP_OK = 0;
  RIP_ALREADY = 1;
  RIP_DEDICATED = 2;
  RIP_WRONG_MODE = 3;
  RIP_NOT_REPLAY = 4;
  RIP_CORRUPTED = 5;
  RIP_NOT_FOUND = 6;
  RIP_UNLOADABLE = 7;
  RIP_DEST_OOB = 8;
  RIP_UNKNOWN = 9;
  RIP_USER = 10;
  RIP_OOS = 11;

const
  // Options byte: some options
  RIPOPT_LOOP = 1;
  RIPOPT_SKINS = 2;
  RIPOPT_FULL_PHYS = 4;

type
  IS_SSH = packed record
    Size: byte; // 40 bytes
    _Type: byte; // ISP_SSH
    ReqI: byte; // Request: non-zero / reply: same value returned
    Error: byte; // 0 = OK / other values are listed below
    Sp0: byte;
    Sp1: byte;
    Sp2: byte;
    Sp3: byte;
    Name: array[0..31] of AnsiChar; // Name of screenshot file - last byte must be zero
  end;

const
  // Error codes returned in IS_SSH replies:
  SSH_OK = 0;
  SSH_DEDICATED = 1;
  SSH_CORRUPTED = 2;
  SSH_NO_SAVE = 3;

type
  IS_BFN = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_BFN
    ReqI: byte; // 0
    SubT: byte; // Subtype, from BFN_ enumeration (see below)
    UCID: byte; // Connection to send to or received from (0 = local / 255 = all)
    ClickID: byte; // If SubT is BFN_DEL_BTN: ID of single button to delete or first button in range
    ClickMax: byte; // If SubT is BFN_DEL_BTN: ID of last button in range (if greater than ClickID)
    Inst: byte; // Used internally by InSim
  end;

const
  // The fourth byte of IS_BFN packets is one of these
  BFN_DEL_BTN = 0;
  BFN_CLEAR = 1;
  BFN_USER_CLEAR = 2;
  BFN_REQUEST = 3;

type
  IS_BTN = packed record
    Size: byte; // 12 + TEXT_SIZE (a multiple of 4)
    _Type: byte; // ISP_BTN
    ReqI: byte; // Non-zero (returned in IS_BTC and IS_BTT packets)
    UCID: byte; // Connection to display the button (0 = local / 255 = all)
    ClickID: byte; // Button ID (0 to 239)
    Inst: byte; // Some extra flags - see below
    BStyle: byte; // Button style flags - see below
    TypeIn: byte; // Max chars to type in - see below
    L: byte; // Left   : 0 - 200
    T: byte; // Top    : 0 - 200
    W: byte; // Width  : 0 - 200
    H: byte; // Height : 0 - 200
    // Text: array[0..TEXT_SIZE-1] of AnsiChar; // 0 to 240 characters of text
  end;

const
  // ClickID byte: 0 to 239, returned in IS_BTC and IS_BTT
  CLICKID_MAX = 239;
  // Text: 0 to 240 characters. If the first character is a zero, the text up to the second
  // zero is the caption of the type-in dialog and the button text follows it
  BTN_TEXT_SIZE = 240;
  // TypeIn byte: the lowest 7 bits are the most characters to type in (0 to 95); bit 7 fills
  // the dialog with the button's text
  TYPEIN_MAX = 95;
  TYPEIN_INIT = 128;

const
  // Inst byte: mainly used internally by InSim but also provides some extra user flags
  INST_ALWAYS_ON = 128;

const
  // BStyle byte: style flags for the button
  ISB_C1 = 1;
  ISB_C2 = 2;
  ISB_C4 = 4;
  ISB_CLICK = 8;
  ISB_LIGHT = 16;
  ISB_DARK = 32;
  ISB_LEFT = 64;
  ISB_RIGHT = 128;
  // The colour: 0 light grey, 1 title, 2 unselected text, 3 selected text, 4 ok, 5 cancel,
  // 6 text string, 7 unavailable
  ISB_COLOR = ISB_C1 or ISB_C2 or ISB_C4;

type
  IS_BTC = packed record
    Size: byte; // 8 bytes
    _Type: byte; // ISP_BTC
    ReqI: byte; // ReqI as received in the IS_BTN
    UCID: byte; // Connection that clicked the button (zero if local)
    ClickID: byte; // Button identifier originally sent in IS_BTN
    Inst: byte; // Used internally by InSim
    CFlags: byte; // Button click flags - see below
    Sp3: byte;
  end;

const
  // CFlags byte: click flags
  ISB_LMB = 1;
  ISB_RMB = 2;
  ISB_CTRL = 4;
  ISB_SHIFT = 8;

type
  IS_BTT = packed record
    Size: byte; // 104 bytes
    _Type: byte; // ISP_BTT
    ReqI: byte; // ReqI as received in the IS_BTN
    UCID: byte; // Connection that typed into the button (zero if local)
    ClickID: byte; // Button identifier originally sent in IS_BTN
    Inst: byte; // Used internally by InSim
    TypeIn: byte; // From original button specification
    Sp3: byte;
    Text: array[0..95] of AnsiChar; // Typed text, zero to TypeIn specified in IS_BTN
  end;

type
  OutSimPack = packed record
    Time: Cardinal;
    AngVel: Vector;
    Heading: single;
    Pitch: single;
    Roll: single;
    Accel: Vector;
    Vel: Vector;
    Pos: Vec;
    ID: Integer;
  end;

// OutSim with "OutSim Opts" not zero (LFS docs\OutSimPack.txt): the packet holds only
// the blocks whose bit is set in Opts, in the order of the bits
const
  OSO_HEADER = 1; // 'L', 'F', 'S', 'T'
  OSO_ID = 2; // ID: Integer
  OSO_TIME = 4; // Time: Cardinal
  OSO_MAIN = 8; // OutSimMain
  OSO_INPUTS = 16; // OutSimInputs
  OSO_DRIVE = 32; // OutSimDrive
  OSO_DISTANCE = 64; // OutSimDistance
  OSO_WHEELS = 128; // array[0..3] of OutSimWheel
  OSO_EXTRA_1 = 256; // OutSimExtra1

type
  // Like OutSimPack without Time and ID
  OutSimMain = packed record
    AngVel: Vector; // angular velocity vector
    Heading: single; // anticlockwise from above (Z)
    Pitch: single; // anticlockwise from right (X)
    Roll: single; // anticlockwise from front (Y)
    Accel: Vector;
    Vel: Vector;
    Pos: Vec; // 1m = 65536
  end;

  // AI CONTROL: IS_AIC sets inputs of a local AI car, IS_AII reports about it

  AIInputVal = packed record
    Input: byte; // Input: CS_x
    Time: byte; // Hundredths of a second until the input returns to zero (0 = until changed)
    Value: word; // Value to set
  end;

const
  AIC_MAX_INPUTS = 20;

type
  IS_AIC = packed record
    Size: byte; // 4 + 4 * number of inputs
    _Type: byte; // ISP_AIC
    ReqI: byte; // Optional: returned in the reply IS_AII
    PLID: byte; // Unique id of the AI driver to control
    Inputs: array[0..AIC_MAX_INPUTS - 1] of AIInputVal;
  end;

const
  // Inputs of IS_AIC. Hold inputs (CHUP, CHDN, SIREN, HORN, FLASH) return to zero after
  // Time or with Value 0; toggle inputs take 1 (toggle), 2 (off) or 3 (on).
  CS_MSX = 0; // Steer: 1 hard left / 32768 centre / 65535 hard right
  CS_THROTTLE = 1; // 0 to 65535
  CS_BRAKE = 2; // 0 to 65535
  CS_CHUP = 3; // Hold shift up lever
  CS_CHDN = 4; // Hold shift down lever
  CS_IGNITION = 5; // Toggle
  CS_EXTRALIGHT = 6; // Toggle
  CS_HEADLIGHTS = 7; // 1: off / 2: side / 3: low / 4: high
  CS_SIREN = 8; // Hold: 1 fast / 2 slow
  CS_HORN = 9; // Hold: 1 to 5
  CS_FLASH = 10; // Hold: 1 on
  CS_CLUTCH = 11; // 0 to 65535
  CS_HANDBRAKE = 12; // 0 to 65535
  CS_INDICATORS = 13; // 1: cancel / 2: left / 3: right / 4: hazard
  CS_GEAR = 14; // 0 = R, 1 = N, 2 = first gear (255: sequential, by CS_CHUP and CS_CHDN)
  CS_LOOK = 15; // 0: none / 4: left / 5: left+ / 6: right / 7: right+
  CS_PITSPEED = 16; // Toggle
  CS_TCDISABLE = 17; // Toggle
  CS_FOGREAR = 18; // Toggle
  CS_FOGFRONT = 19; // Toggle
  // Special Input values
  CS_SEND_AI_INFO = 240; // Send one IS_AII
  CS_REPEAT_AI_INFO = 241; // Send IS_AII every Time hundredths of a second (0 = stop)
  CS_SET_HELP_FLAGS = 253; // Value: PIF_AUTOGEARS, PIF_HELP_B, PIF_AUTOCLUTCH (default PIF_AUTOCLUTCH)
  CS_RESET_INPUTS = 254; // Most inputs zero, CS_MSX 32768, CS_GEAR 255
  CS_STOP_CONTROL = 255; // The AI driver stops the car

type
  IS_AII = packed record
    Size: byte; // 96 bytes
    _Type: byte; // ISP_AII
    ReqI: byte; // ReqI of the SMALL_AII request or the IS_AIC
    PLID: byte; // Player's unique id
    OSData: OutSimMain; // Position, velocity, orientation
    Flags: byte; // AIFLAGS_x
    Gear: byte; // 0 = R, 1 = N, 2 = first gear
    Sp2: byte;
    Sp3: byte;
    RPM: single;
    SpF0: single;
    SpF1: single;
    ShowLights: dword; // Dash lights on: bits DL_x
    SPU1: dword;
    SPU2: dword;
    SPU3: dword;
  end;

const
  // Flags of IS_AII
  AIFLAGS_IGNITION = 1; // Engine running
  AIFLAGS_CHUP = 4; // Shift up lever held
  AIFLAGS_CHDN = 8; // Shift down lever held

type
  // A setup sent by a player (ISF_SET in IS_ISI)
  IS_SET = packed record
    Size: byte; // 136 bytes
    _Type: byte; // ISP_SET
    ReqI: byte; // 0
    PLID: byte; // Player's unique id
    CName: array[0..3] of AnsiChar; // Car name
    Spare: dword;
    FuelLoad: byte; // Fuel load at start
    Sp1: byte;
    Sp2: byte;
    Sp3: byte;
    // A setup file without its first 12 bytes, but the gear ratios in memory order (seven
    // gears, then the final drive) where the file has 7th gear, final drive, then the others
    Setup: array[0..119] of byte;
  end;

  OutSimInputs = packed record
    Throttle: single; // 0 to 1
    Brake: single; // 0 to 1
    InputSteer: single; // radians
    Clutch: single; // 0 to 1
    Handbrake: single; // 0 to 1
  end;

  OutSimDrive = packed record
    Gear: byte; // 0 = R, 1 = N, 2 = first gear
    Sp1: byte;
    Sp2: byte;
    Sp3: byte;
    EngineAngVel: single; // radians/s
    MaxTorqueAtVel: single; // Nm: output torque for throttle 1.0
  end;

  OutSimDistance = packed record
    CurrentLapDist: single; // m - travelled by car
    IndexedDistance: single; // m - track ruler measurement
  end;

  OutSimWheel = packed record
    SuspDeflect: single; // compression from unloaded
    Steer: single; // including Ackermann and toe
    XForce: single; // force right
    YForce: single; // force forward
    VerticalLoad: single; // perpendicular to surface
    AngVel: single; // radians/s
    LeanRelToRoad: single; // radians a-c viewed from rear
    AirTemp: byte; // degrees C
    SlipFraction: byte; // 0 to 255
    Touching: byte; // touching ground
    Sp3: byte;
    SlipRatio: single;
    TanSlipAngle: single; // tangent of slip angle
  end;

  OutSimExtra1 = packed record
    SteerTorque: single; // Nm: steering torque on front wheels (proportional to force feedback)
    Spare: single;
  end;

type
  OutGaugePack = packed record
    Time: Cardinal;
    Car: array[0..3] of AnsiChar;
    Flags: word;
    Gear: byte;
    PLID: byte;
    Speed: single;
    RPM: single;
    Turbo: single;
    EngTemp: single;
    Fuel: single;
    OilPressure: single;
    OilTemp: single;
    DashLights: Cardinal;
    ShowLights: Cardinal;
    Throttle: single;
    Brake: single;
    Clutch: single;
    Display1: array[0..15] of AnsiChar;
    Display2: array[0..15] of AnsiChar;
    ID: Integer;
  end;

const
  // OG_x - bits for OutGaugePack Flags
  OG_SHIFT = 1;
  OG_CTRL = 2;
  OG_TURBO = 8192;
  OG_KM = 16384;
  OG_BAR = 32768;

const
  // DL_x - bits for OutGaugePack DashLights and ShowLights
  DL_SHIFT = 0;
  DL_FULLBEAM = 1;
  DL_HANDBRAKE = 2;
  DL_PITSPEED = 3;
  DL_TC = 4;
  DL_SIGNAL_L = 5;
  DL_SIGNAL_R = 6;
  DL_SIGNAL_ANY = 7;
  DL_OILWARN = 8;
  DL_BATTERY = 9;
  DL_ABS = 10;
  DL_ENGINE = 11;
  DL_FOG_REAR = 12;
  DL_FOG_FRONT = 13;
  DL_DIPPED = 14;
  DL_FUELWARN = 15;
  DL_SIDELIGHTS = 16;
  DL_NEUTRAL = 17;
  DL_18 = 18;
  DL_19 = 19;
  DL_20 = 20;
  DL_21 = 21;
  DL_22 = 22;
  DL_23 = 23;
  DL_NUM = 24;

const
  // Bits outside the numerical range above
  DLF_ENGINE_SEVERE = $10000000;

implementation

end.

