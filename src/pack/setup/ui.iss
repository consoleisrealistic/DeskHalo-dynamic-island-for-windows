// DeskHalo's own Setup window: one product page instead of the classic wizard. Everything is drawn with
// GDI+, so it is sharp at every display scale. The Inno engine underneath is unchanged, and silent installs
// (in-app updates, winget) never create any of this.

type
  TGdipInput = record
    Version, Callback, NoThread, NoCodecs: Longword;
  end;

  TKit = record
    C: TBitmapButton;
    X, Y, W, H: Integer;
    Kind: Integer;
    Text: String;
    Hot, On: Integer;
    Value: Boolean;
    Drawn: String;
  end;

function GdiplusStartup(var Token: Longword; var Input: TGdipInput; Output: Longword): Integer; external 'GdiplusStartup@gdiplus.dll stdcall';
procedure GdiplusShutdown(Token: Longword); external 'GdiplusShutdown@gdiplus.dll stdcall';
function GdipCreateFromHDC(DC: Longword; var G: Longword): Integer; external 'GdipCreateFromHDC@gdiplus.dll stdcall';
function GdipDeleteGraphics(G: Longword): Integer; external 'GdipDeleteGraphics@gdiplus.dll stdcall';
function GdipSetSmoothingMode(G: Longword; Mode: Integer): Integer; external 'GdipSetSmoothingMode@gdiplus.dll stdcall';
function GdipSetInterpolationMode(G: Longword; Mode: Integer): Integer; external 'GdipSetInterpolationMode@gdiplus.dll stdcall';
function GdipSetPixelOffsetMode(G: Longword; Mode: Integer): Integer; external 'GdipSetPixelOffsetMode@gdiplus.dll stdcall';
function GdipCreateSolidFill(Color: Longword; var Brush: Longword): Integer; external 'GdipCreateSolidFill@gdiplus.dll stdcall';
function GdipDeleteBrush(Brush: Longword): Integer; external 'GdipDeleteBrush@gdiplus.dll stdcall';
function GdipCreatePath(Mode: Integer; var Path: Longword): Integer; external 'GdipCreatePath@gdiplus.dll stdcall';
function GdipDeletePath(Path: Longword): Integer; external 'GdipDeletePath@gdiplus.dll stdcall';
function GdipAddPathArcI(Path: Longword; X, Y, W, H: Integer; Start, Sweep: Single): Integer; external 'GdipAddPathArcI@gdiplus.dll stdcall';
function GdipClosePathFigure(Path: Longword): Integer; external 'GdipClosePathFigure@gdiplus.dll stdcall';
function GdipFillPath(G, Brush, Path: Longword): Integer; external 'GdipFillPath@gdiplus.dll stdcall';
function GdipSetClipPath(G, Path: Longword; Mode: Integer): Integer; external 'GdipSetClipPath@gdiplus.dll stdcall';
function GdipFillRectangleI(G, Brush: Longword; X, Y, W, H: Integer): Integer; external 'GdipFillRectangleI@gdiplus.dll stdcall';
function GdipFillEllipseI(G, Brush: Longword; X, Y, W, H: Integer): Integer; external 'GdipFillEllipseI@gdiplus.dll stdcall';
function GdipCreatePen1(Color: Longword; Width: Single; PenUnit: Integer; var Pen: Longword): Integer; external 'GdipCreatePen1@gdiplus.dll stdcall';
function GdipDeletePen(Pen: Longword): Integer; external 'GdipDeletePen@gdiplus.dll stdcall';
function GdipDrawLineI(G, Pen: Longword; X1, Y1, X2, Y2: Integer): Integer; external 'GdipDrawLineI@gdiplus.dll stdcall';
function GdipLoadImageFromFile(Name: String; var Image: Longword): Integer; external 'GdipLoadImageFromFile@gdiplus.dll stdcall';
function GdipDisposeImage(Image: Longword): Integer; external 'GdipDisposeImage@gdiplus.dll stdcall';
function GdipDrawImageRectI(G, Image: Longword; X, Y, W, H: Integer): Integer; external 'GdipDrawImageRectI@gdiplus.dll stdcall';

