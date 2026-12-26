object frmAlign: TfrmAlign
  Left = 215
  Top = 258
  BorderStyle = bsDialog
  Caption = 'Align'
  ClientHeight = 241
  ClientWidth = 320
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  KeyPreview = True
  OldCreateOrder = True
  Position = poMainFormCenter
  DesignSize = (
    320
    241)
  PixelsPerInch = 96
  TextHeight = 13
  object grpHorizontal: TRadioGroup
    Left = 9
    Top = 8
    Width = 147
    Height = 193
    Anchors = [akLeft, akTop, akBottom]
    Caption = 'Horizontal Alignment'
    ItemIndex = 0
    Items.Strings = (
      'Unchanged'
      'Left'
      'Center'
      'Right'
      'Center in parent'
      'Space evenly')
    TabOrder = 0
  end
  object grpVertical: TRadioGroup
    Left = 165
    Top = 8
    Width = 147
    Height = 193
    Anchors = [akLeft, akTop, akBottom]
    Caption = 'Vertical Alignment'
    ItemIndex = 0
    Items.Strings = (
      'Unchanged'
      'Top'
      'Center'
      'Bottom'
      'Center in parent'
      'Space evenly')
    TabOrder = 1
  end
  object btnOK: TButton
    Left = 156
    Top = 208
    Width = 75
    Height = 25
    Anchors = [akRight, akBottom]
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 2
  end
  object btnCancel: TButton
    Left = 237
    Top = 208
    Width = 75
    Height = 25
    Anchors = [akRight, akBottom]
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 3
  end
end
