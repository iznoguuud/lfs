object dmMain: TdmMain
  Left = 397
  Top = 210
  Width = 286
  Height = 98
  OldCreateOrder = False
  OnDestroy = DataModuleDestroy
  object LfsInSim1: TLfsInSim
    OnError = LfsInSim1Error
    IName = 'LfsUIRunner'
    Flags = [AF_ISF_LOCAL, AF_ISF_MCI, AF_ISF_CON, AF_ISF_OBH, AF_ISF_HLV, AF_ISF_SET]
    Prefix = '!'
    UpdateRate = urLow
    ConfigFile = 'insim.ini'
    Active = False
    Left = 16
    Top = 12
  end
  object LfsRace1: TLfsRace
    InSim = LfsInSim1
    Traces = 200
    UnitsPerTrace = 5
    Left = 144
    Top = 12
  end
  object LfsDatabase1: TLfsDatabase
    Left = 144
    Top = 44
  end
  object LfsUI1: TLfsUI
    InSim = LfsInSim1
    Left = 16
    Top = 44
  end
  object LfsUIProject1: TLfsUIProject
    Screens = <>
    Left = 48
    Top = 44
  end
  object LfsOutGauge1: TLfsOutGauge
    Port = 30001
    OnError = LfsInSim1Error
    LocalAddress = '127.0.0.1'
    Active = False
    Left = 80
    Top = 12
  end
  object LfsOutSim1: TLfsOutSim
    Port = 30000
    OnError = LfsInSim1Error
    LocalAddress = '127.0.0.1'
    Active = False
    Opts = 511
    Left = 48
    Top = 12
  end
  object LfsUIProjectRunner1: TLfsUIProjectRunner
    Project = LfsUIProject1
    Race = LfsRace1
    Database = LfsDatabase1
    OutGauge = LfsOutGauge1
    OutSim = LfsOutSim1
    OnLog = LfsUIProjectRunner1Log
    OnScriptLog = LfsUIProjectRunner1ScriptLog
    Left = 80
    Top = 44
  end
  object LfsUIMultiProjectRunner1: TLfsUIMultiProjectRunner
    Projects = <>
    InSim = LfsInSim1
    Race = LfsRace1
    OutGauge = LfsOutGauge1
    OutSim = LfsOutSim1
    OnLog = LfsUIProjectRunner1Log
    OnScriptLog = LfsUIProjectRunner1ScriptLog
    Left = 176
    Top = 44
  end
  object LfsEmulator1: TLfsEmulator
    InSim = LfsInSim1
    OutGauge = LfsOutGauge1
    OutSim = LfsOutSim1
    Track = 'BL1'
    Left = 112
    Top = 12
  end
  object LfsUIProjectTest1: TLfsUIProjectTest
    Runner = LfsUIProjectRunner1
    Emulator = LfsEmulator1
    OnLine = LfsUIProjectTest1Line
    Left = 112
    Top = 44
  end
end