function DrawText(DC: Longword; Text: String; Count: Integer; var R: TRect; Format: UINT): Integer; external 'DrawTextW@user32.dll stdcall';
function SetBkMode(DC: Longword; Mode: Integer): Integer; external 'SetBkMode@gdi32.dll stdcall';
function GetDC(Wnd: HWND): Longword; external 'GetDC@user32.dll stdcall';
function ReleaseDC(Wnd: HWND; DC: Longword): Integer; external 'ReleaseDC@user32.dll stdcall';
function GetDeviceCaps(DC: Longword; Index: Integer): Integer; external 'GetDeviceCaps@gdi32.dll stdcall';
function GetSystemMetrics(Index: Integer): Integer; external 'GetSystemMetrics@user32.dll stdcall';
function GetCursorPos(var P: TPoint): BOOL; external 'GetCursorPos@user32.dll stdcall';
function WindowFromPoint(X, Y: Integer): HWND; external 'WindowFromPoint@user32.dll stdcall';
function GetAsyncKeyState(Key: Integer): Smallint; external 'GetAsyncKeyState@user32.dll stdcall';
function GetUserDefaultUILanguage: Word; external 'GetUserDefaultUILanguage@kernel32.dll stdcall';
function LCIDToLocaleName(Locale: Longword; Name: String; Count: Integer; Flags: Longword): Integer; external 'LCIDToLocaleName@kernel32.dll stdcall';
function SetTimer(Wnd: HWND; ID, Elapse: Longword; Func: Longword): Longword; external 'SetTimer@user32.dll stdcall';
function KillTimer(Wnd: HWND; ID: Longword): BOOL; external 'KillTimer@user32.dll stdcall';
function DwmSetWindowAttribute(Wnd: HWND; Attr: Longword; var Value: Longword; Size: Longword): Integer; external 'DwmSetWindowAttribute@dwmapi.dll stdcall delayload';

const
  WinW = 860;
  WinH = 520;
  SideW = 272;
  KPrimary = 1;
  KPlain = 2;
  KLink = 3;
  KToggle = 4;
  KHero = 5;
  KBar = 6;
  BMain = 0;
  BCancel = 1;
  BBar = 2;
  BHero = 3;
  BStart = 4;
  BDesk = 5;
  BMove = 6;
  BTerms = 7;
  BPrivacy = 8;
  BBack = 9;
  KitLast = 9;
  Slides = 4;
  PReady = 0;
  PBusy = 1;
  PDone = 2;

var
  Ui, Dark, Upd, Reading: Boolean;
  Dpi, Phase, Slide, SlideOld, SlideAt, Beat, Shown, Target, Lang: Integer;
  Gdip, Icon: Longword;
  Pics: array[0..3] of Longword;
  Kits: array[0..9] of TKit;
  Timer: Longword;
  Tmp: TBitmap;
  Back: TBitmapImage;
  Side, Main: TPanel;
  Pickr: TNewComboBox;
  Terms: TNewMemo;
  Rows: TArrayOfString;
  Words: TArrayOfString;
  Dir: String;
  ColBg, ColCard, ColLine, ColText, ColDim, ColAccent, ColOnAccent, ColPlain: Longword;

function S(V: Integer): Integer;
begin
  Result := MulDiv(V, Dpi, 96);
end;

function Cut(const Line: String): TArrayOfString;
var
  Rest: String;
  P, N: Integer;
begin
  Rest := Line + '|';
  N := 0;
  P := Pos('|', Rest);
  while P > 0 do
  begin
    SetArrayLength(Result, N + 1);
    Result[N] := Copy(Rest, 1, P - 1);
    N := N + 1;
    Rest := Copy(Rest, P + 1, Length(Rest));
    P := Pos('|', Rest);
  end;
end;

function Tr(N: Integer): String;
begin
  Result := '';
  if N < GetArrayLength(Words) then
    Result := Words[N];
end;

function Win(C: Longword): TColor;
begin
  Result := ((C shr 16) and $FF) or (C and $FF00) or ((C and $FF) shl 16);
end;

function Mix(A, B: Longword; K: Integer): Longword;
var
  R, G, U: Integer;
begin
  R := (Integer((A shr 16) and $FF) * (100 - K) + Integer((B shr 16) and $FF) * K) div 100;
  G := (Integer((A shr 8) and $FF) * (100 - K) + Integer((B shr 8) and $FF) * K) div 100;
  U := (Integer(A and $FF) * (100 - K) + Integer(B and $FF) * K) div 100;
  Result := $FF000000 or (Longword(R) shl 16) or (Longword(G) shl 8) or Longword(U);
end;

function Pen(DC: Longword): Longword;
begin
  GdipCreateFromHDC(DC, Result);
  GdipSetSmoothingMode(Result, 4);
  GdipSetInterpolationMode(Result, 7);
  GdipSetPixelOffsetMode(Result, 2);
end;

function RoundPath(X, Y, W, H, R: Integer): Longword;
begin
  GdipCreatePath(0, Result);
  if R * 2 > H then
    R := H div 2;
  R := R * 2;
  if R < 1 then
    R := 1;
  GdipAddPathArcI(Result, X, Y, R, R, 180, 90);
  GdipAddPathArcI(Result, X + W - R, Y, R, R, 270, 90);
  GdipAddPathArcI(Result, X + W - R, Y + H - R, R, R, 0, 90);
  GdipAddPathArcI(Result, X, Y + H - R, R, R, 90, 90);
  GdipClosePathFigure(Result);
end;

procedure Fill(G: Longword; C: Longword; X, Y, W, H, R: Integer);
var
  B, P: Longword;
