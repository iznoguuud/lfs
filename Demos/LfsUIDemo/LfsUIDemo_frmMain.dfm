object Form1: TForm1
  Left = 267
  Top = 166
  Width = 507
  Height = 300
  Caption = 'LfsUI demo'
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poScreenCenter
  PixelsPerInch = 96
  TextHeight = 13
  object Bevel1: TBevel
    Left = 0
    Top = 40
    Width = 491
    Height = 2
    Align = alTop
    Shape = bsTopLine
  end
  object pnlHeader: TPanel
    Left = 0
    Top = 0
    Width = 491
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
    object btnPanel: TButton
      Left = 171
      Top = 8
      Width = 100
      Height = 25
      Caption = 'Show panel'
      TabOrder = 2
      OnClick = btnPanelClick
    end
    object btnLayout: TButton
      Left = 277
      Top = 8
      Width = 100
      Height = 25
      Caption = 'Show XML layout'
      TabOrder = 3
      OnClick = btnLayoutClick
    end
    object btnClear: TButton
      Left = 383
      Top = 8
      Width = 100
      Height = 25
      Caption = 'Remove all'
      TabOrder = 4
      OnClick = btnClearClick
    end
  end
  object StatusBar1: TStatusBar
    Left = 0
    Top = 242
    Width = 491
    Height = 19
    Panels = <>
  end
  object Memo1: TListBox
    Left = 0
    Top = 42
    Width = 491
    Height = 200
    Align = alClient
    BorderStyle = bsNone
    Font.Charset = ANSI_CHARSET
    Font.Color = clWindowText
    Font.Height = -13
    Font.Name = 'Consolas'
    Font.Style = []
    ItemHeight = 15
    ParentFont = False
    TabOrder = 2
  end
  object LfsInSim1: TLfsInSim
    OnError = LfsInSim1Error
    IName = 'LfsUIDemo'
    Flags = [AF_ISF_LOCAL]
    Active = True
    Left = 53
    Top = 68
  end
  object LfsUI1: TLfsUI
    InSim = LfsInSim1
    OnEvent = LfsUI1Event
    OnClick = LfsUI1Click
    OnType = LfsUI1Type
    OnClear = LfsUI1Clear
    OnRequest = LfsUI1Request
    Left = 86
    Top = 68
  end
  object ActionList1: TActionList
    OnUpdate = ActionList1Update
    Left = 20
    Top = 68
    object actConnect: TAction
      Caption = 'Connect'
      OnExecute = actConnectExecute
    end
    object actDisconnect: TAction
      Caption = 'Disconnect'
      OnExecute = actDisconnectExecute
    end
  end
end
