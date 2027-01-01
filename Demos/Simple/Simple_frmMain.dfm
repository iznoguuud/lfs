object frmMain: TfrmMain
  Left = 275
  Top = 82
  AutoScroll = False
  Caption = 'frmMain'
  ClientHeight = 488
  ClientWidth = 688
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
  object Bevel1: TBevel
    Left = 0
    Top = 40
    Width = 688
    Height = 2
    Align = alTop
    Shape = bsTopLine
  end
  object Panel1: TPanel
    Left = 0
    Top = 0
    Width = 688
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
    Width = 688
    Height = 19
    Panels = <
      item
        Width = 50
      end>
    SimplePanel = True
  end
  object LfsSplitPanel1: TLfsSplitPanel
    Left = 0
    Top = 42
    Width = 688
    Height = 427
    BarWidth = 5
    BorderWidth = 5
    Align = alClient
    TabOrder = 2
    object LfsSplitPanel2: TLfsSplitPanel
      Left = 0
      Top = 0
      Width = 414
      Height = 417
      Align = alClient
      TabOrder = 0
      object LfsRaceMap1: TLfsRaceMap
        Left = 0
        Top = 0
        Width = 414
        Height = 417
        BorderStyle = bsSingle
        Ctl3D = False
        ParentCtl3D = False
        Align = alClient
        ShowHint = True
        Caption = 'RACEMAP'
        Font.Charset = ANSI_CHARSET
        Font.Color = clWindowText
        Font.Height = -21
        Font.Name = 'Trebuchet MS'
        Font.Style = [fsBold]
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
    end
    object LfsSplitPanel3: TLfsSplitPanel
      Left = 419
      Top = 0
      Width = 259
      Height = 417
      Split = lsHorizontal
      TabOrder = 1
      object LfsSplitPanel4: TLfsSplitPanel
        Left = 0
        Top = 0
        Width = 259
        Height = 182
        TabOrder = 0
        object LfsRadar2: TLfsRadar
          Left = 0
          Top = 0
          Width = 259
          Height = 182
          BorderStyle = bsSingle
          Ctl3D = False
          ParentCtl3D = False
          Race = LfsRace1
          Style = rsBands
          AutoFit = True
          Align = alClient
          TabOrder = 0
        end
      end
      object LfsSplitPanel5: TLfsSplitPanel
        Left = 0
        Top = 186
        Width = 259
        Height = 231
        TabOrder = 1
        object LfsRadar1: TLfsRadar
          Left = 0
          Top = 0
          Width = 259
          Height = 231
          BorderStyle = bsSingle
          Ctl3D = False
          ParentCtl3D = False
          Race = LfsRace1
          AutoFit = True
          Align = alClient
          TabOrder = 0
        end
      end
    end
  end
  object LfsRace1: TLfsRace
    Game = LfsGame1
    OnUpdate = LfsRace1Update
    Traces = 200
    UnitsPerTrace = 5
    RoadsFolder = '..\.tracks'
    Left = 48
    Top = 88
  end
  object LfsGame1: TLfsGame
    Flags = [AF_ISF_MCI]
    UpdateRate = urRealtime
    OnPacket = LfsGame1Packet
    OnConnect = LfsGame1Connect
    OnDisconnect = LfsGame1Disconnect
    OnConsole = LfsGame1Console
    OnError = LfsGame1Error
    IName = 'LfsInsimSimple'
    Active = True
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
