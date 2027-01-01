object dmMain: TdmMain
  Left = 397
  Top = 210
  Width = 438
  Height = 106
  OldCreateOrder = False
  OnDestroy = DataModuleDestroy
  object LfsGame1: TLfsGame
    Flags = [AF_ISF_LOCAL, AF_ISF_MCI, AF_ISF_CON, AF_ISF_OBH, AF_ISF_HLV, AF_ISF_SET]
    Prefix = '!'
    UpdateRate = urLow
    OnConnect = LfsGame1Connect
    OnError = LfsGame1Error
    IName = 'LfsUIRunner'
    ConfigFile = 'server.ini'
    Active = False
    Left = 16
    Top = 12
  end
  object LfsRace1: TLfsRace
    Game = LfsGame1
    Traces = 200
    UnitsPerTrace = 5
    Left = 48
    Top = 12
  end
  object LfsUIProject1: TLfsUIProject
    Screens = <>
    Left = 144
    Top = 12
  end
  object LfsUIProjectGroup1: TLfsUIProjectGroup
    Projects = <>
    OnLog = LfsGameRecorder1Log
    Left = 112
    Top = 12
  end
  object LfsUIProjectRunner1: TLfsUIProjectRunner
    Runnable = LfsUIProjectGroup1
    Game = LfsGame1
    Race = LfsRace1
    OnLog = LfsUIProjectRunner1Log
    OnScriptLog = LfsUIProjectRunner1ScriptLog
    LogMessages = True
    Left = 208
    Top = 12
  end
  object LfsGameEmulator1: TLfsGameEmulator
    Track = 'BL1'
    Left = 80
    Top = 12
  end
  object LfsUIProjectTester1: TLfsUIProjectTester
    Runner = LfsUIProjectRunner1
    Emulator = LfsGameEmulator1
    OnLine = LfsUIProjectTester1Line
    Left = 176
    Top = 12
  end
  object LfsGameRecorder1: TLfsGameRecorder
    Runner = LfsUIProjectRunner1
    OnLog = LfsGameRecorder1Log
    Left = 240
    Top = 12
  end
end
