object frmOptions: TfrmOptions
  Left = 215
  Top = 258
  BorderStyle = bsDialog
  Caption = 'Options'
  ClientHeight = 354
  ClientWidth = 420
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poMainFormCenter
  OnCloseQuery = FormCloseQuery
  DesignSize = (
    420
    354)
  PixelsPerInch = 96
  TextHeight = 13
  object pgcOptions: TPageControl
    Left = 8
    Top = 8
    Width = 404
    Height = 305
    ActivePage = tsGeneral
    Anchors = [akLeft, akTop, akRight, akBottom]
    TabOrder = 0
    object tsGeneral: TTabSheet
      Caption = 'General'
      object lblRecent: TLabel
        Left = 12
        Top = 54
        Width = 104
        Height = 13
        Caption = 'Recent projects kept:'
      end
      object lblStartPage: TLabel
        Left = 12
        Top = 88
        Width = 55
        Height = 13
        Caption = 'Start page:'
      end
      object chkOpenLast: TCheckBox
        Left = 12
        Top = 16
        Width = 380
        Height = 17
        Caption = 'Open the last project at start'
        TabOrder = 0
      end
      object edtRecent: TEdit
        Left = 140
        Top = 50
        Width = 37
        Height = 21
        TabOrder = 1
        Text = '10'
      end
      object udRecent: TUpDown
        Left = 177
        Top = 50
        Width = 16
        Height = 21
        Associate = edtRecent
        Max = 20
        Position = 10
        TabOrder = 2
      end
      object cbStartPage: TComboBox
        Left = 140
        Top = 84
        Width = 200
        Height = 21
        Style = csDropDownList
        ItemHeight = 13
        TabOrder = 3
        Items.Strings = (
          'A stripe at the left'
          'A band across the top'
          'A light page')
      end
      object chkUpdates: TCheckBox
        Left = 12
        Top = 122
        Width = 380
        Height = 17
        Caption = 'Check for updates once a day at start'
        TabOrder = 4
      end
    end
    object tsConnection: TTabSheet
      Caption = 'Connections'
      object lblServer: TLabel
        Left = 12
        Top = 15
        Width = 36
        Height = 13
        Caption = 'Server:'
      end
      object lblAddress: TLabel
        Left = 12
        Top = 61
        Width = 67
        Height = 13
        Caption = 'Address/Port:'
      end
      object lblAdminPassword: TLabel
        Left = 11
        Top = 107
        Width = 82
        Height = 13
        Caption = 'Admin password:'
      end
      object lblIName: TLabel
        Left = 12
        Top = 133
        Width = 59
        Height = 13
        Caption = 'InSim name:'
      end
      object lblUpdateRate: TLabel
        Left = 11
        Top = 159
        Width = 62
        Height = 13
        Caption = 'Update rate:'
      end
      object lblConfigFile: TLabel
        Left = 12
        Top = 230
        Width = 372
        Height = 39
        AutoSize = False
        WordWrap = True
      end
      object lblNoAddress: TLabel
        Left = 143
        Top = 82
        Width = 81
        Height = 13
        Caption = 'Empty: Local LFS'
        Enabled = False
      end
      object Bevel1: TBevel
        Left = 12
        Top = 44
        Width = 372
        Height = 9
        Shape = bsTopLine
      end
      object cbServer: TComboBox
        Left = 140
        Top = 12
        Width = 180
        Height = 21
        AutoComplete = False
        ItemHeight = 13
        TabOrder = 0
        OnChange = cbServerChange
        OnClick = cbServerClick
        OnDropDown = cbServerDropDown
      end
      object btnAddServer: TButton
        Left = 335
        Top = 11
        Width = 23
        Height = 22
        Hint = 'New server'
        Caption = '+'
        ParentShowHint = False
        ShowHint = True
        TabOrder = 1
        OnClick = btnAddServerClick
      end
      object btnRemoveServer: TButton
        Left = 361
        Top = 11
        Width = 23
        Height = 22
        Hint = 'Remove this server'
        Caption = '-'
        ParentShowHint = False
        ShowHint = True
        TabOrder = 2
        OnClick = btnRemoveServerClick
      end
      object edtAddress: TEdit
        Left = 140
        Top = 57
        Width = 112
        Height = 21
        Hint = 'Leave it empty to connect to local LFS'
        TabOrder = 3
        OnChange = edtAddressChange
      end
      object edtPort: TEdit
        Left = 260
        Top = 57
        Width = 60
        Height = 21
        TabOrder = 4
      end
      object edtAdminPassword: TEdit
        Left = 139
        Top = 103
        Width = 180
        Height = 21
        PasswordChar = '*'
        TabOrder = 5
      end
      object edtIName: TEdit
        Left = 139
        Top = 129
        Width = 180
        Height = 21
        MaxLength = 15
        TabOrder = 6
      end
      object cbUpdateRate: TComboBox
        Left = 139
        Top = 155
        Width = 180
        Height = 21
        Style = csDropDownList
        ItemHeight = 13
        TabOrder = 7
      end
      object chkHost: TCheckBox
        Left = 139
        Top = 184
        Width = 180
        Height = 17
        Caption = '&Host mode'
        TabOrder = 8
      end
    end
    object tsEditor: TTabSheet
      Caption = 'Editor'
      object lblFontCaption: TLabel
        Left = 12
        Top = 14
        Width = 26
        Height = 13
        Caption = 'Font:'
      end
      object lblFont: TLabel
        Left = 46
        Top = 14
        Width = 238
        Height = 13
        AutoSize = False
      end
      object lblCompletion: TLabel
        Left = 12
        Top = 54
        Width = 100
        Height = 13
        Caption = 'Completion list after:'
      end
      object lblCompletionUnit: TLabel
        Left = 180
        Top = 54
        Width = 155
        Height = 13
        Caption = 'letters (0: only with Ctrl+Space)'
      end
      object lblRightMargin: TLabel
        Left = 12
        Top = 90
        Width = 64
        Height = 13
        Caption = 'Right margin:'
      end
      object lblRightMarginUnit: TLabel
        Left = 180
        Top = 90
        Width = 163
        Height = 13
        Caption = 'columns, Format'#39's width (0: none)'
      end
      object btnFont: TButton
        Left = 292
        Top = 8
        Width = 96
        Height = 25
        Caption = '&Font...'
        TabOrder = 0
        OnClick = btnFontClick
      end
      object edtCompletion: TEdit
        Left = 120
        Top = 50
        Width = 37
        Height = 21
        TabOrder = 1
        Text = '3'
      end
      object udCompletion: TUpDown
        Left = 157
        Top = 50
        Width = 16
        Height = 21
        Associate = edtCompletion
        Max = 9
        Position = 3
        TabOrder = 2
      end
      object edtRightMargin: TEdit
        Left = 120
        Top = 86
        Width = 37
        Height = 21
        TabOrder = 3
        Text = '120'
      end
      object udRightMargin: TUpDown
        Left = 157
        Top = 86
        Width = 16
        Height = 21
        Associate = edtRightMargin
        Max = 400
        Position = 120
        TabOrder = 4
        Thousands = False
      end
      object chkAutoCheck: TCheckBox
        Left = 12
        Top = 124
        Width = 376
        Height = 17
        Caption = '&Check while editing: lines with a problem are underlined'
        TabOrder = 5
      end
      object chkNavigatorByName: TCheckBox
        Left = 12
        Top = 150
        Width = 376
        Height = 17
        Caption = '&Sort the list of functions over the editor by name, in each section'
        TabOrder = 6
      end
    end
    object tsFormatter: TTabSheet
      Caption = 'Formatter'
      object lblTabWidth: TLabel
        Left = 12
        Top = 16
        Width = 36
        Height = 13
        Caption = 'Indent:'
      end
      object lblTabWidthUnit: TLabel
        Left = 180
        Top = 16
        Width = 77
        Height = 13
        Caption = 'spaces per level'
      end
      object lblQuotes: TLabel
        Left = 12
        Top = 50
        Width = 39
        Height = 13
        Caption = 'Quotes:'
      end
      object lblTrailingComma: TLabel
        Left = 12
        Top = 80
        Width = 79
        Height = 13
        Caption = 'Trailing commas:'
      end
      object lblArrowParens: TLabel
        Left = 12
        Top = 110
        Width = 86
        Height = 13
        Caption = 'Arrow parameter:'
      end
      object lblQuoteProps: TLabel
        Left = 12
        Top = 140
        Width = 65
        Height = 13
        Caption = 'Quoted keys:'
      end
      object edtTabWidth: TEdit
        Left = 120
        Top = 12
        Width = 37
        Height = 21
        TabOrder = 0
        Text = '2'
      end
      object udTabWidth: TUpDown
        Left = 157
        Top = 12
        Width = 16
        Height = 21
        Associate = edtTabWidth
        Min = 1
        Max = 8
        Position = 2
        TabOrder = 1
      end
      object cbQuotes: TComboBox
        Left = 120
        Top = 46
        Width = 200
        Height = 21
        Style = csDropDownList
        ItemHeight = 13
        TabOrder = 2
        Items.Strings = (
          'Double ("text")'
          'Single ('#39'text'#39')')
      end
      object cbTrailingComma: TComboBox
        Left = 120
        Top = 76
        Width = 200
        Height = 21
        Style = csDropDownList
        ItemHeight = 13
        TabOrder = 3
        Items.Strings = (
          'All (where lines break)'
          'ES5 (not after parameters)'
          'None')
      end
      object cbArrowParens: TComboBox
        Left = 120
        Top = 106
        Width = 200
        Height = 21
        Style = csDropDownList
        ItemHeight = 13
        TabOrder = 4
        Items.Strings = (
          'In parentheses: (x) => x'
          'Without parentheses: x => x')
      end
      object cbQuoteProps: TComboBox
        Left = 120
        Top = 136
        Width = 200
        Height = 21
        Style = csDropDownList
        ItemHeight = 13
        TabOrder = 5
        Items.Strings = (
          'Only where needed'
          'All, when one must be'
          'As written')
      end
      object chkUseTabs: TCheckBox
        Left = 12
        Top = 172
        Width = 300
        Height = 17
        Caption = 'Indent with &tabs'
        TabOrder = 6
      end
      object chkSemi: TCheckBox
        Left = 12
        Top = 194
        Width = 300
        Height = 17
        Caption = '&Semicolons at the ends of statements'
        TabOrder = 7
      end
      object chkBracketSpacing: TCheckBox
        Left = 12
        Top = 216
        Width = 300
        Height = 17
        Caption = 'Spaces inside &braces: { a }'
        TabOrder = 8
      end
      object btnFormatDefaults: TButton
        Left = 12
        Top = 244
        Width = 120
        Height = 25
        Caption = '&Prettier'#39's defaults'
        TabOrder = 9
        OnClick = btnFormatDefaultsClick
      end
    end
    object tsDebugger: TTabSheet
      Caption = 'Debugger'
      object chkPauseOnErrors: TCheckBox
        Left = 12
        Top = 16
        Width = 380
        Height = 17
        Caption = '&Pause on errors (where they are thrown, caught ones too)'
        TabOrder = 0
      end
    end
    object tsAssistant: TTabSheet
      Caption = 'AI assistant'
      object lblAssistant: TLabel
        Left = 12
        Top = 16
        Width = 48
        Height = 13
        Caption = 'Assistant:'
      end
      object lblAssistantCommand: TLabel
        Left = 12
        Top = 46
        Width = 70
        Height = 13
        Caption = 'Command line:'
      end
      object lblAssistantHelp: TLabel
        Left = 12
        Top = 194
        Width = 376
        Height = 80
        AutoSize = False
        Caption = 
          'The list has the assistants installed here. {prompt} is the firs' +
          't instruction, {project} the project'#39's file, {folder} its folder' +
          ', {app} the program'#39's folder, {tools} and {pipe} the studio'#39's to' +
          'ols (MCP). The command starts in the project'#39's folder.'
        WordWrap = True
      end
      object cbAssistant: TComboBox
        Left = 120
        Top = 12
        Width = 268
        Height = 21
        Style = csDropDownList
        ItemHeight = 13
        TabOrder = 0
        OnClick = cbAssistantClick
      end
      object mmAssistantCommand: TMemo
        Left = 12
        Top = 64
        Width = 376
        Height = 122
        ReadOnly = True
        ScrollBars = ssVertical
        TabOrder = 1
        WantReturns = False
      end
    end
  end
  object btnOK: TButton
    Left = 254
    Top = 321
    Width = 75
    Height = 25
    Anchors = [akRight, akBottom]
    Caption = 'OK'
    Default = True
    ModalResult = 1
    TabOrder = 1
  end
  object btnCancel: TButton
    Left = 337
    Top = 321
    Width = 75
    Height = 25
    Anchors = [akRight, akBottom]
    Cancel = True
    Caption = 'Cancel'
    ModalResult = 2
    TabOrder = 2
  end
  object FontDialog1: TFontDialog
    Font.Charset = DEFAULT_CHARSET
    Font.Color = clWindowText
    Font.Height = -11
    Font.Name = 'Tahoma'
    Font.Style = []
    Options = [fdForceFontExist]
    Left = 8
    Top = 316
  end
end
