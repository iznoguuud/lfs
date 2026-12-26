object frmRaceMap: TfrmRaceMap
  Left = 340
  Top = 240
  Width = 370
  Height = 357
  BorderIcons = [biSystemMenu, biMaximize]
  BorderWidth = 5
  Caption = 'Race map'
  Color = clBtnFace
  Font.Charset = DEFAULT_CHARSET
  Font.Color = clWindowText
  Font.Height = -11
  Font.Name = 'Tahoma'
  Font.Style = []
  OldCreateOrder = True
  Position = poMainFormCenter
  ShowHint = True
  OnDestroy = FormDestroy
  PixelsPerInch = 96
  TextHeight = 13
  object LfsRaceMap1: TLfsRaceMap
    Left = 0
    Top = 0
    Width = 344
    Height = 308
    Align = alClient
    Caption = 'Not connected to LFS'
    TitleFont.Charset = ANSI_CHARSET
    TitleFont.Color = clWindowText
    TitleFont.Height = -21
    TitleFont.Name = 'Trebuchet MS'
    TitleFont.Style = [fsBold]
    BorderColor = clHighlight
    ScaleFont.Charset = ANSI_CHARSET
    ScaleFont.Color = clWindowText
    ScaleFont.Height = -11
    ScaleFont.Name = 'Tahoma'
    ScaleFont.Style = []
    PointFont.Charset = ANSI_CHARSET
    PointFont.Color = clWindowText
    PointFont.Height = -8
    PointFont.Name = 'Tahoma'
    PointFont.Style = []
    ZoomUnit = 1.100000023841858000
    MouseActions = [rmaViewOnClick, rmaFitOnDblClick, rmaCarHint]
    ShowTraces = False
  end
end