begin
  GdipCreateSolidFill(C, B);
  P := RoundPath(X, Y, W, H, R);
  GdipFillPath(G, B, P);
  GdipDeletePath(P);
  GdipDeleteBrush(B);
end;

procedure Card(G: Longword; X, Y, W, H, R: Integer);
begin
  Fill(G, ColLine, X, Y, W, H, R);
  Fill(G, ColCard, X + 1, Y + 1, W - 2, H - 2, R - 1);
end;

procedure Stroke(G: Longword; C: Longword; Width, X1, Y1, X2, Y2: Integer);
var
  P: Longword;
begin
  GdipCreatePen1(C, Width, 2, P);
  GdipDrawLineI(G, P, X1, Y1, X2, Y2);
  GdipDeletePen(P);
end;

// Format: 0 left, 1 centre, 2 right, +16 wrap
function Say(C: TCanvas; const Text: String; Color: Longword; Px: Integer; Bold: Boolean; X, Y, W, H, Format: Integer): Integer;
var
  R: TRect;
  F, Size: Integer;
begin
  Result := 0;
  if Text = '' then
    Exit;
  C.Font.Name := 'Segoe UI';
  if Bold then
  begin
    C.Font.Style := [];
    C.Font.Name := 'Segoe UI Semibold';
  end
  else
    C.Font.Style := [];
  C.Font.Color := Win(Color);
  F := Format and 3;
  if (Format and 16) <> 0 then
    F := F or $10
  else
    F := F or $20 or $4 or $8000;
  F := F or $800;
  if (Tr(0) = 'ar') or (Tr(0) = 'he') or (Tr(0) = 'fa') or (Tr(0) = 'ur') then
    F := F or $20000;
  // Long translations get a slightly smaller size instead of being cut off.
  Size := Px;
  while Size > (Px * 7) div 10 do
  begin
    C.Font.Height := -Size;
    R.Left := 0;
    R.Top := 0;
    R.Right := W;
    R.Bottom := H;
    if (Format and 16) <> 0 then
    begin
      DrawText(C.Handle, Text, -1, R, F or $400);
      if (R.Bottom - R.Top <= H) and (R.Right <= W) then
        Break;
    end
    else if C.TextWidth(Text) <= W then
      Break;
    Size := Size - 1;
  end;
  Result := C.TextWidth(Text);
  R.Left := X;
  R.Top := Y;
  R.Right := X + W;
  R.Bottom := Y + H;
  SetBkMode(C.Handle, 1);
  DrawText(C.Handle, Text, -1, R, F);
end;

procedure Paper(W, H: Integer; C: Longword);
var
  R: TRect;
begin
  Tmp.Width := W;
  Tmp.Height := H;
  Tmp.Canvas.Brush.Style := bsSolid;
  Tmp.Canvas.Brush.Color := Win(C);
  R.Left := 0;
  R.Top := 0;
  R.Right := W;
  R.Bottom := H;
  Tmp.Canvas.FillRect(R);
end;

function BusyText: String;
begin
  if Target < 1 then
    Result := Tr(7)
  else
    Result := Tr(6) + '  ' + IntToStr(Shown div 10) + '%';
end;

procedure PaintHero(W, H: Integer);
var
  G, P, B: Longword;
  D, K, I, X: Integer;
begin
  Paper(W, H, ColBg);
  G := Pen(Tmp.Canvas.Handle);
  P := RoundPath(0, 0, W, H, S(8));
  GdipSetClipPath(G, P, 0);
  D := Beat - SlideAt;
  if (D < 30) and (Slide <> SlideOld) then
  begin
    K := 1000 - ((30 - D) * (30 - D) * (30 - D) * 1000) div 27000;
    X := (W * K) div 1000;
    GdipDrawImageRectI(G, Pics[SlideOld], -X div 3, 0, W, H);
    GdipDrawImageRectI(G, Pics[Slide], W - X, 0, W, H);
  end
  else
    GdipDrawImageRectI(G, Pics[Slide], 0, 0, W, H);
  for I := 0 to Slides - 1 do
  begin
    if I = Slide then
      GdipCreateSolidFill($F0FFFFFF, B)
    else
      GdipCreateSolidFill($70FFFFFF, B);
    GdipFillEllipseI(G, B, W div 2 - S(26) + I * S(14), H - S(18), S(7), S(7));
    GdipDeleteBrush(B);
  end;
  GdipDeletePath(P);
  GdipDeleteGraphics(G);
end;

procedure Draw(N: Integer);
var
  G, C, T, Bg: Longword;
  W, H, X, K, Tw: Integer;
  Key: String;
  Off: Boolean;
