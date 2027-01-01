object frmLapper: TfrmLapper
  Left = 215
  Top = 258
  ActiveControl = edtFolder
  BorderStyle = bsDialog
  Caption = 'Import from LFSLapper'
  ClientHeight = 598
  ClientWidth = 900
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poMainFormCenter
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  PixelsPerInch = 96
  TextHeight = 13
  object lblProblem: TLabel
    Left = 8
    Top = 571
    Width = 690
    Height = 13
    AutoSize = False
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clRed
    Font.Height = -11
    Font.Name = 'Tahoma'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object gbLapper: TGroupBox
    Left = 8
    Top = 8
    Width = 884
    Height = 68
    Caption = ' LFSLapper '
    TabOrder = 0
    object lblFolder: TLabel
      Left = 12
      Top = 23
      Width = 34
      Height = 13
      Caption = '&Folder:'
      FocusControl = edtFolder
    end
    object lblFolderNote: TLabel
      Left = 128
      Top = 45
      Width = 377
      Height = 13
      Caption = 'The one LFSLapper.exe is in. It is only read: LFSLapper goes on as it is.'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clGrayText
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
    end
    object edtFolder: TEdit
      Left = 128
      Top = 20
      Width = 712
      Height = 21
      TabOrder = 0
      OnChange = edtFolderChange
    end
    object btnFolder: TButton
      Left = 846
      Top = 19
      Width = 26
      Height = 23
      Hint = 'Choose the folder'
      Caption = '...'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 1
      OnClick = btnFolderClick
    end
  end
  object gbServers: TGroupBox
    Left = 8
    Top = 84
    Width = 884
    Height = 106
    Caption = ' Servers '
    TabOrder = 1
    object lvServers: TListView
      Left = 12
      Top = 20
      Width = 860
      Height = 74
      Checkboxes = True
      Columns = <
        item
          Caption = 'Name'
          Width = 200
        end
        item
          Caption = 'LFS runs on'
          Width = 205
        end
        item
          Caption = 'Here'
          Width = 260
        end
        item
          Caption = 'Lap records'
          Width = 170
        end>
      ColumnClick = False
      HideSelection = False
      ReadOnly = True
      RowSelect = True
      ParentShowHint = False
      ShowHint = True
      TabOrder = 0
      ViewStyle = vsReport
      OnChange = lvServersChange
    end
  end
  object gbTaken: TGroupBox
    Left = 8
    Top = 198
    Width = 884
    Height = 200
    Caption = ' What comes along '
    TabOrder = 2
    object lvTaken: TListView
      Left = 12
      Top = 20
      Width = 860
      Height = 168
      Columns = <
        item
          Caption = 'Rule'
          Width = 200
        end
        item
          Caption = 'In LFSLapper'
          Width = 205
        end
        item
          Caption = 'Settings of admin and laptimes'
          Width = 215
        end
        item
          Caption = 'Note'
          Width = 215
        end>
      ColumnClick = False
      HideSelection = False
      ReadOnly = True
      RowSelect = True
      ParentShowHint = False
      ShowHint = True
      TabOrder = 0
      ViewStyle = vsReport
      OnInfoTip = RuleTip
    end
  end
  object gbLeft: TGroupBox
    Left = 8
    Top = 406
    Width = 884
    Height = 126
    Caption = ' What does not '
    TabOrder = 3
    object lvLeft: TListView
      Left = 12
      Top = 20
      Width = 860
      Height = 94
      Columns = <
        item
          Caption = 'Rule'
          Width = 200
        end
        item
          Caption = 'Why'
          Width = 635
        end>
      ColumnClick = False
      HideSelection = False
      ReadOnly = True
      RowSelect = True
      ParentShowHint = False
      ShowHint = True
      TabOrder = 0
      ViewStyle = vsReport
      OnInfoTip = RuleTip
    end
  end
  object chkWatchOnly: TCheckBox
    Left = 20
    Top = 542
    Width = 680
    Height = 17
    Caption = 
      '&Watch only at first: LFSLapper goes on looking after the server' +
      ', the log tells what LfsUI would do'
    Checked = True
    State = cbChecked
    TabOrder = 4
  end
  object btnImport: TButton
    Left = 724
    Top = 564
    Width = 80
    Height = 25
    Caption = '&Import'
    Default = True
    ModalResult = 1
    TabOrder = 5
  end
  object btnCancel: TButton
    Left = 812
    Top = 564
    Width = 80
    Height = 25
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 6
  end
end
