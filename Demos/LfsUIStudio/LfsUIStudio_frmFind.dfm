object frmFind: TfrmFind
  Left = 340
  Top = 240
  BorderIcons = [biSystemMenu]
  BorderStyle = bsDialog
  Caption = 'Find'
  ClientHeight = 164
  ClientWidth = 510
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poMainFormCenter
  OnDestroy = FormDestroy
  OnHide = FormHide
  PixelsPerInch = 96
  TextHeight = 13
  object lblFind: TLabel
    Left = 12
    Top = 14
    Width = 51
    Height = 13
    Caption = 'F&ind what:'
    FocusControl = cbFind
  end
  object lblFound: TLabel
    Left = 92
    Top = 71
    Width = 296
    Height = 13
    AutoSize = False
  end
  object lblReplace: TLabel
    Left = 12
    Top = 106
    Width = 65
    Height = 13
    Caption = 'Replace wi&th:'
    FocusControl = cbReplace
  end
  object cbFind: TComboBox
    Left = 92
    Top = 10
    Width = 296
    Height = 21
    AutoComplete = False
    ItemHeight = 13
    TabOrder = 0
    OnChange = cbFindChange
    OnClick = cbFindChange
  end
  object chkMatchCase: TCheckBox
    Left = 92
    Top = 43
    Width = 84
    Height = 17
    Caption = 'Match &case'
    TabOrder = 1
    OnClick = cbFindChange
  end
  object chkWholeWord: TCheckBox
    Left = 178
    Top = 43
    Width = 84
    Height = 17
    Caption = '&Whole word'
    TabOrder = 2
    OnClick = cbFindChange
  end
  object chkRegExp: TCheckBox
    Left = 266
    Top = 43
    Width = 122
    Height = 17
    Caption = 'Regular e&xpression'
    TabOrder = 3
    OnClick = cbFindChange
  end
  object cbReplace: TComboBox
    Left = 92
    Top = 102
    Width = 296
    Height = 21
    AutoComplete = False
    ItemHeight = 13
    TabOrder = 4
  end
  object btnNext: TButton
    Left = 402
    Top = 8
    Width = 96
    Height = 25
    Caption = 'Find &next'
    Default = True
    TabOrder = 5
    OnClick = btnFindClick
  end
  object btnPrevious: TButton
    Left = 402
    Top = 37
    Width = 96
    Height = 25
    Caption = 'Find &previous'
    TabOrder = 6
    OnClick = btnFindClick
  end
  object btnClose: TButton
    Left = 402
    Top = 66
    Width = 96
    Height = 25
    Cancel = True
    Caption = 'Close'
    TabOrder = 7
    OnClick = btnCloseClick
  end
  object btnReplace: TButton
    Left = 402
    Top = 100
    Width = 96
    Height = 25
    Caption = '&Replace'
    TabOrder = 8
    OnClick = btnReplaceClick
  end
  object btnReplaceAll: TButton
    Left = 402
    Top = 129
    Width = 96
    Height = 25
    Caption = 'Replace &all'
    TabOrder = 9
    OnClick = btnReplaceAllClick
  end
end