begin
  Off := not Kits[N].C.Enabled;
  Key := Format('%d.%d.%d.%s.%d.%d', [Kits[N].Hot, Kits[N].On, Kits[N].W, Kits[N].Text, Ord(Off), Phase]);
  if Kits[N].Kind = KBar then
    Key := BusyText + IntToStr(Shown);
  if Kits[N].Kind = KHero then
  begin
    Key := IntToStr(Slide);
    if Beat - SlideAt < 31 then
      Key := Key + '.' + IntToStr(Beat - SlideAt);
  end;
  if Key = Kits[N].Drawn then
    Exit;
  Kits[N].Drawn := Key;
  W := S(Kits[N].W);
  H := S(Kits[N].H);
  if Kits[N].Kind = KHero then
    PaintHero(W, H)
  else
  begin
    Bg := ColCard;
    if (N >= BTerms) then
      Bg := ColBg;
    Paper(W, H, Bg);
    G := Pen(Tmp.Canvas.Handle);
    case Kits[N].Kind of
      KPrimary:
        begin
          C := Mix(ColAccent, Bg, (Kits[N].Hot * 14) div 100);
          T := ColOnAccent;
          if Off then
          begin
            C := ColPlain;
            T := ColDim;
          end;
          Fill(G, C, 0, 0, W, H, S(5));
          Say(Tmp.Canvas, Kits[N].Text, T, S(14), True, S(8), 0, W - S(16), H, 1);
        end;
      KPlain:
        begin
          Fill(G, ColLine, 0, 0, W, H, S(5));
          Fill(G, Mix(ColPlain, ColText, (Kits[N].Hot * 6) div 100), 1, 1, W - 2, H - 2, S(5) - 1);
          T := ColText;
          if Off then
            T := ColDim;
          Say(Tmp.Canvas, Kits[N].Text, T, S(13), False, S(8), 0, W - S(16), H, 1);
        end;
      KLink:
        begin
          X := 0;
          if N = BPrivacy then
            X := 2;
          Tw := Say(Tmp.Canvas, Kits[N].Text, ColAccent, S(12), False, 0, 0, W, H, X);
          if Tw > W then
            Tw := W;
          if X = 2 then
            X := W - Tw;
          if Kits[N].Hot > 0 then
            Fill(G, Mix(Bg, ColAccent, Kits[N].Hot mod 101), X, H div 2 + S(8), Tw, 1, 0);
        end;
      KToggle:
        begin
          K := Kits[N].On;
          C := Mix(ColDim, ColAccent, K);
          Fill(G, C, 0, 0, W, H, H div 2);
          Fill(G, Mix(Bg, C, K), S(1), S(1), W - S(2), H - S(2), H div 2 - S(1));
          X := S(4) + ((W - S(20)) * K) div 100;
          Fill(G, Mix(ColDim, ColOnAccent, K), X, S(4), S(12), H - S(8), (H - S(8)) div 2);
        end;
      KBar:
        begin
          Say(Tmp.Canvas, BusyText, ColText, S(13), True, 0, 0, W, S(20), 1);
          Fill(G, Mix(ColCard, ColText, 14), 0, H - S(5), W, S(4), S(2));
          X := (W * Shown) div 1000;
          if Target < 1 then
          begin
            // Nothing to measure yet: a short bar sweeps across.
            K := (Beat mod 90) * 100 div 90;
            X := (W * K) div 80 - W div 4;
            Tw := W div 4;
            if X < 0 then
            begin
              Tw := Tw + X;
              X := 0;
            end;
            if X + Tw > W then
              Tw := W - X;
            if Tw > S(4) then
              Fill(G, ColAccent, X, H - S(5), Tw, S(4), S(2));
            Kits[N].Drawn := '';
          end
          else if X > S(4) then
            Fill(G, ColAccent, 0, H - S(5), X, S(4), S(2));
        end;
    end;
    GdipDeleteGraphics(G);
  end;
  Kits[N].C.Bitmap := Tmp;
  Kits[N].C.Update;
end;

procedure Scene;
var
  G: Longword;
  X, W, Y, I: Integer;
  Cv: TCanvas;
  R: TRect;
