{**********************************************************}
{                                                          }
{     LFS Interface System                                 }
{                                                          }
{     Copyright (c) 2026 iznoguuud                         }
{     Licensed under the MIT License: see LICENSE.txt      }
{     https://github.com/iznoguuud/lfs                     }
{                                                          }
{**********************************************************}

unit LfsScreenView;

{$INCLUDE .\LfsDefines.inc}

// TLfsScreenView: the screen a player had at the moment a TLfsGamePlayer shows (its Watched), with the menus and HUDs
// of the projects as LFS drew them. It fits, zooms and pans as the designer does (TLfsScreenControl); a double click
// zooms to the buttons, another one shows the whole screen again.

interface

uses
  Windows, Classes, Types, Graphics, Math, LfsUI, LfsUIDraw, LfsGamePlayer;

type
  TLfsScreenView = class(TLfsScreenControl, ILfsPlayerView)
  private
    FPlayer: TLfsGamePlayer;
    FShown: Integer; // the player's ScreenChanges when it was drawn last
    procedure SetPlayer(const Value: TLfsGamePlayer);
    procedure PlayerChanged(Change: TLfsPlayerChange);
  protected
    procedure Notification(AComponent: TComponent; Operation: TOperation); override;
    procedure DrawContent(Canvas: TCanvas); override;
    procedure DblClick; override;
  public
    destructor Destroy; override;
    // Zoomed until the buttons on the screen fill the control
    procedure ZoomToButtons;
  published
    property Player: TLfsGamePlayer read FPlayer write SetPlayer;
    property Font;
    property ParentFont;
    property OnClick;
    property OnDblClick;
    property OnMouseDown;
    property OnMouseUp;
    property OnResize;
  end;

implementation

destructor TLfsScreenView.Destroy;
begin
  Player := nil;
  inherited;
end;

procedure TLfsScreenView.Notification(AComponent: TComponent; Operation: TOperation);
begin
  inherited;
  if (Operation <> opRemove) or (AComponent <> FPlayer) then exit;
  FPlayer := nil;
  Invalidate;
end;

procedure TLfsScreenView.SetPlayer(const Value: TLfsGamePlayer);
begin
  if Value = FPlayer then exit;
  TLfsGamePlayer.Link(Self, FPlayer, Value);
  if not (csDestroying in ComponentState) then Invalidate;
end;

procedure TLfsScreenView.PlayerChanged(Change: TLfsPlayerChange);
begin
  if (Change <> pcRecording) and (FPlayer.ScreenChanges = FShown) then exit;
  FShown := FPlayer.ScreenChanges;
  Invalidate;
end;

procedure TLfsScreenView.ZoomToButtons;
const
  Around = 3; // units round them
var
  Button: TLfsButton;
  Area: TRect;
  i: Integer;
begin
  if (FPlayer = nil) or (FPlayer.Screen.Count = 0) then exit;
  Area := Rect(LfsUIScreenUnits, LfsUIScreenUnits, 0, 0);
  for i := 0 to FPlayer.Screen.Count - 1 do
    begin
      Button := TLfsButton(FPlayer.Screen[i]);
      Area.Left := Min(Area.Left, Button.Left);
      Area.Top := Min(Area.Top, Button.Top);
      Area.Right := Max(Area.Right, Button.Left + Button.Width);
      Area.Bottom := Max(Area.Bottom, Button.Top + Button.Height);
    end;
  InflateRect(Area, Around, Around);
  ZoomToUnits(Area);
end;

procedure TLfsScreenView.DblClick;
begin
  inherited;
  if CanZoomOut then ZoomToFit else ZoomToButtons;
end;

procedure TLfsScreenView.DrawContent(Canvas: TCanvas);
const
  Nothing: array[boolean] of string = ('No menu or HUD', 'Not on the server');
var
  Text: string;
begin
  if (FPlayer = nil) or (FPlayer.FileName = '') then exit;
  LfsDrawButtons(Canvas, Place, FPlayer.Screen);
  if FPlayer.Screen.Count > 0 then exit;
  Text := Nothing[(FPlayer.Watched <> '') and not FPlayer.IsWatchedHere];
  Canvas.Font := Font;
  Canvas.Font.Color := clWhite;
  Canvas.Brush.Style := bsClear;
  Canvas.TextOut((ClientWidth - Canvas.TextWidth(Text)) div 2, (ClientHeight - Canvas.TextHeight(Text)) div 2, Text);
end;

end.
