object frmMain: TfrmMain
  Left = 104
  Top = 168
  Width = 1084
  Height = 463
  Caption = 'frmMain'
  Color = clBtnFace
  Font.Charset = ANSI_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poScreenCenter
  OnCreate = FormCreate
  OnResize = FormResize
  PixelsPerInch = 96
  TextHeight = 13
  object Bevel1: TBevel
    Left = 0
    Top = 40
    Width = 1068
    Height = 2
    Align = alTop
    Shape = bsTopLine
  end
  object Panel1: TPanel
    Left = 0
    Top = 0
    Width = 1068
    Height = 40
    Align = alTop
    BevelOuter = bvNone
    ParentBackground = False
    TabOrder = 0
    DesignSize = (
      1068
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
    object btnRandomPoints: TButton
      Left = 930
      Top = 8
      Width = 130
      Height = 25
      Action = actCreateRandomPoints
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
    Top = 405
    Width = 1068
    Height = 19
    Panels = <>
    SimplePanel = True
  end
  object Panel2: TPanel
    Left = 0
    Top = 42
    Width = 1068
    Height = 363
    Align = alClient
    BevelOuter = bvNone
    BorderWidth = 5
    FullRepaint = False
    ParentBackground = False
    TabOrder = 2
    object Bevel2: TBevel
      Left = 722
      Top = 5
      Width = 5
      Height = 353
      Align = alLeft
      Shape = bsSpacer
    end
    object Bevel3: TBevel
      Left = 361
      Top = 5
      Width = 5
      Height = 353
      Align = alLeft
      Shape = bsSpacer
    end
    object LfsRaceMap1: TLfsRaceMap
      Left = 5
      Top = 5
      Width = 356
      Height = 353
      BorderStyle = bsSingle
      Ctl3D = False
      ParentCtl3D = False
      Align = alLeft
      PopupMenu = PopupMenu1
      ShowHint = True
      Caption = 'GDI+'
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
      OnCustomDraw = LfsRaceMapCustomDraw
    end
    object LfsRaceMap2: TLfsRaceMap
      Left = 366
      Top = 5
      Width = 356
      Height = 353
      BorderStyle = bsSingle
      Ctl3D = False
      ParentCtl3D = False
      Align = alLeft
      PopupMenu = PopupMenu1
      ShowHint = True
      Caption = 'DIRECT2D'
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
      OnCustomDraw = LfsRaceMapCustomDraw
      CanvasType = ctDirect2D
    end
    object LfsRaceMap3: TLfsRaceMap
      Left = 727
      Top = 5
      Width = 336
      Height = 353
      BorderStyle = bsSingle
      Ctl3D = False
      ParentCtl3D = False
      Align = alClient
      PopupMenu = PopupMenu1
      ShowHint = True
      Caption = 'OPENGL'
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
      OnCustomDraw = LfsRaceMapCustomDraw
      CanvasType = ctOpenGL
    end
  end
  object LfsRace1: TLfsRace
    Game = LfsGame1
    Traces = 200
    UnitsPerTrace = 5
    RoadsFolder = '..\.tracks'
    Left = 84
    Top = 56
  end
  object LfsGame1: TLfsGame
    Flags = [AF_ISF_MCI]
    UpdateRate = urRealtime
    OnConnect = LfsGame1Connect
    OnDisconnect = LfsGame1Disconnect
    OnError = LfsGame1Error
    IName = 'LfsInsimRaceMaps'
    Active = True
    Left = 51
    Top = 56
  end
  object ActionList1: TActionList
    OnUpdate = ActionList1Update
    Left = 14
    Top = 56
    object actConnect: TAction
      Caption = 'Connect'
      OnExecute = actConnectExecute
    end
    object actDisconnect: TAction
      Caption = 'Disconnect'
      OnExecute = actDisconnectExecute
    end
    object actCreateRandomPoints: TAction
      Caption = 'Create random points'
      OnExecute = actCreateRandomPointsExecute
    end
    object actFitToWindow: TAction
      Caption = 'Fit to window'
      OnExecute = actFitToWindowExecute
    end
  end
  object PopupMenu1: TPopupMenu
    Left = 117
    Top = 56
    object N131231: TMenuItem
      Caption = '13123'
    end
    object N1231231: TMenuItem
      Caption = '123123'
    end
  end
end
