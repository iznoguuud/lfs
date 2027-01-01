object frmOptions: TfrmOptions
  Left = 215
  Top = 258
  ActiveControl = lvRows
  BorderStyle = bsDialog
  Caption = 'Options'
  ClientHeight = 406
  ClientWidth = 340
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poMainFormCenter
  DesignSize = (
    340
    406)
  PixelsPerInch = 96
  TextHeight = 13
  object pgcOptions: TPageControl
    Left = 8
    Top = 8
    Width = 324
    Height = 357
    ActivePage = tsTimeline
    Anchors = [akLeft, akTop, akRight, akBottom]
    TabOrder = 0
    object tsTimeline: TTabSheet
      Caption = 'Timeline'
      DesignSize = (
        316
        329)
      object lblRows: TLabel
        Left = 12
        Top = 12
        Width = 30
        Height = 13
        Caption = '&Rows:'
        FocusControl = lvRows
      end
      object lblRowsNote: TLabel
        Left = 12
        Top = 284
        Width = 292
        Height = 39
        Anchors = [akLeft, akRight, akBottom]
        AutoSize = False
        Caption = 
          'The moments of a row that is not checked are not in the list ei' +
          'ther. To switch them alone, click the row'#39's name in the timeline' +
          '.'
        WordWrap = True
      end
      object lvRows: TListView
        Left = 12
        Top = 30
        Width = 292
        Height = 246
        Anchors = [akLeft, akTop, akRight, akBottom]
        Checkboxes = True
        Columns = <
          item
            AutoSize = True
            Width = 288
          end>
        ColumnClick = False
        HideSelection = False
        ReadOnly = True
        RowSelect = True
        ShowColumnHeaders = False
        TabOrder = 0
        ViewStyle = vsReport
      end
    end
  end
  object btnOK: TButton
    Left = 174
    Top = 373
    Width = 75
    Height = 25
    Anchors = [akRight, akBottom]
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object btnCancel: TButton
    Left = 257
    Top = 373
    Width = 75
    Height = 25
    Anchors = [akRight, akBottom]
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
end
