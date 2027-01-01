object frmDesigner: TfrmDesigner
  Left = 320
  Top = 160
  BorderStyle = bsNone
  Caption = 'Screen designer'
  ClientHeight = 488
  ClientWidth = 1104
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poDesigned
  ShowHint = True
  OnCreate = FormCreate
  OnDestroy = FormDestroy
  PixelsPerInch = 96
  TextHeight = 13
  object Panel1: TLfsSplitPanel
    Left = 0
    Top = 0
    Width = 1104
    Height = 488
    Align = alClient
    TabOrder = 0
    object pnlDesigner: TLfsSplitPanel
      Left = 0
      Top = 0
      Width = 800
      Height = 488
      Align = alClient
      TabOrder = 0
      object Panel2: TPanel
        Left = 0
        Top = 0
        Width = 800
        Height = 488
        Align = alClient
        BevelOuter = bvNone
        BorderStyle = bsSingle
        Color = clAppWorkSpace
        FullRepaint = False
        ParentBackground = False
        TabOrder = 0
        object ToolBar1: TToolBar
          Left = 0
          Top = 0
          Width = 796
          Height = 27
          AutoSize = True
          BorderWidth = 1
          EdgeBorders = [ebBottom]
          EdgeInner = esNone
          EdgeOuter = esRaised
          Flat = True
          Images = frmMain.ImageList1
          ParentColor = False
          ParentShowHint = False
          ShowHint = True
          TabOrder = 0
          Transparent = False
          object tbScreenNew: TToolButton
            Left = 0
            Top = 0
            Action = actScreenNew
          end
          object tbSep1: TToolButton
            Left = 23
            Top = 0
            Width = 8
            Style = tbsSeparator
          end
          object tbZoomIn: TToolButton
            Left = 31
            Top = 0
            Action = actZoomIn
          end
          object tbZoomOut: TToolButton
            Left = 54
            Top = 0
            Action = actZoomOut
          end
          object tbZoomFit: TToolButton
            Left = 77
            Top = 0
            Action = actZoomFit
          end
          object tbSep2: TToolButton
            Left = 100
            Top = 0
            Width = 8
            Style = tbsSeparator
          end
          object tbScreenShape: TToolButton
            Left = 108
            Top = 0
            Hint = 'The shape of the LFS screen: LFS stretches its 200 units to it'
            DropdownMenu = popAspect
            ImageIndex = 40
            Style = tbsDropDown
            OnClick = tbScreenShapeClick
          end
          object tbSep4: TToolButton
            Left = 146
            Top = 0
            Width = 8
            Style = tbsSeparator
          end
          object tbLocalPreview: TToolButton
            Left = 154
            Top = 0
            Action = actLocalPreview
            Style = tbsCheck
          end
          object tbSep6: TToolButton
            Left = 177
            Top = 0
            Width = 8
            Style = tbsSeparator
          end
          object tbShowIDs: TToolButton
            Left = 185
            Top = 0
            Action = actShowIDs
            Style = tbsCheck
          end
          object tbSnapToGrid: TToolButton
            Left = 208
            Top = 0
            Action = actSnapToGrid
            Style = tbsCheck
          end
          object tbSnapLines: TToolButton
            Left = 231
            Top = 0
            Action = actSnapLines
            Style = tbsCheck
          end
          object tbAlign: TToolButton
            Left = 254
            Top = 0
            Action = actAlign
          end
          object tbSep3: TToolButton
            Left = 277
            Top = 0
            Width = 8
            Style = tbsSeparator
          end
          object tbToolSelect: TToolButton
            Left = 285
            Top = 0
            Action = actToolSelect
            Style = tbsCheck
          end
          object tbToolPanel: TToolButton
            Left = 308
            Top = 0
            Action = actToolPanel
            Style = tbsCheck
          end
          object tbToolButton: TToolButton
            Left = 331
            Top = 0
            Action = actToolButton
            Style = tbsCheck
          end
          object tbToolText: TToolButton
            Left = 354
            Top = 0
            Action = actToolText
            Style = tbsCheck
          end
        end
        object LfsUIDesigner1: TLfsUIDesigner
          Left = 0
          Top = 27
          Width = 796
          Height = 457
          BorderStyle = bsNone
          Ctl3D = True
          ParentCtl3D = False
          AspectRatio = arAuto
          ScreenPadding = 0
          Align = alClient
          PopupMenu = PopupMenu1
          TabOrder = 1
          OnEdit = DesignerEdit
          OnPointer = DesignerPointer
        end
      end
    end
    object pnlLeft: TLfsSplitPanel
      Left = 804
      Top = 0
      Width = 300
      Height = 488
      Split = lsHorizontal
      TabOrder = 1
      object pnlTree: TLfsSplitPanel
        Left = 0
        Top = 0
        Width = 300
        Height = 258
        MinSize = 60
        Align = alClient
        TabOrder = 0
        object LfsUITreeView1: TLfsUITreeView
          Left = 0
          Top = 0
          Width = 300
          Height = 258
          ScreenImageIndex = 0
          PanelImageIndex = 2
          ButtonImageIndex = 3
          TextImageIndex = 4
          GroupImageIndex = 5
          Align = alClient
          Images = frmMain.ImageList1
          Indent = 19
          ScreenPopupMenu = popScreens
          ElementPopupMenu = PopupMenu1
          RightClickSelect = True
          TabOrder = 0
          OnScreenSelect = TreeScreenSelect
          OnScreenText = TreeScreenText
        end
      end
      object pnlInspector: TLfsSplitPanel
        Left = 0
        Top = 262
        Width = 300
        Height = 226
        MinSize = 60
        TabOrder = 1
        object LfsUIInspector1: TLfsUIInspector
          Left = 0
          Top = 0
          Width = 300
          Height = 226
          Ctl3D = True
          ParentCtl3D = False
          OnSuggest = InspectorSuggest
          OnScreenChange = InspectorScreenChange
          Align = alClient
          TabOrder = 0
        end
      end
    end
  end
  object ActionList1: TActionList
    Images = frmMain.ImageList1
    OnUpdate = ActionList1Update
    Left = 24
    Top = 52
    object actUndo: TAction
      Category = 'Edit'
      Caption = 'Undo'
      ShortCut = 16474
      OnExecute = actUndoExecute
    end
    object actRedo: TAction
      Category = 'Edit'
      Caption = 'Redo'
      ShortCut = 16473
      OnExecute = actRedoExecute
    end
    object actCut: TAction
      Category = 'Edit'
      Caption = 'Cu&t'
      Hint = 'Cut'
      ImageIndex = 10
      ShortCut = 16472
      OnExecute = actClipboardExecute
    end
    object actCopy: TAction
      Category = 'Edit'
      Caption = '&Copy'
      Hint = 'Copy'
      ImageIndex = 11
      ShortCut = 16451
      OnExecute = actClipboardExecute
    end
    object actPaste: TAction
      Category = 'Edit'
      Caption = '&Paste'
      Hint = 'Paste'
      ImageIndex = 12
      ShortCut = 16470
      OnExecute = actClipboardExecute
    end
    object actDelete: TAction
      Category = 'Edit'
      Caption = '&Delete'
      Hint = 'Delete the selected elements'
      ImageIndex = 15
      ShortCut = 46
      OnExecute = actDeleteExecute
    end
    object actSelectAll: TAction
      Category = 'Edit'
      Caption = 'Select &all'
      ShortCut = 16449
      OnExecute = actClipboardExecute
    end
    object actAlign: TAction
      Category = 'Edit'
      Caption = 'Al&ign...'
      Hint = 'Align the selected elements'
      ImageIndex = 17
      OnExecute = actAlignExecute
    end
    object actBringToFront: TAction
      Category = 'Edit'
      Caption = 'Bring to &front'
      OnExecute = actOrderExecute
    end
    object actSendToBack: TAction
      Category = 'Edit'
      Caption = 'Send to &back'
      OnExecute = actOrderExecute
    end
    object actGroup: TAction
      Category = 'Edit'
      Caption = '&Group'
      Hint = 
        'Group the selected elements: they are selected and moved togethe' +
        'r'
      ShortCut = 16455
      OnExecute = actGroupExecute
    end
    object actUngroup: TAction
      Category = 'Edit'
      Caption = '&Ungroup'
      Hint = 'Ungroup the selected groups'
      ShortCut = 24647
      OnExecute = actGroupExecute
    end
    object actFreeIDs: TAction
      Category = 'Edit'
      Caption = 'Give f&ree IDs'
      Hint = 
        'Give free IDs to the elements that share one with a screen shown' +
        ' with this one'
      OnExecute = actFreeIDsExecute
    end
    object actToolSelect: TAction
      Category = 'Insert'
      Caption = 'Pointer'
      GroupIndex = 1
      Hint = 'Select, move and resize'
      ImageIndex = 1
      OnExecute = actToolExecute
    end
    object actToolPanel: TAction
      Tag = 1
      Category = 'Insert'
      Caption = '&Panel'
      GroupIndex = 1
      Hint = 'Add a panel (Shift: add several)'
      ImageIndex = 2
      OnExecute = actToolExecute
    end
    object actToolButton: TAction
      Tag = 2
      Category = 'Insert'
      Caption = '&Button'
      GroupIndex = 1
      Hint = 'Add a button (Shift: add several)'
      ImageIndex = 3
      OnExecute = actToolExecute
    end
    object actToolText: TAction
      Tag = 3
      Category = 'Insert'
      Caption = '&Text'
      GroupIndex = 1
      Hint = 'Add a text (Shift: add several)'
      ImageIndex = 4
      OnExecute = actToolExecute
    end
    object actShowIDs: TAction
      Category = 'View'
      Caption = 'Show IDs'
      Hint = 'Show the button IDs'
      ImageIndex = 37
      ShortCut = 16457
      OnExecute = actShowIDsExecute
    end
    object actSnapToGrid: TAction
      Category = 'View'
      Caption = 'Snap to grid'
      Hint = 'Moves, resizes and inserts snap to the grid'
      ImageIndex = 38
      OnExecute = actSnapExecute
    end
    object actSnapLines: TAction
      Category = 'View'
      Caption = 'Snap lines'
      Hint = 
        'Edges, centres and text baselines snap to the other elements (Ct' +
        'rl+L; Alt: no snapping)'
      ImageIndex = 39
      ShortCut = 16460
      OnExecute = actSnapExecute
    end
    object actAspectAuto: TAction
      Tag = 4
      Category = 'View'
      Caption = '&Auto'
      GroupIndex = 2
      OnExecute = actAspectExecute
    end
    object actAspect43: TAction
      Category = 'View'
      Caption = '&4:3'
      GroupIndex = 2
      OnExecute = actAspectExecute
    end
    object actAspect1610: TAction
      Tag = 1
      Category = 'View'
      Caption = '16:1&0'
      GroupIndex = 2
      OnExecute = actAspectExecute
    end
    object actAspect169: TAction
      Tag = 2
      Category = 'View'
      Caption = '16:&9'
      GroupIndex = 2
      OnExecute = actAspectExecute
    end
    object actAspect219: TAction
      Tag = 3
      Category = 'View'
      Caption = '&21:9'
      GroupIndex = 2
      OnExecute = actAspectExecute
    end
    object actZoomIn: TAction
      Tag = 1
      Category = 'View'
      Caption = 'Zoom in'
      Hint = 'Zoom in (Ctrl+wheel)'
      ImageIndex = 19
      ShortCut = 16571
      OnExecute = actZoomExecute
    end
    object actZoomOut: TAction
      Tag = 2
      Category = 'View'
      Caption = 'Zoom out'
      Hint = 'Zoom out (Ctrl+wheel)'
      ImageIndex = 20
      ShortCut = 16573
      OnExecute = actZoomExecute
    end
    object actZoomFit: TAction
      Category = 'View'
      Caption = 'Zoom to fit'
      Hint = 'The whole screen in the window'
      ImageIndex = 18
      ShortCut = 16432
      OnExecute = actZoomExecute
    end
    object actLocalPreview: TAction
      Category = 'View'
      Caption = 'Local preview'
      Hint = 
        'Show the layout as LFS shows it: no grid, outlines, IDs or selec' +
        'tion (F5; Esc: back)'
      ImageIndex = 9
      ShortCut = 116
      OnExecute = actLocalPreviewExecute
    end
    object actScreenNew: TAction
      Category = 'Screen'
      Caption = '&New screen'
      Hint = 'Add an empty screen to the project'
      ImageIndex = 41
      ShortCut = 24654
      OnExecute = actScreenNewExecute
    end
    object actScreenDuplicate: TAction
      Category = 'Screen'
      Caption = '&Duplicate screen'
      Hint = 'Add a copy of the screen'
      OnExecute = actScreenDuplicateExecute
    end
    object actScreenDelete: TAction
      Category = 'Screen'
      Caption = 'De&lete screen'
      Hint = 'Remove the screen from the project'
      OnExecute = actScreenDeleteExecute
    end
    object actScreenUp: TAction
      Category = 'Screen'
      Caption = 'Move &up'
      OnExecute = actScreenMoveExecute
    end
    object actScreenDown: TAction
      Tag = 1
      Category = 'Screen'
      Caption = 'Move do&wn'
      OnExecute = actScreenMoveExecute
    end
    object actScreenImport: TAction
      Category = 'Screen'
      Caption = '&Import screens...'
      Hint = 'Add .lfsui layouts to the project as screens'
      OnExecute = actScreenImportExecute
    end
    object actScreenExport: TAction
      Category = 'Screen'
      Caption = 'Save &as layout...'
      Hint = 'Save the screen'#39's layout as a .lfsui'
      OnExecute = actScreenExportExecute
    end
  end
  object PopupMenu1: TPopupMenu
    Images = frmMain.ImageList1
    Left = 56
    Top = 52
    object popAddElement: TMenuItem
      Caption = 'Add &element'
      object popAddPanel: TMenuItem
        Action = actToolPanel
      end
      object popAddButton: TMenuItem
        Action = actToolButton
      end
      object popAddText: TMenuItem
        Action = actToolText
      end
    end
    object N1: TMenuItem
      Caption = '-'
    end
    object popCut: TMenuItem
      Action = actCut
    end
    object popCopy: TMenuItem
      Action = actCopy
    end
    object popPaste: TMenuItem
      Action = actPaste
    end
    object popDelete: TMenuItem
      Action = actDelete
    end
    object popSelectAll: TMenuItem
      Action = actSelectAll
    end
    object N2: TMenuItem
      Caption = '-'
    end
    object popAlign: TMenuItem
      Action = actAlign
    end
    object N3: TMenuItem
      Caption = '-'
    end
    object popBringToFront: TMenuItem
      Action = actBringToFront
    end
    object popSendToBack: TMenuItem
      Action = actSendToBack
    end
    object N4: TMenuItem
      Caption = '-'
    end
    object popGroup: TMenuItem
      Action = actGroup
    end
    object popUngroup: TMenuItem
      Action = actUngroup
    end
    object N8: TMenuItem
      Caption = '-'
    end
    object popFreeIDs: TMenuItem
      Action = actFreeIDs
    end
  end
  object popScreens: TPopupMenu
    Images = frmMain.ImageList1
    Left = 88
    Top = 52
    object popScreenNew: TMenuItem
      Action = actScreenNew
    end
    object N7: TMenuItem
      Caption = '-'
    end
    object popScreenDuplicate: TMenuItem
      Action = actScreenDuplicate
    end
    object popScreenDelete: TMenuItem
      Action = actScreenDelete
    end
    object N5: TMenuItem
      Caption = '-'
    end
    object popScreenUp: TMenuItem
      Action = actScreenUp
    end
    object popScreenDown: TMenuItem
      Action = actScreenDown
    end
    object N6: TMenuItem
      Caption = '-'
    end
    object popScreenImport: TMenuItem
      Action = actScreenImport
    end
    object popScreenSaveAs: TMenuItem
      Action = actScreenExport
    end
  end
  object popAspect: TPopupMenu
    Left = 120
    Top = 52
    object popAspectAuto: TMenuItem
      Action = actAspectAuto
      GroupIndex = 2
      RadioItem = True
    end
    object popAspect43: TMenuItem
      Action = actAspect43
      GroupIndex = 2
      RadioItem = True
    end
    object popAspect1610: TMenuItem
      Action = actAspect1610
      GroupIndex = 2
      RadioItem = True
    end
    object popAspect169: TMenuItem
      Action = actAspect169
      GroupIndex = 2
      RadioItem = True
    end
    object popAspect219: TMenuItem
      Action = actAspect219
      GroupIndex = 2
      RadioItem = True
    end
  end
  object dlgImport: TOpenDialog
    DefaultExt = 'lfsui'
    Filter = 'LfsUI layouts (*.lfsui)|*.lfsui|All files (*.*)|*.*'
    Options = [ofHideReadOnly, ofAllowMultiSelect, ofFileMustExist, ofEnableSizing]
    Title = 'Import screens'
    Left = 152
    Top = 52
  end
  object dlgExport: TSaveDialog
    DefaultExt = 'lfsui'
    Filter = 'LfsUI layouts (*.lfsui)|*.lfsui|All files (*.*)|*.*'
    Options = [ofOverwritePrompt, ofHideReadOnly, ofEnableSizing]
    Title = 'Save the screen as a layout'
    Left = 184
    Top = 52
  end
end
