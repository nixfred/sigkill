#include "Grid.h"
#include "Camera/CameraComponent.h"
#include "Engine/Canvas.h"
#include "Engine/Engine.h"
#include "Engine/Font.h"
#include "GameFramework/PlayerController.h"
#include "GameFramework/GameUserSettings.h"
#include "Misc/ConfigCacheIni.h"
#include "RHIGlobals.h"
#include "DynamicRHI.h"
#include "RHIStats.h"

namespace
{
FString Txt(const sk::Str& S)
{
    return FString(UTF8_TO_TCHAR(S.c_str()));
}
const FLinearColor White(.86f, .96f, 1), Teal(.16f, 1, .78f), Amber(1, .55f, .12f), Red(1, .08f, .04f),
    Ink(.002f, .008f, .015f, .91f);
}
void AGridHUD::DrawHUD()
{
    Super::DrawHUD();
    if (!Canvas || !PlayerOwner)
        return;
    auto* Pawn = Cast<AGridRunner>(PlayerOwner->GetPawn());
    if (!Pawn || Pawn->HideGalleryHud)
        return;
    const auto& S = Pawn->Run;
    const auto& M = S.mission();
    const float W = Canvas->SizeX, H = Canvas->SizeY;
    if (W < 1 || H < 1)
        return;
    const float U = FMath::Min(W / 1600, H / 900);
    float OffsetX = 0, OffsetY = 0;
    auto Rect = [&](float X, float Y, float Width, float Height, FLinearColor C = Ink)
    { DrawRect(C, (X + OffsetX) * U, (Y + OffsetY) * U, Width * U, Height * U); };
    auto Label =
        [&](const FString& Text, float X, float Y, FLinearColor Color = White, float Size = 1, bool Center = false)
    {
        UFont* Font = GEngine->GetMediumFont();
        float TW, TH;
        GetTextSize(TEXT("Mg"), TW, TH, Font, 1);
        float Scale = U * Size * 21 / FMath::Max(TH, 1.f);
        GetTextSize(Text, TW, TH, Font, Scale);
        float Left = (X + OffsetX) * U - (Center ? TW * .5f : 0.f);
        Y += OffsetY;
        DrawText(Text, FLinearColor::Black, Left + U, (Y + 1) * U, Font, Scale);
        DrawText(Text, Color, Left, Y * U, Font, Scale);
    };
    auto TextBlock = [&](const FString& Value, float X, float Y, int Wrap, FLinearColor C)
    {
        TArray<FString> Rows;
        Value.ParseIntoArrayLines(Rows, false);
        for (FString Row : Rows)
        {
            while (Row.Len() > Wrap)
            {
                int32 Cut = Row.Left(Wrap).Find(TEXT(" "), ESearchCase::CaseSensitive, ESearchDir::FromEnd);
                if (Cut <= 0)
                    Cut = Wrap;
                Label(Row.Left(Cut), X, Y, C);
                Y += 24;
                Row = Row.Mid(Cut).TrimStart();
            }
            Label(Row, X, Y, C);
            Y += 24;
        }
    };
    auto Blank = [&]() { DrawRect(FLinearColor::Black, 0, 0, W, H); };
    const float CX = W / (2 * U), CY = H / (2 * U);
    if (Pawn->InMenu)
    {
        OffsetX = CX - 800;
        OffsetY = CY - 450;
        DrawRect(Ink, 0, 0, W, H);
        Label(TEXT("SIGKILL"), 90, 60, Teal, 3.4f);
        Label(TEXT("user@workstation   /   select session"), 96, 155);
        for (int j = 0; j < 8; j++)
        {
            const bool Chosen = j == Pawn->Selected;
            bool Locked = j != 7 && j > Pawn->Unlocked;
            if (Chosen)
                Rect(90, 225 + j * 58, 625, 51, FLinearColor(.01f, .16f, .15f));
            Label((Chosen ? FString(TEXT(">  ")) : FString(TEXT("    "))) +
                      (j == 7 ? FString(TEXT("free arena"))
                              : FString::Printf(TEXT("0%d    %s"), j + 1, *Txt(sk::story()[j].title))),
                  110, 235 + j * 58,
                  Locked   ? FLinearColor::Gray
                  : Chosen ? Teal
                           : White,
                  1.25f);
            if (Locked)
                Label(TEXT("locked"), 600, 241 + j * 58, Amber, .8f);
        }
        Label(TEXT("INPUT   /   LOCAL"), 825, 232, Teal, 1.3f);
        TextBlock(TEXT("WASD   move       Mouse   look\nLMB   fire       RMB   aim       E   reload\n1 to 9   "
                       "arsenal       Shift + 1 to 4   bank 2\nWheel   cycle       Q   last weapon\nSpace   jump  "
                       "     C   slide       X   crouch\nV   scan       F   SIGSTOP       Z   sudo\nY   select "
                       "breaker       U   activate\nR   restart       Tab   processes       I   Audit Trail"),
                  825, 300, 60, White);
        if (auto* Settings = UGameUserSettings::GetGameUserSettings())
        {
            const TCHAR* Presets[] = {TEXT("Custom"), TEXT("Low"), TEXT("Medium"), TEXT("High"), TEXT("Epic")};
            const int Quality = Pawn->Preview.active() ? Pawn->Preview.target : Settings->GetOverallScalabilityLevel();
            const int Index = FMath::Clamp(Quality + 1, 0, 4);
            Label(TEXT("GRAPHICS   /   LEFT + RIGHT"), 825, 565, Teal);
            Label(FString::Printf(TEXT("<   %s   >"), Presets[Index]), 825, 608,
                  Pawn->Preview.active() ? Amber : White, 1.4f);
            Label(GRHIAdapterName.Left(42), 1050, 614, White, .85f);
        }
        FRHIMemoryStats Memory;
        RHIGetMemoryStats(Memory);
        if (Memory.BudgetLocal)
        {
            const float Used = FMath::Min(1.f, float(Memory.UsedLocal) / float(Memory.BudgetLocal));
            const auto Tint = Used >= .9f ? Amber : Teal;
            Label(FString::Printf(TEXT("VRAM    %llu / %llu MiB"), Memory.UsedLocal >> 20, Memory.BudgetLocal >> 20),
                  95, 710, Tint);
            Rect(95, 745, 615, 5, FLinearColor(.04f, .1f, .13f));
            Rect(95, 745, 615 * Used, 5, Tint);
        }
        if (Pawn->Preview.active())
        {
            const int Seconds = Pawn->Preview.secondsLeft(FPlatformTime::Seconds());
            Rect(90, 781, 1150, 55, FLinearColor(.07f, .04f, .012f));
            Label(FString::Printf(TEXT("PREVIEW   /   Reverting in %ds       Enter   keep       Esc   undo"), Seconds),
                  110, 796, Amber, 1.1f);
        }
        else
            Label(TEXT("Up / Down    select        Enter    launch        Esc    resume        O    opener        Q   "
                       " quit"),
                  95, 795, Teal);
        Label(TEXT("MOUSE SENSITIVITY"), 825, 672, Teal);
        Label(FString::Printf(TEXT("%d%%"), Pawn->Look.mousePercent), 1100, 672, White, 1.1f);
        Label(TEXT("- / +   or mouse wheel"), 1210, 672);
        Label(TEXT("INVERT Y"), 825, 719, Teal);
        Label(Pawn->Look.invertY ? TEXT("ON") : TEXT("OFF"), 1100, 719, White, 1.1f);
        Label(TEXT("Y   or top face button"), 1210, 719);
        FString Version;
        GConfig->GetString(TEXT("/Script/EngineSettings.GeneralProjectSettings"), TEXT("ProjectVersion"), Version,
                           GGameIni);
        Label(Version + TEXT("   /   LINUX"), 1300, 795, White, .85f);
        return;
    }
    if (Pawn->Roll >= 0)
    {
        Blank();
        Label(TEXT("top    /    exit 0"), 120, 52, Teal, 2);
        Label(TEXT("PID       USER                 CPU        COMMAND"), 120, 131, Amber);
        for (int j = 0; j < int(sk::credits().size()) && j < Pawn->Roll * 2.6f; j++)
            Label(Txt(sk::credits()[j]), 120, 172 + j * 29, j == 19 ? Red : White);
        if (Pawn->Roll >= 8)
            Label(TEXT(">_    kill -9 top       [Enter]"), 120, 803, Teal, 1.35f);
        return;
    }
    if (Pawn->Intro > 0)
    {
        float T = Pawn->Intro;
        auto Type = [&](const FString& Words, float Begin, float End)
        {
            float Fraction = FMath::Clamp((T - Begin) / (End - Begin), 0.f, 1.f);
            return Words.Left(FMath::FloorToInt(Words.Len() * Fraction));
        };
        if (T < 3.1f)
        {
            if ((T > 1.6f && T < 1.65f) || (T > 2.3f && T < 2.35f))
                Blank();
            else if (T > .5f)
                for (int j = 0; j < 26; j++)
                {
                    float Phase = T * 24 + j * 89;
                    float Y = CY * (1.f + FMath::Sin(Phase));
                    Rect(0, Y, 2 * CX, 2 + T * (j % 9), j % 5 ? Ink : Red * .25f);
                }
        }
        else if (T < 6.6f)
            Blank();
        else if (T < 48.f)
        {
            if (T < 40.8f)
                Blank();
            float Shrink = FMath::Clamp((T - 40.8f) / 7.2f, 0.f, 1.f);
            float K = 1.f - .93f * Shrink * Shrink;
            float X = CX - 705 * K, Y = CY - 365 * K;
            Rect(X, Y, 1410 * K, 730 * K, Teal);
            Rect(X + 2, Y + 2, 1410 * K - 4, 730 * K - 4, Ink);
            FString Prompt = TEXT("user@workstation:~$  ");
            auto Row = [&](int Index, FString Text, FLinearColor Color)
            {
                if (FMath::Abs(T - 35.42f) < .04f && Index > 7)
                    Text = Text.Mid(3);
                Label(Text, X + 28 * K, Y + (38 + 42 * Index) * K, Color, 1.25f * K);
            };
            FString Typed = Type(Prompt, 8.6f, 13.4f) + Type(TEXT("thanks for running me."), 15.2f, 17.6f);
            if (T < 15.2f && int(T / .53f) % 2 == 0)
                Typed += TEXT("_");
            if (T < 36.f)
            {
                Row(0, Typed, Teal);
                Row(1,
                    Type(TEXT("you never read the install script,"), 18.4f, 21.55f) +
                        Type(TEXT(" did you?"), 22.3f, 23.2f),
                    White);
                const TCHAR* Folders[] = {
                    TEXT(".config/      .local/      .cache/      Documents/      Downloads/"),
                    TEXT("Music/      Pictures/      Videos/      dotfiles/      notes/      code/"),
                    TEXT("code/homelab/      code/rust-playground/      code/half-finished-game/"),
                    TEXT("code/website-redesign/      code/website-redesign/node_modules/"),
                    TEXT("screenshots/      wallpapers/      recipes/      taxes-2024/      resume-final-v3/"),
                    TEXT("old-laptop-backup/      keyboard-firmware/      dnd-campaign/"),
                    TEXT("photos-unsorted/      games/      backups/      scratch/")};
                for (int j = 0; j < 7; j++)
                    if (T >= 23.8f + j * .3f)
                        Row(j + 3, Folders[j], Teal);
                if (T >= 26.2f)
                    Row(10, FString::Printf(TEXT("up 3 days, 7:42:%02d"), 15 + int(T - 26.2f)), Amber);
                Row(12, Type(TEXT("I've been in here since you booted."), 27.4f, 30.4f), White);
                Row(13,
                    Type(TEXT("you were still up at 03:12 last night."), 31.2f, 33.2f) +
                        Type(TEXT(" so was I."), 34.f, 34.6f),
                    White);
                if (T >= 34.8f)
                    Row(14, TEXT("_"), Teal);
            }
            else
                Row(0,
                    Prompt + Type(TEXT("you're in now."), 39.f, 40.2f) +
                        (int(T / .53f) % 2 ? TEXT("") : TEXT("_")),
                    Teal);
        }
        else if (T >= 50.f && T < 70.f)
        {
            Label(T < 56   ? TEXT("~ / code")
                  : T < 62 ? TEXT("~ / code / website-redesign")
                           : TEXT("~ / code / website-redesign / node_modules"),
                  CX, CY + 160, Teal, 1.4f, true);
            if (T > 62)
                Label(TEXT("node    99.9%"), CX, CY + 204, Red, 1, true);
        }
        else if (T >= 70 && T < 94.4f)
        {
            Rect(1160, 50, 370, 76);
            Label(TEXT("your AI"), 1182, 61, Teal);
            Label(T < 77 ? TEXT("linking...") : TEXT("scripted"), 1182, 91, White, .9f);
            for (int j = 0; j < 5; j++)
                if (T > 70.6f + j * 1.28f)
                    Rect(1375 + j * 25, 103 - j * 8, 16, 9 + j * 8, Teal);
            if (T < 86.6f)
                Label(T < 81.4f ? Type(TEXT("Linking your agent..."), 70.2f, 71.6f)
                                : Type(TEXT("I've been stuck in here with them."), 81.4f, 83.7f) +
                                      Type(TEXT(" They look like you."), 84.5f, 85.8f),
                      CX, CY + 215, Teal, 1.3f, true);
            if (T > 88)
                Label(TEXT("user"), CX, CY - 182, Red, 1.1f, true);
        }
        else if (T >= 94.4f && !Pawn->HasShot)
        {
            if (T >= 101.8f)
                Label(Type(TEXT("you won't."), 101.8f, 103.5f), CX + 190, CY - 110, Red, 1.5f, true);
            if (T >= 104.f)
            {
                Label(TEXT("[fire]    kill -9"), CX, CY + 204, Teal, 1.25f, true);
                Rect(CX - 7, CY - 1, 14, 2, White);
                Rect(CX - 1, CY - 7, 2, 14, White);
            }
        }
        else if (Pawn->HasShot)
        {
            if (T < 110.7f)
            {
                Label(TEXT("SIGKILL sent by user"), CX, CY + 145, Teal, 1.3f, true);
                Label(TEXT("to user"), CX, CY + 183, Red, 1.3f, true);
            }
            else
            {
                Blank();
                if (T < 112.8f)
                    Label(TEXT("one of 6666"), CX, CY - 40, White, 1.15f, true);
                if (T >= 113.6f)
                    Label(Type(TEXT("SIGKILL"), 113.6f, 114.5f), CX, CY - 67, Teal, 4.8f, true);
            }
        }
        Label(TEXT("Hold Space or bottom face button to skip    /    Esc menu"), 50, 835, White, .8f);
        return;
    }
    if (S.hurt > 0)
        DrawRect(FLinearColor(1, 0, 0, float(S.hurt) * .38f), 0, 0, W, H);
    if (S.scan || S.slow)
        DrawRect(FLinearColor(.01f, .12f, .06f, .34f), 0, 0, W, H);
    auto Mark = [&](sk::V Pos, const FString& Name, FLinearColor Tint, bool Guide)
    {
        FVector D = FVector(Pos.x, Pos.y, Pos.z) * 100 - Pawn->Eye->GetComponentLocation();
        bool Behind = FVector::DotProduct(D, Pawn->Eye->GetForwardVector()) <= 0;
        if (Behind && !Guide)
            return;
        FVector Q = Project(D + Pawn->Eye->GetComponentLocation());
        float X = Behind ? (FVector::DotProduct(D, Pawn->Eye->GetRightVector()) > 0 ? 2 * CX - 100 : 100)
                         : float(Q.X) / U;
        float Y = Behind ? CY : float(Q.Y) / U;
        if (Guide)
        {
            X = FMath::Clamp(X, 100.f, 2 * CX - 100);
            Y = FMath::Clamp(Y, 175.f, 2 * CY - 190);
        }
        Label(Name, X, Y, Tint, .9f, true);
    };
    const TCHAR* Types[] = {TEXT("brute"), TEXT("exploit"), TEXT("cloak"), TEXT("decoy")};
    if (S.audit)
        Label(TEXT("I    AUDIT TRAIL    /    @QuantaCortex"), 55, 147, Teal, .86f);
    if (S.arena)
        Label(FString::Printf(TEXT("ARENA    /    ROUND %02d    %.0fs"), S.arenaRound, S.nextRound - S.clock), 55,
              44, Teal);
    for (const auto& Item : S.pickups)
        Mark(Item.pos + sk::V{0, 0, 2.1}, FString::Printf(TEXT("+ %s"), Types[Item.slot]), Amber, false);
    for (auto& E : S.enemies)
    {
        if (E.kind() == "black")
        {
            Rect(850, 29, 715, 110);
            Rect(850, 29, 4, 110, Red);
            Label(E.tell > 0 ? FString::Printf(TEXT("BLACK ICE    /    %.1f s"), E.tell)
                             : FString::Printf(TEXT("BLACK ICE    /    %d SEAL%s"), E.seals,
                                               E.seals == 1 ? TEXT("") : TEXT("S")),
                  875, 40, Red, 1.13f);
            Label(E.mend > 0 ? FString::Printf(TEXT("Seal repairs in %.1fs"), E.mend)
                             : FString(TEXT("Keep clear. Contact kills.")),
                  875, 74, White);
            Label(TEXT("Y   select     U   use     /     exploit, then brute twice within 4.5 m"), 875, 105, Amber,
                  .86f);
        }
        if (S.audit)
        {
            FString Tag = FString::Printf(TEXT("%s  #%d"), *Txt(E.kind()), E.pid());
            if (E.parent)
                Tag += FString::Printf(TEXT("  < %d"), E.parent);
            Tag += E.asleep ? FString(TEXT("  SLEEP")) : FString::Printf(TEXT("  %.0f HP"), E.hp);
            Mark(E.pos + sk::V{0, 0, E.rad + .3}, Tag, E.fuse > 0 ? Red : Teal, S.relevant(E));
        }
        else if (S.scan || S.ping > 0 || S.relevant(E) || E.kind() == "black")
            Mark(E.pos + sk::V{0, 0, E.rad + .3}, Txt(E.wave->tag.empty() ? E.kind() : E.wave->tag),
                 S.scan ? Teal : Amber, S.relevant(E) || E.kind() == "black");
    }
    if (!S.arena)
    {
        auto& G = S.goal();
        if (G.kind == "log" || G.kind == "reach" || !G.prop.empty())
        {
            auto Target = S.destination();
            Mark(Target + sk::V{0, 0, 2.9}, FString::Printf(TEXT(">_   %.0f m"), (Target - S.player).len()), Teal,
                 true);
        }
        Rect(35, 29, 790, 110);
        Rect(35, 29, 4, 110, Teal);
        FString Progress = G.seconds > 0
                               ? FString::Printf(TEXT("    %.0fs"), FMath::Max(0., G.seconds - S.elapsed))
                           : G.count > 1 ? FString::Printf(TEXT("    %d / %d"), S.progress, G.count)
                                         : FString();
        Label(Txt(M.title) + TEXT("   /   ") + Txt(M.city.name), 55, 40, Teal, .88f);
        Label(Txt(G.text) + Progress, 55, 68, White, 1.22f);
        Label(Txt(G.hint).Replace(TEXT("{reload}"), TEXT("E")).Replace(TEXT("{code_rain_vision}"), TEXT("V")), 55,
              104, Amber, .88f);
    }
    if (S.reading > 0)
    {
        Rect(825, 170, 720, 275);
        TextBlock(Txt(S.terminal), 850, 190, 59, Teal);
    }
    // Bottom HUD occupies a 1600 x 900 design canvas even on a tiled desktop.
    OffsetX = CX - 800.f;
    OffsetY = 2 * CY - 900.f;
    if (S.cool > 0)
    {
        Rect(42, 655, 1000, 98);
        Label(Txt(S.who == "tilde" ? "~" : S.who), 60, 663, Amber, .9f);
        TextBlock(Txt(S.caption), 60, 689, 82, White);
    }
    const auto& Gun = S.guns[S.weapon];
    Rect(35, 780, 1530, 95);
    Label(FString::Printf(TEXT("%s    %03d    /    %d reaped"), S.root > 0 ? TEXT("root#") : TEXT("user$"),
                          int(S.health), S.kills),
          55, 792, Teal, 1.18f);
    Label(Txt(sk::arsenal()[S.weapon].name) + (S.reload > 0 ? FString(TEXT("    RELOAD"))
                                               : Gun.ammo < 0
                                                   ? FString()
                                                   : FString::Printf(TEXT("    %d / %d"), Gun.ammo, Gun.extra)),
          550, 792, White, 1.18f);
    Label(FString::Printf(TEXT("RAIL  %d/3     sudo  %d     F  %.0f%%     V  %.0f%%"), S.rail, S.charge / 3,
                          S.energy * 100, S.sight * 100),
          1040, 795, Teal);
    for (int j = 0; j < 13; j++)
    {
        Label(j < 9 ? FString::FromInt(j + 1) : FString(TEXT("Shift+")) + FString::FromInt(j - 8), 58 + j * 81,
              837,
              j == S.weapon     ? Teal
              : S.guns[j].owned ? White
                                : FLinearColor::Gray,
              .82f);
        if (j == S.weapon)
            Rect(57 + j * 81, 863, 51, 3, Teal);
    }
    if (S.skills.count("breakers"))
    {
        Label(FString::Printf(TEXT("Y / U    %s    x%d"), Types[S.breaker], S.programs[S.breaker]), 1240, 837,
              Amber, .9f);
        int Row = 0;
        const double Active[] = {0, S.exploit, S.cloak, S.decoy};
        for (int Index = 1; Index < 4; Index++)
            if (Active[Index] > 0)
                Label(FString::Printf(TEXT("%s   %.1fs"), Types[Index], Active[Index]), 1280, 740 - 29 * Row++,
                      Teal);
    }
    OffsetX = OffsetY = 0;
    if (S.jammed)
        Label(TEXT("ICE   /   jammed"), CX, CY + 63, Amber, 1, true);
    for (int Side : {-1, 1})
    {
        Rect(CX + (Side < 0 ? -14 : 6), CY - 1, 8, 2, S.confirm > 0 ? Red : White);
        Rect(CX - 1, CY + (Side < 0 ? -14 : 6), 2, 8, S.confirm > 0 ? Red : White);
    }
    if (PlayerOwner->IsInputKeyDown(EKeys::Tab))
    {
        Rect(480, 135, 640, 600);
        Label(TEXT("top   /   PID       COMMAND       HP"), 512, 160, Teal);
        int j = 0;
        for (auto& E : S.enemies)
        {
            if (j == 17)
                break;
            Label(FString::Printf(TEXT("%05d      %s       %.0f"), E.pid(), *Txt(E.kind()), E.hp), 520,
                  205 + 29 * j++, White);
        }
    }
    if (S.dead || S.won)
    {
        Rect(CX - 350, CY - 105, 700, 210);
        Label(S.dead ? TEXT("session terminated") : TEXT("exit 0"), CX, CY - 70, S.dead ? Red : Teal, 2, true);
        if (S.dead || S.canExit())
            Label(S.dead         ? TEXT("Enter   /   retry")
                  : S.level == 6 ? TEXT("Enter   /   credits")
                                 : TEXT("Enter   /   next mission"),
                  CX, CY + 27, White, 1, true);
    }
}
