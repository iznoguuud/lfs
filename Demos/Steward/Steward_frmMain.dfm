object frmMain: TfrmMain
  Left = 200
  Top = 120
  AutoScroll = False
  Caption = 'frmMain'
  ClientHeight = 681
  ClientWidth = 1159
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poScreenCenter
  WindowState = wsMaximized
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  PixelsPerInch = 96
  TextHeight = 13
  object Bevel1: TBevel
    Left = 0
    Top = 40
    Width = 1159
    Height = 2
    Align = alTop
  end
  object pnlTop: TPanel
    Left = 0
    Top = 0
    Width = 1159
    Height = 40
    Align = alTop
    BevelOuter = bvNone
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -11
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentBackground = False
    ParentFont = False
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
    object btnFitToWindow: TButton
      Left = 171
      Top = 8
      Width = 91
      Height = 25
      Action = actFitToWindow
      TabOrder = 2
    end
    object btnSaveReport: TButton
      Left = 463
      Top = 8
      Width = 90
      Height = 25
      Action = actSaveReport
      TabOrder = 3
    end
    object btnReset: TButton
      Left = 559
      Top = 8
      Width = 90
      Height = 25
      Action = actReset
      TabOrder = 4
    end
    object chkHud: TCheckBox
      Left = 366
      Top = 12
      Width = 89
      Height = 17
      Caption = 'In-game HUD'
      Checked = True
      State = cbChecked
      TabOrder = 5
      OnClick = chkHudClick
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
      TabOrder = 6
    end
  end
  object StatusBar1: TStatusBar
    Left = 0
    Top = 662
    Width = 1159
    Height = 19
    Panels = <>
    SimplePanel = True
  end
  object Panel1: TLfsSplitPanel
    Left = 0
    Top = 42
    Width = 1159
    Height = 620
    BorderWidth = 4
    Align = alClient
    TabOrder = 2
    object pnlRight: TLfsSplitPanel
      Left = 0
      Top = 0
      Width = 567
      Height = 612
      Split = lsHorizontal
      Align = alClient
      TabOrder = 0
      object pnlDrivers: TLfsSplitPanel
        Left = 0
        Top = 0
        Width = 567
        Height = 422
        TabOrder = 0
        object lvDrivers: TListView
          Left = 0
          Top = 0
          Width = 567
          Height = 422
          Align = alClient
          Columns = <
            item
              Caption = 'Name'
              Width = 120
            end
            item
              Alignment = taRightJustify
              Caption = 'PLID'
              Width = 48
            end
            item
              Caption = 'Username'
              Width = 100
            end
            item
              Alignment = taRightJustify
              Caption = 'UCID'
              Width = 48
            end
            item
              Caption = 'Licence'
              Width = 70
            end
            item
              Alignment = taRightJustify
              Caption = 'Km'
              Width = 60
            end
            item
              Alignment = taRightJustify
              Caption = 'Incidents'
              Width = 70
            end
            item
              Alignment = taRightJustify
              Caption = 'Points'
              Width = 60
            end
            item
              Alignment = taRightJustify
              Caption = 'Pts / 10 km'
              Width = 80
            end>
          Font.Charset = ANSI_CHARSET
          Font.Color = clWindowText
          Font.Height = -11
          Font.Name = 'Tahoma'
          Font.Style = []
          ReadOnly = True
          RowSelect = True
          ParentFont = False
          TabOrder = 0
          ViewStyle = vsReport
          OnColumnClick = lvDriversColumnClick
          OnCompare = lvDriversCompare
          OnCustomDrawItem = lvDriversCustomDrawItem
          OnDblClick = lvDriversDblClick
        end
      end
      object pnlIncidents: TLfsSplitPanel
        Left = 0
        Top = 426
        Width = 567
        Height = 186
        TabOrder = 1
        object lvIncidents: TListView
          Left = 0
          Top = 0
          Width = 567
          Height = 186
          Align = alClient
          Columns = <
            item
              Caption = 'Time'
              Width = 58
            end
            item
              Caption = 'Track'
              Width = 42
            end
            item
              Alignment = taRightJustify
              Caption = 'Lap'
              Width = 32
            end
            item
              Caption = 'Incident'
              Width = 72
            end
            item
              Caption = 'Drivers'
              Width = 130
            end
            item
              Alignment = taRightJustify
              Caption = 'm/s'
              Width = 40
            end
            item
              Alignment = taRightJustify
              Caption = 'Points'
              Width = 52
            end
            item
              Caption = 'Verdict'
              Width = 120
            end>
          ColumnClick = False
          Font.Charset = ANSI_CHARSET
          Font.Color = clWindowText
          Font.Height = -11
          Font.Name = 'Tahoma'
          Font.Style = []
          HideSelection = False
          ReadOnly = True
          RowSelect = True
          ParentFont = False
          TabOrder = 0
          ViewStyle = vsReport
          OnCustomDrawItem = lvIncidentsCustomDrawItem
          OnDblClick = lvIncidentsDblClick
          OnSelectItem = lvIncidentsSelectItem
        end
      end
    end
    object pnlMap: TLfsSplitPanel
      Left = 571
      Top = 0
      Width = 580
      Height = 612
      TabOrder = 1
      object LfsRaceMap1: TLfsRaceMap
        Left = 0
        Top = 0
        Width = 580
        Height = 612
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
        ScaleFont.Charset = DEFAULT_CHARSET
        ScaleFont.Color = clWindowText
        ScaleFont.Height = -11
        ScaleFont.Name = 'Tahoma'
        ScaleFont.Style = []
        PointFont.Charset = DEFAULT_CHARSET
        PointFont.Color = clWindowText
        PointFont.Height = -8
        PointFont.Name = 'Tahoma'
        PointFont.Style = []
        ZoomUnit = 1.100000023841858000
        Race = LfsRace1
        MouseActions = [rmaViewOnClick, rmaFitOnDblClick, rmaCarHint]
        ShowTraces = False
        OnMouseUp = LfsRaceMap1MouseUp
        OnPaintWorld = LfsRaceMap1PaintWorld
        OnBuildWorld = LfsRaceMap1BuildWorld
        OnObjectAt = LfsRaceMap1ObjectAt
      end
    end
  end
  object LfsGame1: TLfsGame
    Flags = [AF_ISF_MCI, AF_ISF_CON, AF_ISF_OBH, AF_ISF_HLV]
    UpdateRate = urRealtime
    OnPacket = LfsGame1Packet
    OnConnect = LfsGame1Connect
    OnDisconnect = LfsGame1Disconnect
    OnError = LfsGame1Error
    IName = 'LfsInsimSteward'
    Active = True
    Left = 20
    Top = 112
  end
  object LfsRace1: TLfsRace
    Game = LfsGame1
    OnUpdate = LfsRace1Update
    OnViewerChange = LfsRace1ViewerChange
    OnPlayerAdd = LfsRace1PlayerAdd
    OnPlayerRemove = LfsRace1PlayerRemove
    Traces = 200
    UnitsPerTrace = 5
    RoadsFolder = '..\.tracks'
    Left = 52
    Top = 112
  end
  object LfsUI1: TLfsUI
    Game = LfsGame1
    Left = 84
    Top = 112
  end
  object LfsDatabase1: TLfsDatabase
    FileName = 'Steward.db'
    Left = 116
    Top = 112
  end
  object ActionList1: TActionList
    OnUpdate = ActionList1Update
    Left = 20
    Top = 80
    object actConnect: TAction
      Caption = 'Connect'
      OnExecute = actConnectExecute
    end
    object actDisconnect: TAction
      Caption = 'Disconnect'
      OnExecute = actDisconnectExecute
    end
    object actSaveReport: TAction
      Caption = 'Save report...'
      OnExecute = actSaveReportExecute
    end
    object actReset: TAction
      Caption = 'New session'
      OnExecute = actResetExecute
    end
    object actFitToWindow: TAction
      Caption = 'Fit to window'
      OnExecute = actFitToWindowExecute
    end
  end
  object tmrRefresh: TTimer
    OnTimer = tmrRefreshTimer
    Left = 84
    Top = 80
  end
  object SaveDialog1: TSaveDialog
    DefaultExt = 'csv'
    Filter = 'CSV files (*.csv)|*.csv|All files (*.*)|*.*'
    Options = [ofOverwritePrompt, ofHideReadOnly, ofEnableSizing]
    Left = 52
    Top = 80
  end
end
