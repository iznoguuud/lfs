object frmMain: TfrmMain
  Left = 83
  Top = 68
  HelpType = htKeyword
  AutoScroll = False
  Caption = 'frmMain'
  ClientHeight = 672
  ClientWidth = 1240
  Color = clBtnFace
  Font.Charset = ANSI_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poScreenCenter
  WindowState = wsMaximized
  OnCreate = FormCreate
  PixelsPerInch = 96
  TextHeight = 13
  object Shape3: TShape
    Left = 0
    Top = 0
    Width = 1240
    Height = 1
    Align = alTop
    Pen.Color = 14540253
  end
  object Bevel1: TBevel
    Left = 0
    Top = 41
    Width = 1240
    Height = 2
    Align = alTop
  end
  object pnlHeader: TPanel
    Left = 0
    Top = 1
    Width = 1240
    Height = 40
    Align = alTop
    BevelOuter = bvNone
    FullRepaint = False
    ParentBackground = True
    ParentColor = True
    TabOrder = 0
    DesignSize = (
      1240
      40)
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
    object btnFitToWindow: TButton
      Left = 171
      Top = 8
      Width = 91
      Height = 25
      Action = actFitToWindow
      TabOrder = 2
    end
    object chkGauges: TCheckBox
      Left = 1167
      Top = 12
      Width = 65
      Height = 17
      Action = actGauges
      Anchors = [akTop, akRight]
      TabOrder = 3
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
      TabOrder = 4
    end
  end
  object StatusBar1: TStatusBar
    Left = 0
    Top = 653
    Width = 1240
    Height = 19
    Panels = <>
    SimplePanel = True
  end
  object Panel1: TPanel
    Left = 0
    Top = 43
    Width = 1240
    Height = 610
    Align = alClient
    BevelOuter = bvNone
    BorderWidth = 4
    FullRepaint = False
    ParentBackground = False
    TabOrder = 2
    object Splitter1: TSplitter
      Left = 652
      Top = 4
      Width = 4
      Height = 602
      Align = alRight
      Color = clBtnFace
      ParentColor = False
      ResizeStyle = rsUpdate
    end
    object Panel2: TPanel
      Left = 4
      Top = 4
      Width = 648
      Height = 602
      Align = alClient
      BevelOuter = bvNone
      Caption = 'Panel1'
      FullRepaint = False
      ParentColor = True
      TabOrder = 0
      object Splitter2: TSplitter
        Left = 0
        Top = 469
        Width = 648
        Height = 4
        Cursor = crVSplit
        Align = alTop
        ResizeStyle = rsUpdate
      end
      object lvPlayers: TListView
        Left = 0
        Top = 0
        Width = 648
        Height = 469
        Align = alTop
        BevelInner = bvSpace
        BevelOuter = bvNone
        BevelKind = bkFlat
        Columns = <
          item
            Caption = 'Name'
            Width = 120
          end
          item
            Caption = 'PLID'
            Width = 48
          end
          item
            Caption = 'Username'
            Tag = 1
            Width = 100
          end
          item
            Caption = 'UCID'
            Width = 48
          end
          item
            Caption = '#'
            Width = 30
          end
          item
            Caption = 'Lap'
            Width = 40
          end
          item
            Alignment = taRightJustify
            Caption = 'X'
          end
          item
            Alignment = taRightJustify
            Caption = 'Y'
          end
          item
            Alignment = taRightJustify
            Caption = 'Z'
          end
          item
            Alignment = taRightJustify
            Caption = 'km/h'
          end
          item
            Caption = 'Radar'
            Tag = 1
            Width = 170
          end
          item
            Caption = 'Relative to viewer'
            Tag = 1
            Width = 160
          end>
        ReadOnly = True
        RowSelect = True
        SortType = stData
        TabOrder = 0
        ViewStyle = vsReport
        OnColumnClick = lvPlayersColumnClick
        OnCompare = lvPlayersCompare
        OnCustomDrawItem = lvPlayersCustomDrawItem
        OnDblClick = lvPlayersDblClick
      end
      object Memo1: TListBox
        Left = 0
        Top = 473
        Width = 648
        Height = 129
        Align = alClient
        Font.Charset = ANSI_CHARSET
        Font.Color = clWindowText
        Font.Height = -12
        Font.Name = 'Consolas'
        Font.Style = []
        ItemHeight = 14
        ParentFont = False
        TabOrder = 1
      end
    end
    object LfsRaceMap1: TLfsRaceMap
      Left = 656
      Top = 4
      Width = 580
      Height = 602
      Align = alRight
      ShowHint = True
      Caption = 'RACEMAP'
      TitleFont.Charset = ANSI_CHARSET
      TitleFont.Color = clWindowText
      TitleFont.Height = -21
      TitleFont.Name = 'Trebuchet MS'
      TitleFont.Style = [fsBold]
      BorderColor = clHighlight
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
  object LfsRace1: TLfsRace
    InSim = LfsInSim1
    OnUpdate = LfsRace1Update
    OnViewerChange = LfsRace1ViewerChange
    OnPlayerAdd = LfsRace1PlayerAdd
    OnPlayerRemove = LfsRace1PlayerRemove
    Traces = 200
    UnitsPerTrace = 5
    RoadsFolder = '..\.tracks'
    Left = 48
    Top = 112
  end
  object ActionList1: TActionList
    OnUpdate = ActionList1Update
    Left = 16
    Top = 80
    object actGauges: TAction
      AutoCheck = True
      Caption = 'Gauges'
      OnExecute = actGaugesExecute
    end
    object actConsole: TAction
      Caption = 'Output'
    end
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
  object LfsInSim1: TLfsInSim
    Tag = 1
    OnError = LfsError
    IName = 'LfsInsimDashboard'
    Flags = [AF_ISF_MCI]
    UpdateRate = urRealtime
    Active = True
    OnConnect = LfsInSim1Connect
    OnDisconnect = LfsInSim1Disconnect
    OnPacket = LfsInSim1Packet
    OnConsole = LfsInSim1Console
    Left = 16
    Top = 112
  end
  object LfsOutSim1: TLfsOutSim
    Port = 30000
    OnError = LfsError
    InSim = LfsInSim1
    LocalAddress = '0.0.0.0'
    Active = False
    OnPacket2 = LfsOutSim1Packet2
    Left = 80
    Top = 112
  end
  object LfsOutGauge1: TLfsOutGauge
    Port = 30001
    OnError = LfsError
    InSim = LfsInSim1
    LocalAddress = '0.0.0.0'
    Active = False
    OnPacket = LfsOutGauge1Packet
    Left = 112
    Top = 112
  end
end