begin
  Paper(S(WinW), S(WinH), ColBg);
  Cv := Tmp.Canvas;
  G := Pen(Cv.Handle);
  Card(G, S(24), S(8), S(SideW), S(WinH - 32), S(8));
  X := S(24 + SideW + 24);
  W := S(WinW - 24 - SideW - 24 - 24);
  if not Reading then
  begin
    Card(G, X, S(304), W, S(162), S(8));
    Say(Cv, Tr(9), ColText, S(14), False, X, S(254), W, S(42), 16);
  end;
  GdipDeleteGraphics(G);
  Back.Bitmap := Tmp;

  Paper(S(SideW - 16), S(WinH - 48), ColCard);
  Cv := Tmp.Canvas;
  G := Pen(Cv.Handle);
  W := S(SideW - 16);
  GdipDrawImageRectI(G, Icon, (W - S(112)) div 2, S(34), S(112), S(112));
  Say(Cv, '{#AppName}', ColText, S(26), True, S(12), S(158), W - S(24), S(36), 1);
  Say(Cv, '{#AppPub}', ColAccent, S(13), False, S(12), S(194), W - S(24), S(20), 1);
  Say(Cv, Tr(17) + '  ·  ' + Tr(18), ColDim, S(12), False, S(12), S(216), W - S(24), S(18), 1);
  if Phase = PDone then
  begin
    I := (W - S(20)) div 2;
    Fill(G, $FF0F7B0F, I, S(348), S(20), S(20), S(10));
    Stroke(G, $FFFFFFFF, S(2), I + S(6), S(358), I + S(9), S(361));
    Stroke(G, $FFFFFFFF, S(2), I + S(9), S(361), I + S(14), S(355));
    Say(Cv, Tr(8), ColText, S(13), True, S(12), S(372), W - S(24), S(20), 1);
  end;
  Y := S(WinH - 48 - 52);
  Fill(G, ColLine, S(12), Y - S(12), W - S(24), 1, 0);
  Say(Cv, Tr(15), ColDim, S(12), False, S(12), Y, W div 2 - S(12), S(18), 0);
  Say(Cv, '{#AppVer}', ColText, S(12), False, W div 2, Y, W div 2 - S(12), S(18), 2);
  Say(Cv, Tr(16), ColDim, S(12), False, S(12), Y + S(22), W div 2 - S(12), S(18), 0);
  Say(Cv, '{#AppSize}', ColText, S(12), False, W div 2, Y + S(22), W div 2 - S(12), S(18), 2);
  GdipDeleteGraphics(G);
  TBitmapImage(Side.Controls[0]).Bitmap := Tmp;

  W := S(WinW - 24 - SideW - 24 - 24 - 32);
  Paper(W, S(160), ColCard);
  Cv := Tmp.Canvas;
  G := Pen(Cv.Handle);
  for I := 1 to 3 do
    Fill(G, ColLine, 0, S(I * 40), W, 1, 0);
  GdipDeleteGraphics(G);
  Say(Cv, Tr(24), ColText, S(13), False, 0, 0, W - S(230), S(40), 0);
  Say(Cv, Tr(10), ColText, S(13), False, 0, S(40), W - S(60), S(40), 0);
  Say(Cv, Tr(11), ColText, S(13), False, 0, S(80), W - S(60), S(40), 0);
  Say(Cv, Tr(12), ColText, S(13), False, 0, S(120), S(130), S(40), 0);
  R.Left := S(140);
  R.Top := S(120);
  R.Right := W - S(116);
  R.Bottom := S(160);
  Cv.Font.Height := -S(12);
  Cv.Font.Name := 'Segoe UI';
  Cv.Font.Color := Win(ColDim);
  SetBkMode(Cv.Handle, 1);
  DrawText(Cv.Handle, Dir, -1, R, $4 or $20 or $2 or $4000 or $800);
  TBitmapImage(Main.Controls[0]).Bitmap := Tmp;
end;

function TagImage(P: TWinControl): TBitmapImage;
begin
  Result := TBitmapImage.Create(WizardForm);
  Result.Parent := P;
  Result.SetBounds(0, 0, P.Width, P.Height);
end;

procedure Mount(N, Kind: Integer; P: TWinControl; X, Y, W, H: Integer; Click: TNotifyEvent);
begin
  Kits[N].Kind := Kind;
  Kits[N].X := X;
  Kits[N].Y := Y;
  Kits[N].W := W;
  Kits[N].H := H;
  Kits[N].Drawn := '-';
  Kits[N].C := TBitmapButton.Create(WizardForm);
  Kits[N].C.Parent := P;
  // The control keeps a 2 px focus frame around its picture.
  Kits[N].C.SetBounds(S(X) - 2, S(Y) - 2, S(W) + 4, S(H) + 4);
  Kits[N].C.TabStop := (Kind <> KHero) and (Kind <> KBar);
  if (Kind <> KHero) and (Kind <> KBar) then
  begin
    Kits[N].C.Cursor := crHand;
    Kits[N].C.OnClick := Click;
  end;
end;

procedure Title(N: Integer; const Text: String);
begin
  Kits[N].Text := Text;
  if Kits[N].C.Caption <> Text then
    Kits[N].C.Caption := Text;
end;

procedure Reveal(N: Integer; Yes: Boolean);
begin
  if Kits[N].C.Visible <> Yes then
    Kits[N].C.Visible := Yes;
end;

procedure Relabel;
var
  I: Integer;
