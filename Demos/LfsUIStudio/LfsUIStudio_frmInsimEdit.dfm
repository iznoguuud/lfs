object frmInsimEdit: TfrmInsimEdit
  Left = 215
  Top = 258
  ActiveControl = lvServers
  BorderStyle = bsDialog
  Caption = 'Servers'
  ClientHeight = 518
  ClientWidth = 764
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  OnDestroy = FormDestroy
  OnShow = FormShow
  DesignSize = (
    764
    518)
  PixelsPerInch = 96
  TextHeight = 13
  object lblProblem: TLabel
    Left = 8
    Top = 490
    Width = 408
    Height = 13
    Anchors = [akLeft, akBottom]
    AutoSize = False
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clRed
    Font.Height = -11
    Font.Name = 'Tahoma'
    Font.Style = [fsBold]
    ParentFont = False
  end
  object gbServers: TGroupBox
    Left = 8
    Top = 8
    Width = 336
    Height = 469
    Anchors = [akLeft, akTop, akBottom]
    Caption = ' Servers '
    TabOrder = 0
    DesignSize = (
      336
      469)
    object lvServers: TListView
      Left = 12
      Top = 20
      Width = 312
      Height = 403
      Hint = 'Drag a server to move it: the first one is used at first'
      Anchors = [akLeft, akTop, akBottom]
      Columns = <
        item
          Caption = 'Name'
          Width = 156
        end
        item
          Caption = 'LFS runs on'
          Width = 150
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
      OnClick = lvServersClick
    end
    object btnAdd: TButton
      Left = 12
      Top = 431
      Width = 152
      Height = 25
      Hint = 'A new server, with settings of its own'
      Anchors = [akLeft, akBottom]
      Caption = '&Add'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 1
      OnClick = btnAddClick
    end
    object btnRemove: TButton
      Left = 172
      Top = 431
      Width = 152
      Height = 25
      Hint = 'Take the server out of the file; its projects'#39' data stays'
      Anchors = [akLeft, akBottom]
      Caption = '&Remove'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 2
      OnClick = btnRemoveClick
    end
  end
  object gbServer: TGroupBox
    Left = 360
    Top = 8
    Width = 396
    Height = 68
    Caption = ' Server '
    TabOrder = 1
    object lblName: TLabel
      Left = 12
      Top = 23
      Width = 31
      Height = 13
      Caption = '&Name:'
      FocusControl = edtName
    end
    object lblNameNote: TLabel
      Left = 128
      Top = 45
      Width = 256
      Height = 13
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clGrayText
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
    end
    object edtName: TEdit
      Left = 128
      Top = 20
      Width = 256
      Height = 21
      TabOrder = 0
      OnChange = edtNameChange
    end
  end
  object gbConnection: TGroupBox
    Left = 360
    Top = 84
    Width = 396
    Height = 104
    Caption = ' Connection '
    TabOrder = 2
    object lblPort: TLabel
      Left = 304
      Top = 46
      Width = 24
      Height = 13
      Caption = 'Port:'
      FocusControl = edtPort
    end
    object lblAdminPassword: TLabel
      Left = 12
      Top = 74
      Width = 82
      Height = 13
      Caption = 'Admin &password:'
      FocusControl = edtAdminPassword
    end
    object rbLocal: TRadioButton
      Left = 12
      Top = 20
      Width = 372
      Height = 17
      Caption = 'LFS on &this computer: its port is found by itself'
      TabOrder = 0
      OnClick = PlaceClick
    end
    object rbRemote: TRadioButton
      Left = 12
      Top = 45
      Width = 114
      Height = 17
      Caption = 'LFS at this add&ress:'
      TabOrder = 1
      OnClick = PlaceClick
    end
    object edtAddress: TEdit
      Left = 128
      Top = 43
      Width = 168
      Height = 21
      TabOrder = 2
      OnChange = EditChange
    end
    object edtPort: TEdit
      Left = 332
      Top = 43
      Width = 52
      Height = 21
      Hint = 'LFS'#39's InSim port at that address: /insim=29999'
      MaxLength = 5
      ParentShowHint = False
      ShowHint = True
      TabOrder = 3
      OnChange = EditChange
    end
    object edtAdminPassword: TEdit
      Left = 128
      Top = 71
      Width = 196
      Height = 21
      Hint = 'LFS'#39's admin password, when it asks for one'
      ParentShowHint = False
      PasswordChar = '*'
      ShowHint = True
      TabOrder = 4
      OnChange = EditChange
    end
    object chkShowPassword: TCheckBox
      Left = 332
      Top = 73
      Width = 52
      Height = 17
      Caption = 'Sho&w'
      TabOrder = 5
      OnClick = chkShowPasswordClick
    end
  end
  object gbInLfs: TGroupBox
    Left = 360
    Top = 196
    Width = 396
    Height = 126
    Caption = ' In LFS '
    TabOrder = 3
    object lblUpdateRate: TLabel
      Left = 12
      Top = 68
      Width = 66
      Height = 13
      Caption = 'Car p&ositions:'
      FocusControl = cbUpdateRate
    end
    object lblIName: TLabel
      Left = 12
      Top = 96
      Width = 81
      Height = 13
      Caption = '&Shown in LFS as:'
      FocusControl = edtIName
    end
    object lblPrefix: TLabel
      Left = 296
      Top = 96
      Width = 32
      Height = 13
      Alignment = taRightJustify
      Caption = 'Pre&fix:'
      FocusControl = edtPrefix
    end
    object chkHost: TCheckBox
      Left = 12
      Top = 20
      Width = 372
      Height = 17
      Hint = 'For a server this LFS hosts, or one where you know the password'
      Caption = 
        '&Host mode: every player of the server gets the projects'#39' screen' +
        's'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 0
      OnClick = chkKeyClick
    end
    object chkWatchOnly: TCheckBox
      Left = 12
      Top = 42
      Width = 372
      Height = 17
      Hint = 
        'Beside another program that looks after the server, to try LfsUI' +
        ': the log tells what would have been done'
      Caption = 'Wat&ch only: nothing the projects do reaches LFS'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 1
      OnClick = chkKeyClick
    end
    object cbUpdateRate: TComboBox
      Left = 128
      Top = 65
      Width = 256
      Height = 21
      Hint = 'How often LFS tells where the cars are'
      Style = csDropDownList
      ItemHeight = 13
      ParentShowHint = False
      ShowHint = True
      TabOrder = 2
      OnChange = cbUpdateRateChange
    end
    object edtIName: TEdit
      Left = 128
      Top = 93
      Width = 144
      Height = 21
      Hint = 'The program'#39's name in LFS, up to 15 characters'
      MaxLength = 15
      ParentShowHint = False
      ShowHint = True
      TabOrder = 3
      OnChange = EditChange
    end
    object edtPrefix: TEdit
      Left = 332
      Top = 93
      Width = 52
      Height = 21
      Hint = 'What a line typed in LFS begins with to be a command: !menu'
      MaxLength = 1
      ParentShowHint = False
      ShowHint = True
      TabOrder = 4
      OnChange = EditChange
    end
  end
  object gbThisComputer: TGroupBox
    Left = 360
    Top = 330
    Width = 396
    Height = 68
    Caption = ' This computer '
    TabOrder = 4
    object lblLfsFolder: TLabel
      Left = 12
      Top = 23
      Width = 52
      Height = 13
      Caption = 'LFS fol&der:'
      FocusControl = edtLfsFolder
    end
    object lblLfsFolderNote: TLabel
      Left = 128
      Top = 45
      Width = 256
      Height = 13
      AutoSize = False
      Caption = 'The tracks are read from it, for any server.'
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clGrayText
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
    end
    object edtLfsFolder: TEdit
      Left = 128
      Top = 20
      Width = 224
      Height = 21
      TabOrder = 0
      OnChange = EditChange
    end
    object btnLfsFolder: TButton
      Left = 358
      Top = 19
      Width = 26
      Height = 23
      Hint = 'Choose LFS.exe'
      Caption = '...'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 1
      OnClick = btnLfsFolderClick
    end
  end
  object gbAlert: TGroupBox
    Left = 360
    Top = 406
    Width = 396
    Height = 71
    Caption = ' When something fails '
    TabOrder = 5
    object lblAlertAddress: TLabel
      Left = 12
      Top = 23
      Width = 69
      Height = 13
      Caption = 'Te&ll errors at:'
      FocusControl = edtAlertAddress
    end
    object lblAlertNote: TLabel
      Left = 128
      Top = 45
      Width = 256
      Height = 13
      AutoSize = False
      Font.Charset = DEFAULT_CHARSET
      Font.Color = clGrayText
      Font.Height = -11
      Font.Name = 'Tahoma'
      Font.Style = []
      ParentFont = False
      ShowAccelChar = False
    end
    object edtAlertAddress: TEdit
      Left = 128
      Top = 20
      Width = 184
      Height = 21
      Hint =
        'LfsUI Runner writes there when a project has an error or LFS is ' +
        'gone. Keep the address to yourself: who has it can write there t' +
        'oo'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 0
      OnChange = EditChange
    end
    object btnTryAlert: TButton
      Left = 320
      Top = 18
      Width = 64
      Height = 25
      Hint = 'Send a line to this address now'
      Caption = 'Tr&y'
      ParentShowHint = False
      ShowHint = True
      TabOrder = 1
      OnClick = btnTryAlertClick
    end
  end
  object btnOK: TButton
    Left = 588
    Top = 484
    Width = 80
    Height = 25
    Anchors = [akRight, akBottom]
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 6
  end
  object btnCancel: TButton
    Left = 676
    Top = 484
    Width = 80
    Height = 25
    Anchors = [akRight, akBottom]
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 7
  end
  object btnNotepad: TButton
    Left = 456
    Top = 484
    Width = 112
    Height = 25
    Hint = 'Save what you changed and open the file in Notepad'
    Anchors = [akLeft, akBottom]
    Caption = 'Open &in Notepad'
    ModalResult = 6
    ParentShowHint = False
    ShowHint = True
    TabOrder = 8
    Visible = False
  end
  object OpenDialog1: TOpenDialog
    FileName = 'LFS.exe'
    Filter = 'Live for Speed (LFS.exe)|LFS.exe'
    Options = [ofHideReadOnly, ofFileMustExist, ofEnableSizing]
    Title = 'Where is LFS?'
    Left = 32
    Top = 72
  end
end
