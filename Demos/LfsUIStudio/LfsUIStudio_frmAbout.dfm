object frmAbout: TfrmAbout
  Left = 345
  Top = 254
  BorderStyle = bsDialog
  Caption = 'About {program}'
  ClientHeight = 220
  ClientWidth = 420
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  KeyPreview = True
  OldCreateOrder = False
  Position = poMainFormCenter
  OnCreate = FormCreate
  DesignSize = (
    420
    220)
  PixelsPerInch = 96
  TextHeight = 13
  object lblVersion: TLabel
    Left = 19
    Top = 16
    Width = 101
    Height = 13
    Caption = 'Version {version}'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -11
    Font.Name = 'Tahoma'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object lblDescription: TLabel
    Left = 19
    Top = 36
    Width = 382
    Height = 26
    AutoSize = False
    Caption = 
      'In-game apps for Live for Speed: menus and HUDs made of the game' +
      #39's own buttons, scripted in JavaScript.'
    WordWrap = True
  end
  object bvlLegal: TBevel
    Left = 19
    Top = 72
    Width = 382
    Height = 1
    Shape = bsTopLine
  end
  object lblCopyright: TLabel
    Left = 19
    Top = 84
    Width = 55
    Height = 13
    Caption = '{copyright}'
  end
  object lblLicense: TLabel
    Left = 19
    Top = 104
    Width = 382
    Height = 26
    AutoSize = False
    Caption = 
      'Free software under the GNU General Public License, version 3 or' +
      ' later. It comes without any warranty: see license.txt.'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clGrayText
    Font.Height = -11
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    WordWrap = True
  end
  object lblCredits: TLabel
    Left = 19
    Top = 136
    Width = 382
    Height = 26
    AutoSize = False
    Caption = 
      'LfsUI uses SQLite, and quickjs-ng, Scintilla, Lexilla and Pretti' +
      'er, whose licenses are installed beside it.'
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clGrayText
    Font.Height = -11
    Font.Name = 'Tahoma'
    Font.Style = []
    ParentFont = False
    WordWrap = True
  end
  object btnClose: TButton
    Left = 327
    Top = 178
    Width = 75
    Height = 25
    Anchors = [akRight, akBottom]
    Cancel = True
    Caption = 'Close'
    Default = True
    ModalResult = 2
    TabOrder = 0
  end
  object Button1: TButton
    Left = 176
    Top = 178
    Width = 75
    Height = 25
    Caption = 'lfsui.io'
    TabOrder = 1
    OnClick = lblLinkClick
  end
  object Button2: TButton
    Left = 19
    Top = 178
    Width = 149
    Height = 25
    Caption = 'github.com/iznoguuud/lfs'
    TabOrder = 2
    OnClick = lblLinkClick
  end
end
