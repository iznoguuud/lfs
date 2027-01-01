object frmOptions: TfrmOptions
  Left = 215
  Top = 258
  BorderStyle = bsDialog
  Caption = 'Options'
  ClientHeight = 176
  ClientWidth = 460
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poMainFormCenter
  DesignSize = (
    460
    176)
  PixelsPerInch = 96
  TextHeight = 13
  object pgcOptions: TPageControl
    Left = 8
    Top = 8
    Width = 444
    Height = 127
    ActivePage = tsRecordings
    Anchors = [akLeft, akTop, akRight, akBottom]
    TabOrder = 0
    object tsRecordings: TTabSheet
      Caption = 'Recordings'
      object lblRecordings: TLabel
        Left = 12
        Top = 16
        Width = 34
        Height = 13
        Caption = '&Folder:'
        FocusControl = edtRecordings
      end
      object lblRecordingsNote: TLabel
        Left = 72
        Top = 41
        Width = 356
        Height = 52
        AutoSize = False
        Caption = 
          'LfsUI Runner takes another folder at once, its console and LfsUI' +
          ' Player from their next start on. Empty: .recordings beside the ' +
          'program'
        WordWrap = True
      end
      object edtRecordings: TEdit
        Left = 72
        Top = 12
        Width = 324
        Height = 21
        TabOrder = 0
      end
      object btnRecordings: TButton
        Left = 400
        Top = 12
        Width = 28
        Height = 21
        Caption = '...'
        TabOrder = 1
        OnClick = btnRecordingsClick
      end
    end
  end
  object btnOK: TButton
    Left = 294
    Top = 143
    Width = 75
    Height = 25
    Anchors = [akRight, akBottom]
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object btnCancel: TButton
    Left = 377
    Top = 143
    Width = 75
    Height = 25
    Anchors = [akRight, akBottom]
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
