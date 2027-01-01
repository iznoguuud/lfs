object frmValues: TfrmValues
  Left = 215
  Top = 258
  Width = 420
  Height = 360
  BorderIcons = [biSystemMenu]
  Caption = 'Values'
  Color = clBtnFace
  Constraints.MinHeight = 200
  Constraints.MinWidth = 420
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poMainFormCenter
  DesignSize = (
    404
    321)
  PixelsPerInch = 96
  TextHeight = 13
  object vleValues: TValueListEditor
    Left = 8
    Top = 8
    Width = 388
    Height = 272
    Hint = 'The values of the placeholders, saved with the project'
    Anchors = [akLeft, akTop, akRight, akBottom]
    Ctl3D = True
    KeyOptions = [keyEdit, keyAdd, keyDelete, keyUnique]
    ParentCtl3D = False
    TabOrder = 0
    TitleCaptions.Strings = (
      'Placeholder'
      'Value')
    ColWidths = (
      150
      232)
  end
  object btnCollect: TButton
    Left = 8
    Top = 288
    Width = 140
    Height = 25
    Hint = 'Every {name} of the screens without a value gets a row'
    Anchors = [akLeft, akBottom]
    Caption = '&Add the placeholders'
    ParentShowHint = False
    ShowHint = True
    TabOrder = 1
    OnClick = btnCollectClick
  end
  object btnRename: TButton
    Left = 154
    Top = 288
    Width = 75
    Height = 25
    Hint = 
      'The value selected gets another name, in the screens, the script' +
      ' and the test too'
    Anchors = [akLeft, akBottom]
    Caption = '&Rename...'
    ParentShowHint = False
    ShowHint = True
    TabOrder = 4
    OnClick = btnRenameClick
  end
  object btnOK: TButton
    Left = 240
    Top = 288
    Width = 75
    Height = 25
    Anchors = [akRight, akBottom]
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 2
  end
  object btnCancel: TButton
    Left = 321
    Top = 288
    Width = 75
    Height = 25
    Anchors = [akRight, akBottom]
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 3
  end
end