begin
  if Phase = PDone then
    Title(BMain, Tr(4))
  else if Upd then
    Title(BMain, Tr(3))
  else
    Title(BMain, Tr(2));
  if Phase = PDone then
    Title(BCancel, Tr(26))
  else
    Title(BCancel, Tr(5));
  Title(BStart, Tr(10));
  Title(BDesk, Tr(11));
  Title(BMove, Tr(13));
  Title(BTerms, Tr(14));
  Title(BPrivacy, Tr(20));
  Title(BBack, Tr(21));
  Reveal(BMain, Phase <> PBusy);
  Reveal(BCancel, Phase <> PReady);
  Reveal(BBar, Phase = PBusy);
  Reveal(BHero, not Reading);
  Reveal(BTerms, (Phase = PReady) and not Reading);
  Reveal(BPrivacy, not Reading);
  Reveal(BBack, Reading);
  Main.Visible := not Reading;
  Terms.Visible := Reading;
  Kits[BStart].C.Enabled := Phase = PReady;
  Kits[BDesk].C.Enabled := Phase = PReady;
  Kits[BMove].C.Enabled := (Phase = PReady) and not Upd;
  Pickr.Enabled := Phase = PReady;
  Scene;
  for I := 0 to KitLast do
    Draw(I);
end;

procedure Tick(Wnd: HWND; Msg, Id, Time: Longword);
var
  P: TPoint;
  Over: HWND;
  I, Want: Integer;
begin
  Beat := Beat + 1;
  GetCursorPos(P);
  Over := WindowFromPoint(P.X, P.Y);
  for I := 0 to KitLast do
    if Kits[I].C.Visible then
    begin
      Want := 0;
      if Kits[I].C.Enabled and (Over = Kits[I].C.Handle) then
      begin
        Want := 100;
        if GetAsyncKeyState(1) < 0 then
          Want := 200;
      end;
      if Kits[I].Hot < Want then
        Kits[I].Hot := Kits[I].Hot + 20
      else if Kits[I].Hot > Want then
        Kits[I].Hot := Kits[I].Hot - 20;
      Want := 0;
      if Kits[I].Value then
        Want := 100;
      if Kits[I].On <> Want then
      begin
        Kits[I].On := Kits[I].On + (Want - Kits[I].On) div 4;
        if Abs(Want - Kits[I].On) < 5 then
          Kits[I].On := Want;
      end;
    end;
  if Shown < Target then
    Shown := Shown + (Target - Shown + 7) div 8;
  if not Reading and (Beat - SlideAt > 260) then
  begin
    SlideOld := Slide;
    Slide := (Slide + 1) mod Slides;
    SlideAt := Beat;
  end;
  for I := 0 to KitLast do
    if Kits[I].C.Visible then
      Draw(I);
end;

procedure Flip(Sender: TObject);
var
  I: Integer;
begin
  for I := BStart to BDesk do
    if Sender = Kits[I].C then
      Kits[I].Value := not Kits[I].Value;
end;

procedure Move(Sender: TObject);
var
  D: String;
begin
  D := Dir;
  if BrowseForFolder(Tr(12), D, True) then
  begin
    if CompareText(ExtractFileName(RemoveBackslashUnlessRoot(D)), 'Island') <> 0 then
      D := AddBackslash(D) + 'Island';
    Dir := D;
    Scene;
  end;
end;

procedure Read(Sender: TObject);
begin
  Reading := Sender = Kits[BTerms].C;
  Relabel;
end;

procedure Privacy(Sender: TObject);
var
  Code: Integer;
begin
  ShellExecAsOriginalUser('open', 'https://deskhalo.online/privacy', '', '', SW_SHOWNORMAL, ewNoWait, Code);
end;

procedure Stop(Sender: TObject);
begin
  if Phase = PDone then
  begin
    // Close without opening the app.
    if WizardForm.RunList.Items.Count > 0 then
      WizardForm.RunList.Checked[0] := False;
    WizardForm.NextButton.OnClick(WizardForm.NextButton);
    Exit;
  end;
  WizardForm.CancelButton.OnClick(WizardForm.CancelButton);
end;

procedure Go(Sender: TObject);
var
  Picks: String;
begin
  if Phase = PReady then
  begin
    WizardForm.DirEdit.Text := Dir;
    Picks := '';
    if Kits[BStart].Value then
      Picks := 'startup';
    if Kits[BDesk].Value then
      Picks := Picks + ',desktopicon';
    WizardSelectTasks('!startup,!desktopicon');
    if Picks <> '' then
      WizardSelectTasks(Picks);
    Phase := PBusy;
    Reading := False;
    Relabel;
    // Show the progress view before the engine starts working on this same thread.
    WizardForm.Update;
    Side.Update;
    Kits[BBar].C.Update;
    Kits[BCancel].C.Update;
  end;
  WizardForm.NextButton.OnClick(WizardForm.NextButton);
  if Phase <> PBusy then
    Exit;
  // Files still in use by something else: let Setup close it, like the classic page's first choice.
  if (WizardForm.CurPageID = wpPreparing) and WizardForm.PreparingYesRadio.Visible then
  begin
    WizardForm.PreparingYesRadio.Checked := True;
    WizardForm.NextButton.OnClick(WizardForm.NextButton);
  end;
  if (WizardForm.CurPageID = wpPreparing) or (WizardForm.CurPageID = wpWelcome) then
  begin
    if WizardForm.CurPageID = wpPreparing then
    begin
      MsgBox(Tr(23), mbError, MB_OK);
      WizardForm.BackButton.OnClick(WizardForm.BackButton);
    end;
    Phase := PReady;
    Relabel;
  end;
