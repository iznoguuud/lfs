object frmMain: TfrmMain
  Left = 260
  Top = 120
  Width = 1120
  Height = 800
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
  PixelsPerInch = 96
  TextHeight = 13
  object Panel1: TPanel
    Left = 0
    Top = 0
    Width = 1104
    Height = 40
    Align = alTop
    BevelOuter = bvNone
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
    object btnResetCameras: TButton
      Left = 171
      Top = 8
      Width = 91
      Height = 25
      Action = actResetCameras
      TabOrder = 2
    end
    object cbNames: TCheckBox
      Left = 276
      Top = 12
      Width = 60
      Height = 17
      Caption = 'Names'
      Checked = True
      State = cbChecked
      TabOrder = 3
      OnClick = cbNamesClick
    end
    object cbSmooth: TCheckBox
      Left = 342
      Top = 12
      Width = 64
      Height = 17
      Caption = 'Smooth'
      Checked = True
      State = cbChecked
      TabOrder = 4
      OnClick = cbSmoothClick
    end
    object cbEngine: TComboBox
      Left = 416
      Top = 10
      Width = 90
      Height = 21
      Hint = 'What draws the views'
      Style = csDropDownList
      ItemHeight = 13
      ParentShowHint = False
      ShowHint = True
      TabOrder = 5
      OnChange = cbEngineChange
    end
  end
  object pnlViews: TPanel
    Left = 0
    Top = 40
    Width = 1104
    Height = 702
    Align = alClient
    BevelOuter = bvNone
    Color = clBlack
    TabOrder = 1
    OnResize = pnlViewsResize
    object Race3DChase: TLfsRace3D
      Left = 0
      Top = 0
      Width = 555
      Height = 353
      Race = LfsRace1
      Zoom = 1.000000000000000000
      OnCarClick = Race3DCarClick
      Font.Charset = ANSI_CHARSET
      Font.Color = clWhite
      Font.Height = -12
      Font.Name = 'Tahoma'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 0
    end
    object Race3DTrackside: TLfsRace3D
      Left = 556
      Top = 0
      Width = 556
      Height = 353
      Race = LfsRace1
      Camera = rcTrackside
      Zoom = 1.000000000000000000
      OnCarClick = Race3DCarClick
      Font.Charset = ANSI_CHARSET
      Font.Color = clWhite
      Font.Height = -12
      Font.Name = 'Tahoma'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 1
    end
    object Race3DHelicopter: TLfsRace3D
      Left = 0
      Top = 354
      Width = 555
      Height = 353
      Race = LfsRace1
      Camera = rcHelicopter
      Zoom = 1.000000000000000000
      OnCarClick = Race3DCarClick
      Font.Charset = ANSI_CHARSET
      Font.Color = clWhite
      Font.Height = -12
      Font.Name = 'Tahoma'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 2
    end
    object Race3DOrbit: TLfsRace3D
      Left = 556
      Top = 354
      Width = 556
      Height = 353
      Race = LfsRace1
      Camera = rcOrbit
      Zoom = 1.000000000000000000
      OnCarClick = Race3DCarClick
      Font.Charset = ANSI_CHARSET
      Font.Color = clWhite
      Font.Height = -12
      Font.Name = 'Tahoma'
      Font.Style = [fsBold]
      ParentFont = False
      TabOrder = 3
    end
  end
  object StatusBar1: TStatusBar
    Left = 0
    Top = 742
    Width = 1104
    Height = 19
    Panels = <>
    SimplePanel = True
  end
  object LfsInSim1: TLfsInSim
    OnError = LfsInSim1Error
    IName = 'LfsInsimRace3d'
    Flags = [AF_ISF_MCI]
    Active = False
    OnConnect = LfsInSim1Connect
    OnDisconnect = LfsInSim1Disconnect
    Left = 24
    Top = 64
  end
  object LfsRace1: TLfsRace
    InSim = LfsInSim1
    Traces = 200
    UnitsPerTrace = 5
    RoadsFolder = '..\.tracks'
    Left = 64
    Top = 64
  end
  object ActionList1: TActionList
    OnUpdate = ActionList1Update
    Left = 104
    Top = 64
    object actConnect: TAction
      Caption = 'Connect'
      OnExecute = actConnectExecute
    end
    object actDisconnect: TAction
      Caption = 'Disconnect'
      OnExecute = actDisconnectExecute
    end
    object actResetCameras: TAction
      Caption = 'Reset cameras'
      OnExecute = actResetCamerasExecute
    end
  end
end
