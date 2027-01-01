object frmHub: TfrmHub
  Left = 215
  Top = 258
  Width = 1016
  Height = 519
  ActiveControl = edSearch
  BorderIcons = [biSystemMenu, biMaximize]
  Caption = 'LfsUI Hub'
  Color = clBtnFace
  Constraints.MinHeight = 360
  Constraints.MinWidth = 520
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poMainFormCenter
  OnShow = FormShow
  DesignSize = (
    1000
    480)
  PixelsPerInch = 96
  TextHeight = 13
  object edSearch: TEdit
    Left = 8
    Top = 8
    Width = 776
    Height = 21
    Hint = 'Search in the names, descriptions and authors'
    Anchors = [akLeft, akTop, akRight]
    ParentShowHint = False
    ShowHint = True
    TabOrder = 0
    OnChange = ShowList
  end
  object cbGroups: TComboBox
    Left = 792
    Top = 8
    Width = 200
    Height = 21
    Style = csDropDownList
    Anchors = [akTop, akRight]
    ItemHeight = 13
    ItemIndex = 0
    TabOrder = 1
    Text = 'All groups'
    OnChange = ShowList
    Items.Strings = (
      'All groups')
  end
  object lvProjects: TListView
    Left = 8
    Top = 37
    Width = 984
    Height = 290
    Anchors = [akLeft, akTop, akRight, akBottom]
    Columns = <
      item
        Caption = 'Project'
        Width = 105
      end
      item
        Caption = 'What it does'
        Width = 368
      end
      item
        Caption = 'Author'
        Width = 95
      end
      item
        Caption = 'Version'
        Width = 55
      end
      item
        Caption = 'Needs LfsUI'
        Width = 78
      end
      item
        Caption = 'Created'
        Width = 72
      end
      item
        Caption = 'Updated'
        Width = 72
      end
      item
        Caption = 'Here'
        Width = 115
      end>
    HideSelection = False
    ReadOnly = True
    RowSelect = True
    TabOrder = 2
    ViewStyle = vsReport
    OnChange = ShowSelected
    OnColumnClick = lvProjectsColumnClick
    OnCompare = lvProjectsCompare
    OnDblClick = btnTakeClick
  end
  object memAbout: TMemo
    Left = 8
    Top = 335
    Width = 984
    Height = 104
    Anchors = [akLeft, akRight, akBottom]
    ReadOnly = True
    ScrollBars = ssVertical
    TabOrder = 3
  end
  object btnReadme: TButton
    Left = 8
    Top = 447
    Width = 90
    Height = 25
    Hint = 'The readme of the project, on GitHub'
    Anchors = [akLeft, akBottom]
    Caption = 'Its page'
    ParentShowHint = False
    ShowHint = True
    TabOrder = 4
    OnClick = btnReadmeClick
  end
  object btnTake: TButton
    Left = 804
    Top = 447
    Width = 90
    Height = 25
    Anchors = [akRight, akBottom]
    Caption = 'Install'
    Default = True
    TabOrder = 5
    OnClick = btnTakeClick
  end
  object btnClose: TButton
    Left = 902
    Top = 447
    Width = 90
    Height = 25
    Anchors = [akRight, akBottom]
    Cancel = True
    Caption = 'Close'
    ModalResult = 2
    TabOrder = 6
  end
end