end;

procedure Speak(Sender: TObject);
begin
  if Pickr.ItemIndex < 0 then
    Exit;
  Lang := Pickr.ItemIndex;
  Words := Cut(Rows[Lang]);
  Relabel;
end;

function Guess: Integer;
var
  Name, Want: String;
  I, N, P: Integer;
begin
  Name := StringOfChar(#0, 85);
  N := LCIDToLocaleName(GetUserDefaultUILanguage, Name, 85, 0);
  Want := Lowercase(Copy(Name, 1, N - 1));
  if (Pos('zh-hk', Want) = 1) or (Pos('zh-mo', Want) = 1) or (Pos('zh-hant', Want) = 1) then
    Want := 'zh-tw';
  if Pos('no', Want) = 1 then
    Want := 'nb';
  Want := Lowercase(ExpandConstant('{param:UILANG|' + Want + '}'));
  Result := 0;
  for P := 0 to 1 do
  begin
    for I := 0 to GetArrayLength(Rows) - 1 do
      if (Copy(Lowercase(Rows[I]), 1, Length(Want) + 1) = Want + '|') or
         ((P = 1) and (Copy(Lowercase(Rows[I]), 1, Length(Want) + 1) = Want + '-')) then
      begin
        Result := I;
        Exit;
      end;
    N := Pos('-', Want);
    if N > 0 then
      Want := Copy(Want, 1, N - 1);
  end;
end;

procedure Theme;
var
  V: Longword;
begin
  if Dark then
  begin
    ColBg := $FF202020;
    ColCard := $FF2B2B2B;
    ColLine := $FF3A3A3A;
    ColText := $FFFFFFFF;
    ColDim := $FFA6A6A6;
    ColAccent := $FF4CC2FF;
    ColOnAccent := $FF000000;
    ColPlain := $FF373737;
  end
  else
  begin
    ColBg := $FFF3F3F3;
    ColCard := $FFFCFCFC;
    ColLine := $FFE1E1E1;
    ColText := $FF1B1B1B;
    ColDim := $FF6A6A6A;
    ColAccent := $FF0067C0;
    ColOnAccent := $FFFFFFFF;
    ColPlain := $FFF6F6F6;
  end;
  try
    V := Ord(Dark);
    DwmSetWindowAttribute(WizardForm.Handle, 20, V, 4);
    V := Longword(Win(ColBg));
    DwmSetWindowAttribute(WizardForm.Handle, 35, V, 4);
  except
    Log('The window frame could not be coloured');
  end;
end;

procedure Strip;
begin
  // The classic wizard keeps running underneath, so its buttons stay alive but out of sight.
  WizardForm.OuterNotebook.Visible := False;
  WizardForm.MainPanel.Visible := False;
  WizardForm.Bevel.Visible := False;
  WizardForm.BeveledLabel.Visible := False;
  WizardForm.NextButton.Left := -S(4000);
  WizardForm.BackButton.Left := -S(4000);
  WizardForm.CancelButton.Left := -S(4000);
  WizardForm.NextButton.TabStop := False;
  WizardForm.BackButton.TabStop := False;
  WizardForm.CancelButton.TabStop := False;
end;

procedure OpenUi;
var
  In0: TGdipInput;
  DC: Longword;
  I: Integer;
  F: AnsiString;
begin
  Ui := False;
  if WizardSilent then
    Exit;
  In0.Version := 1;
  if GdiplusStartup(Gdip, In0, 0) <> 0 then
    Exit;
  DC := GetDC(0);
  Dpi := GetDeviceCaps(DC, 88);
  ReleaseDC(0, DC);
  if Dpi < 96 then
    Dpi := 96;
  // Small screens at a high scale: shrink to fit instead of running off the edge.
  while (S(WinW) > GetSystemMetrics(16)) or (S(WinH + 40) > GetSystemMetrics(17)) do
    Dpi := Dpi - 4;
  Dark := IsDarkInstallMode;
  ExtractTemporaryFile('icon.png');
  GdipLoadImageFromFile(ExpandConstant('{tmp}\icon.png'), Icon);
  for I := 0 to Slides - 1 do
  begin
    ExtractTemporaryFile(Format('s%d.jpg', [I + 1]));
    GdipLoadImageFromFile(ExpandConstant('{tmp}\') + Format('s%d.jpg', [I + 1]), Pics[I]);
  end;
  ExtractTemporaryFile('lang.txt');
  LoadStringsFromFile(ExpandConstant('{tmp}\lang.txt'), Rows);
  Tmp := TBitmap.Create;
  Dir := WizardDirValue;
  Upd := WizardForm.PrevAppDir <> '';
  Theme;

  WizardForm.Caption := '{#AppName}';
  WizardForm.Color := Win(ColBg);
  WizardForm.ClientWidth := S(WinW);
  WizardForm.ClientHeight := S(WinH);
  WizardForm.Left := (GetSystemMetrics(0) - WizardForm.Width) div 2;
  WizardForm.Top := (GetSystemMetrics(17) - WizardForm.Height) div 2;
  Strip;

  Back := TBitmapImage.Create(WizardForm);
  Back.Parent := WizardForm;
  Back.SetBounds(0, 0, S(WinW), S(WinH));
  Side := TPanel.Create(WizardForm);
  Side.Parent := WizardForm;
  Side.StyleElements := [];
  Side.BevelOuter := bvNone;
  Side.ParentBackground := False;
  Side.Color := Win(ColCard);
  Side.SetBounds(S(32), S(16), S(SideW - 16), S(WinH - 48));
  TagImage(Side);
  Main := TPanel.Create(WizardForm);
  Main.Parent := WizardForm;
  Main.StyleElements := [];
  Main.BevelOuter := bvNone;
  Main.ParentBackground := False;
  Main.Color := Win(ColCard);
  Main.SetBounds(S(24 + SideW + 24 + 16), S(305), S(WinW - 24 - SideW - 24 - 24 - 32), S(160));
  TagImage(Main);

  Mount(BMain, KPrimary, Side, 24, 252, SideW - 64, 38, @Go);
  Mount(BBar, KBar, Side, 24, 248, SideW - 64, 34, nil);
  Mount(BCancel, KPlain, Side, 24, 298, SideW - 64, 34, @Stop);
  Mount(BHero, KHero, WizardForm, 24 + SideW + 24, 8, WinW - 24 - SideW - 48, 236, nil);
  Mount(BStart, KToggle, Main, WinW - 24 - SideW - 80 - 40, 50, 40, 20, @Flip);
  Mount(BDesk, KToggle, Main, WinW - 24 - SideW - 80 - 40, 90, 40, 20, @Flip);
  Mount(BMove, KPlain, Main, WinW - 24 - SideW - 80 - 100, 125, 100, 30, @Move);
  Mount(BTerms, KLink, WizardForm, 24 + SideW + 24, 472, 356, 24, @Read);
  Mount(BPrivacy, KLink, WizardForm, WinW - 24 - 140, 472, 140, 24, @Privacy);
  Mount(BBack, KPlain, WizardForm, 24 + SideW + 24, 462, 120, 34, @Read);
  // New installs start with Windows, updates keep whatever is set now.
  Kits[BStart].Value := not Upd or RegValueExists(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', '{#RunName}');
  Kits[BDesk].Value := Upd and FileExists(ExpandConstant('{autodesktop}\{#AppName}.lnk'));
  Kits[BStart].On := Ord(Kits[BStart].Value) * 100;
  Kits[BDesk].On := Ord(Kits[BDesk].Value) * 100;

  Pickr := TNewComboBox.Create(WizardForm);
  Pickr.Parent := Main;
  Pickr.Style := csDropDownList;
  Pickr.Font.Name := 'Segoe UI';
  Pickr.Font.Height := -S(13);
  Pickr.SetBounds(S(WinW - 24 - SideW - 80 - 210), S(7), S(210), S(26));
  Pickr.DropDownCount := 12;
  for I := 0 to GetArrayLength(Rows) - 1 do
  begin
    Words := Cut(Rows[I]);
    Pickr.Items.Add(Words[1]);
  end;
  Pickr.ItemIndex := Guess;
  Pickr.OnChange := @Speak;

  Terms := TNewMemo.Create(WizardForm);
  Terms.Parent := WizardForm;
  Terms.SetBounds(S(24 + SideW + 24), S(8), S(WinW - 24 - SideW - 48), S(440));
  Terms.ReadOnly := True;
  Terms.ScrollBars := ssVertical;
  Terms.WordWrap := True;
  Terms.Visible := False;
  Terms.Font.Name := 'Segoe UI';
  Terms.Font.Height := -S(12);
  ExtractTemporaryFile('EULA.txt');
  LoadStringFromFile(ExpandConstant('{tmp}\EULA.txt'), F);
  Terms.Text := UTF8Decode(F);

  Ui := True;
  Speak(nil);
  Timer := SetTimer(0, 0, 15, CreateCallback(@Tick));
end;

procedure CloseUi;
var
  I: Integer;
begin
  if not Ui then
    Exit;
  KillTimer(0, Timer);
  for I := 0 to Slides - 1 do
    GdipDisposeImage(Pics[I]);
  GdipDisposeImage(Icon);
  GdiplusShutdown(Gdip);
  Tmp.Free;
  Ui := False;
end;
