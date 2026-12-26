object frmMain: TfrmMain
  Left = 275
  Top = 82
  AutoScroll = False
  Caption = 'frmMain'
  ClientHeight = 488
  ClientWidth = 596
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poScreenCenter
  OnCreate = FormCreate
  PixelsPerInch = 96
  TextHeight = 13
  object LfsRadar1: TLfsRadar
    Left = 564
    Top = 56
    Width = 120
    Height = 120
  end
  object Panel1: TPanel
    Left = 0
    Top = 0
    Width = 596
    Height = 40
    Align = alTop
    BevelOuter = bvNone
    ParentBackground = False
    TabOrder = 0
    object btnConnect: TButton
      Left = 8
      Top = 8
      Width = 73
      Height = 25
      Action = actConnect
      TabOrder = 0
    end
    object btnDisconnect: TButton
      Left = 87
      Top = 8
      Width = 78
      Height = 25
      Action = actDisconnect
      TabOrder = 1
    end
    object Button2: TButton
      Left = 171
      Top = 8
      Width = 91
      Height = 25
      Action = actFitToWindow
      TabOrder = 2
    end
    object cbCarStyle: TComboBox
      Left = 268
      Top = 10
      Width = 90
      Height = 21
      Hint = 'How the cars are drawn'
      Style = csDropDownList
      ItemHeight = 13
      ParentShowHint = False
      ShowHint = True
      TabOrder = 3
    end
  end
  object StatusBar1: TStatusBar
    Left = 0
    Top = 469
    Width = 596
    Height = 19
    Panels = <
      item
        Width = 50
      end>
    SimplePanel = True
  end
  object LfsRaceMap1: TLfsRaceMap
    Left = 0
    Top = 40
    Width = 596
    Height = 429
    Align = alClient
    ShowHint = True
    Caption = 'RACEMAP'
    TitleFont.Charset = ANSI_CHARSET
    TitleFont.Color = clWindowText
    TitleFont.Height = -21
    TitleFont.Name = 'Trebuchet MS'
    TitleFont.Style = [fsBold]
    Bordersides = [bsTop]
    ScaleFont.Charset = ANSI_CHARSET
    ScaleFont.Color = clWindowText
    ScaleFont.Height = -11
    ScaleFont.Name = 'Tahoma'
    ScaleFont.Style = []
    PointFont.Charset = ANSI_CHARSET
    PointFont.Color = clWindowText
    PointFont.Height = -8
    PointFont.Name = 'Tahoma'
    PointFont.Style = []
    ZoomUnit = 1.100000023841858000
    Race = LfsRace1
    MouseActions = [rmaViewOnClick, rmaFitOnDblClick, rmaCarHint]
    ShowTraces = False
    CanvasType = ctDirect2D
  end
  object LfsRace1: TLfsRace
    InSim = LfsInSim1
    OnUpdate = LfsRace1Update
    Traces = 200
    UnitsPerTrace = 5
    RoadsFolder = '..\.tracks'
    Left = 48
    Top = 88
  end
  object LfsInSim1: TLfsInSim
    OnError = LfsInSim1Error
    IName = 'LfsInsimSimple'
    Flags = [AF_ISF_MCI]
    UpdateRate = urRealtime
    Active = True
    OnConnect = LfsInSim1Connect
    OnDisconnect = LfsInSim1Disconnect
    OnPacket = LfsInSim1Packet
    OnConsole = LfsInSim1Console
    Left = 16
    Top = 88
  end
  object ActionList1: TActionList
    OnUpdate = ActionList1Update
    Left = 16
    Top = 56
    object actConnect: TAction
      Caption = 'Connect'
      OnExecute = actConnectExecute
    end
    object actDisconnect: TAction
      Caption = 'Disconnect'
      OnExecute = actDisconnectExecute
    end
    object actFitToWindow: TAction
      Caption = 'Fit to window'
      OnExecute = actFitToWindowExecute
    end
  end
end
