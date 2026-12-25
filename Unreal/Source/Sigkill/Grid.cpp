#include "Grid.h"
#include "District.h"
#include "UnrealClient.h"
#include "Engine/Engine.h"
#include "Camera/CameraComponent.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Misc/CommandLine.h"
#include "Misc/Parse.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Engine/StaticMesh.h"
#include "GameFramework/PlayerController.h"
#include "GameFramework/GameUserSettings.h"
#include "InputCoreTypes.h"
#include "Kismet/KismetSystemLibrary.h"
#include "Kismet/GameplayStatics.h"
#include "Sound/SoundBase.h"
#include "Misc/PackageName.h"
#include "Misc/ConfigCacheIni.h"
#include "DynamicRHI.h"
#include "RHIStats.h"
#include "Scalability.h"

namespace
{
void SaveQuality(UGameUserSettings& Settings, int Quality)
{
    Settings.SetOverallScalabilityLevel(Quality);
    Settings.ApplyNonResolutionSettings();
    Settings.SaveSettings();
}
}

bool AGridRunner::UpdateGraphics(int Change, bool Accept, bool Cancel)
{
    auto* Settings = UGameUserSettings::GetGameUserSettings();
    if (!Settings || (!Preview.active() && Scalability::IsTemporaryQualityLevelActive()))
        return false;

    using Action = sk::QualityPreview::Action;
    const int Prior = Preview.target;
    const auto Result = Preview.update(Settings->GetOverallScalabilityLevel(), Change, Accept, Cancel,
                                       FPlatformTime::Seconds());
    if (Result == Action::Preview)
    {
        Scalability::FQualityLevels Trial;
        Trial.SetFromSingleQualityLevel(Preview.target);
        // UE saves the backed-up levels while the temporary override is active.
        if (Prior < 0)
            Scalability::ToggleTemporaryQualityLevels(true, Trial);
        Scalability::SetQualityLevels(Trial, true);
        LogGraphics(TEXT("preview"));
    }
    else if (Result == Action::Keep || Result == Action::Revert)
    {
        // A normal set updates UE's backup before restoring, avoiding a second resize.
        if (Result == Action::Keep)
            SaveQuality(*Settings, Prior);
        Scalability::ToggleTemporaryQualityLevels(false);
        LogGraphics(Result == Action::Keep ? TEXT("confirmed") : TEXT("reverted"));
    }
    return Prior >= 0 || Preview.active();
}

void AGridRunner::EndPlay(const EEndPlayReason::Type EndPlayReason)
{
    if (Preview.active())
        Scalability::ToggleTemporaryQualityLevels(false);
    Super::EndPlay(EndPlayReason);
}

void AGridRunner::LogGraphics(const TCHAR* Reason)
{
#if !UE_BUILD_SHIPPING
    const auto* Settings = UGameUserSettings::GetGameUserSettings();
    FRHIMemoryStats Memory;
    RHIGetMemoryStats(Memory);
    UE_LOG(LogTemp, Display,
           TEXT("SIGKILL graphics %s: %s / %s, viewport=%dx%d, quality=%d, VRAM used/budget=%llu/%llu MiB"),
           Reason, GDynamicRHI->GetName(), *GRHIAdapterName, LastViewport.X, LastViewport.Y,
           Preview.active() ? Preview.target : (Settings ? Settings->GetOverallScalabilityLevel() : -1),
           Memory.UsedLocal >> 20, Memory.BudgetLocal >> 20);
    NextGraphicsLog = FPlatformTime::Seconds() + 5.;
#endif
}

AGridMode::AGridMode()
{
    DefaultPawnClass = AGridRunner::StaticClass();
    HUDClass = AGridHUD::StaticClass();
}
AActor* AGridMode::ChoosePlayerStart_Implementation(AController*)
{
    return this;
}

AGridRunner::AGridRunner()
{
    PrimaryActorTick.bCanEverTick = true;
    RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Origin"));
    Eye = CreateDefaultSubobject<UCameraComponent>(TEXT("Optics"));
    Eye->SetupAttachment(RootComponent);
    Mist = CreateDefaultSubobject<UExponentialHeightFogComponent>(TEXT("Humidity"));
    Mist->SetupAttachment(RootComponent);
    AutoPossessPlayer = EAutoReceiveInput::Disabled;
    SpawnCollisionHandlingMethod = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
}
void AGridRunner::BeginPlay()
{
    Super::BeginPlay();
    SetActorTransform(FTransform::Identity);
    const bool HasSave = GConfig->GetInt(TEXT("Sigkill"), TEXT("Unlocked"), Unlocked, GGameUserSettingsIni);
    bool SawOpener = false;
    GConfig->GetBool(TEXT("Sigkill"), TEXT("SawOpener"), SawOpener, GGameUserSettingsIni);
    Unlocked = FMath::Clamp(Unlocked, 0, 6);
    int32 Percent = Look.mousePercent;
    GConfig->GetInt(TEXT("Sigkill"), TEXT("MouseSensitivityPercent"), Percent, GGameUserSettingsIni);
    Look.setSensitivity(Percent);
    GConfig->GetBool(TEXT("Sigkill"), TEXT("InvertY"), Look.invertY, GGameUserSettingsIni);
    UE_LOG(LogTemp, Display, TEXT("SIGKILL look: mouse %d%%, invert Y %s"), Look.mousePercent,
           Look.invertY ? TEXT("ON") : TEXT("OFF"));
    if (auto* Settings = UGameUserSettings::GetGameUserSettings())
    {
        if (FParse::Param(FCommandLine::Get(), TEXT("SigkillSafe")))
        {
            UE_LOG(LogTemp, Display, TEXT("SIGKILL graphics recovery: resetting preset to Medium"));
            SaveQuality(*Settings, 1);
        }
        else if (Settings->GetShadowQuality() > sk::QualityPreview::maxQuality ||
                 Settings->GetGlobalIlluminationQuality() > sk::QualityPreview::maxQuality)
        {
            UE_LOG(LogTemp, Warning, TEXT("SIGKILL recovering saved Cinematic preset at High"));
            SaveQuality(*Settings, 2);
        }
    }
    LogGraphics(TEXT("startup"));
    SetupScene();
    for (auto* Name : GridAudio::Names)
    {
        const FString Package = FString(TEXT("/Game/Generated/")) + Name;
        Sounds.Add(FPackageName::DoesPackageExist(Package)
                       ? LoadObject<USoundBase>(nullptr, *(Package + TEXT(".") + Name))
                       : nullptr);
    }
    UE_LOG(LogTemp, Display, TEXT("SIGKILL runner initialized. %d light sources, %d mesh batches"), Lamps.Num(),
           Meshes.Num());
#if !UE_BUILD_SHIPPING
    if (FParse::Param(FCommandLine::Get(), TEXT("SigkillPlaythrough")))
    {
        CombatSteps = 3;
        FParse::Value(FCommandLine::Get(), TEXT("SigkillSteps="), CombatSteps);
        CombatSteps = FMath::Clamp(CombatSteps, 1, 12);
        int32 District = 0;
        if (FParse::Value(FCommandLine::Get(), TEXT("SigkillDistrict="), District))
        {
            if (District < 1 || District > int32(sk::story().size()))
            {
                UE_LOG(LogTemp, Error, TEXT("SIGKILL expected a district from 1 through 7"));
                FPlatformMisc::RequestExitWithStatus(false, 1);
                return;
            }
            CombatTest.singleDistrict = District - 1;
        }
        CaptureCombat = FParse::Param(FCommandLine::Get(), TEXT("SigkillCaptures")) &&
                        !FParse::Param(FCommandLine::Get(), TEXT("nullrhi"));
        if (auto* PC = Cast<APlayerController>(GetController()))
            PC->SetInputMode(FInputModeUIOnly());
        UE_LOG(LogTemp, Display, TEXT("SIGKILL combat starting with %d steps per frame"), CombatSteps);
        StartRun(FMath::Max(0, CombatTest.singleDistrict));
        return;
    }
    // Explicit visual regression mode. Capture the game viewport only.
    if (FParse::Param(FCommandLine::Get(), TEXT("SigkillGallery")))
    {
        GalleryFrame = 0;
        GEngine->SetMaxFPS(30.f);
        if (auto* PC = Cast<APlayerController>(GetController()))
        {
            PC->SetInputMode(FInputModeUIOnly());
            PC->bShowMouseCursor = true;
        }
        Run.begin(0);
        return;
    }
    // This check uses the actual pawn, content loader and instance components.
    // Run only by explicit opt-in on a headless development build. Never touch progress.
    if (FParse::Param(FCommandLine::Get(), TEXT("SigkillSmoke")) &&
        FParse::Param(FCommandLine::Get(), TEXT("nullrhi")))
    {
        for (const auto& Sound : Sounds)
            if (!Sound)
                UE_LOG(LogTemp, Fatal, TEXT("SIGKILL smoke failed to load a sound asset"));
        for (int32 DistrictIndex = 0; DistrictIndex < 8; ++DistrictIndex)
        {
            StartRun(DistrictIndex == 7 ? 0 : DistrictIndex, DistrictIndex == 7);
            sk::Input Input;
            Input.forward = 1.;
            Input.fire = true;
            Input.audit = true;
            for (int Frame = 0; Frame < 12; Frame++)
            {
                Run.tick(1. / 60., Input);
                Input.audit = false;
                DrawScene(false);
            }
            int32 Instances = 0;
            for (auto& Mesh : Meshes)
                Instances += Mesh->GetInstanceCount();
            if (!Run.audit || Run.player.x <= -24. || Instances < 3000 || Run.dead)
                UE_LOG(LogTemp, Fatal, TEXT("SIGKILL smoke failed in district %d"), DistrictIndex);
            UE_LOG(LogTemp, Display, TEXT("SIGKILL smoke district %d loaded %d instances"), DistrictIndex,
                   Instances);
        }
        UE_LOG(LogTemp, Display, TEXT("SIGKILL smoke passed all 7 missions and arena"));
        FPlatformMisc::RequestExit(false);
        return;
    }
#endif
    if (auto* PC = Cast<APlayerController>(GetController()))
    {
        PC->SetInputMode(FInputModeGameOnly());
        PC->bShowMouseCursor = false;
    }
    StartRun(Unlocked);
    if (HasSave || SawOpener)
    {
        InMenu = true;
        UE_LOG(LogTemp, Display, TEXT("SIGKILL session menu: unlocked=%d"), Unlocked);
    }
    else
    {
        Intro = .01f;
        DrawScene(true);
    }
}

void AGridRunner::PlayCue(GridAudio::Cue Cue)
{
    if (Sounds[Cue])
        UGameplayStatics::PlaySound2D(this, Sounds[Cue], .43f);
}

void AGridRunner::StartRun(int32 Index, bool Arena)
{
    InMenu = false;
    Selected = Arena ? 7 : Index;
    Roll = -1;
    Intro = 0;
    HasShot = false;
    Skip = 0;
    Run.begin(Index, Arena);
    Eye->SetWorldLocationAndRotation(FVector(-2400, 0, 165), FRotator::ZeroRotator);
    Eye->SetFieldOfView(94);
    DrawScene(true);
}
#if !UE_BUILD_SHIPPING
void AGridRunner::TickPlaythrough()
{
    const double Now = FPlatformTime::Seconds();
    if (LastCombatTick > 0)
        CombatTiming.add(Now - LastCombatTick);
    LastCombatTick = Now;
    using Result = sk::Playthrough::Result;
    const auto OldStyle = Run.style;
    ++CombatFrames;
    Result State = Result::Playing;
    for (int32 Step = 0; Step < CombatSteps && State == Result::Playing; ++Step)
        State = CombatTest.advance(Run);
    if (State == Result::Failed)
    {
        UE_LOG(LogTemp, Error, TEXT("SIGKILL combat failed district=%d objective=%d tick=%d HP=%.1f"),
               Run.level + 1, Run.step + 1, CombatTest.ticks, Run.health);
        FPlatformMisc::RequestExitWithStatus(false, 1);
        return;
    }
    UpdateView(OldStyle != Run.style);
    if (State == Result::Playing)
    {
        if (CaptureCombat && CombatCaptures < 3 && Run.clock >= 3. + 4. * CombatCaptures && !Run.enemies.empty())
        {
            const FString Label = FString::Printf(TEXT("Combat-%02d-%d"), Run.level + 1, ++CombatCaptures);
            FScreenshotRequest::RequestScreenshot(Label, false, true, false, FIntRect(), true);
        }
        return;
    }
    UE_LOG(LogTemp, Display, TEXT("SIGKILL combat district=%d time=%.2f kills=%d objectives=%d"),
           Run.level + 1, Run.clock, Run.kills, CombatTest.objectives);
    UE_LOG(LogTemp, Display,
           TEXT("SIGKILL timing district=%d samples=%d fps=%.2f p95_ms=%.2f worst_ms=%.2f over_100ms=%d"),
           Run.level + 1, CombatTiming.count(), CombatTiming.meanFps(), CombatTiming.p95Ms(),
           CombatTiming.worstMs(), CombatTiming.stalls());
    if (State == Result::Next)
    {
        CombatTiming.samples.clear();
        LastCombatTick = 0;
        CombatCaptures = 0;
        StartRun(Run.level + 1);
        return;
    }
    if (CombatTest.singleDistrict >= 0)
    {
        UE_LOG(LogTemp, Display, TEXT("SIGKILL district test passed district=%d objectives=%d kills=%d frames=%d"),
               Run.level + 1, CombatTest.objectives, CombatTest.kills, CombatFrames);
    }
    else
    {
        UE_LOG(LogTemp, Display, TEXT("SIGKILL combat passed missions=%d objectives=%d kills=%d frames=%d"),
               Run.level + 1, CombatTest.objectives, CombatTest.kills, CombatFrames);
    }
    FPlatformMisc::RequestExit(false);
}
#endif

void AGridRunner::Tick(float DeltaSeconds)
{
    Super::Tick(DeltaSeconds);
    auto* PC = Cast<APlayerController>(GetController());
    if (!PC)
        return;
#if !UE_BUILD_SHIPPING
    FIntPoint Viewport;
    PC->GetViewportSize(Viewport.X, Viewport.Y);
    if (Viewport != LastViewport || FPlatformTime::Seconds() >= NextGraphicsLog)
    {
        const bool Resized = Viewport != LastViewport;
        LastViewport = Viewport;
        LogGraphics(Resized ? TEXT("resize") : TEXT("sample"));
    }
    // Bypass physical input and progress persistence, while using the gameplay camera and renderer.
    if (CombatSteps)
    {
        TickPlaythrough();
        return;
    }
    if (GalleryFrame >= 0)
    {
        constexpr int FramesPerScene = 22;
        constexpr int StillFrame = 14;
        const int Scene = GalleryFrame / FramesPerScene;
        const int Frame = GalleryFrame % FramesPerScene;
        if (!GalleryFrame)
            GalleryStart = FPlatformTime::Seconds();
        const bool Done = Scene >= int(sk::story().size());
        if (Done || FPlatformTime::Seconds() - GalleryStart >= 20.)
        {
            if (Done)
            {
                UE_LOG(LogTemp, Display, TEXT("SIGKILL gallery finished after %d frames"), GalleryFrame);
            }
            else
            {
                UE_LOG(LogTemp, Warning, TEXT("SIGKILL gallery incomplete at frame %d (time limit)"), GalleryFrame);
            }
            FPlatformMisc::RequestExit(false);
            return;
        }
        if (!Frame)
        {
            Run.begin(Scene);
            sk::Geometry::pose(Run, Scene);
            auto P = Run.eye();
            Eye->SetWorldLocationAndRotation(FVector(P.x, P.y, P.z) * 100.,
                                             FRotator(Run.pitch * 360 / sk::tau, Run.yaw * 360 / sk::tau, 0));
            Eye->SetFieldOfView(94);
        }
        // A cold Vulkan pipeline can display lights before the mesh proxies are ready.
        const bool Headless = FParse::Param(FCommandLine::Get(), TEXT("nullrhi"));
        if (GalleryFrame == 1 && !Headless)
        {
            bool Visible = false;
            for (const auto& Batch : Meshes)
            {
                if (!Batch->GetInstanceCount())
                    continue;
                if (Batch->IsPSOPrecaching())
                    return;
                Visible |= Batch->GetLastRenderTimeOnScreen() > 0.f;
            }
            if (!Visible)
                return;
        }
        HideGalleryHud = Frame <= StillFrame;
        // Hold the pose while collecting the pair so only the HUD changes.
        Run.clock = Run.age = 4. + (FMath::Min(Frame, StillFrame) - StillFrame) / 30.;
        DrawScene(Frame == 0);
        if (Frame == StillFrame || Frame == FramesPerScene - 3)
        {
            const FString Label =
                FString::Printf(TEXT("Sigkill-%02d-%s"), Scene + 1, HideGalleryHud ? TEXT("Scene") : TEXT("HUD"));
            UE_LOG(LogTemp, Display, TEXT("SIGKILL gallery frame %s"), *Label);
            if (!Headless)
                FScreenshotRequest::RequestScreenshot(Label, false, true, false, FIntRect(), true);
        }
        ++GalleryFrame;
        return;
    }
#endif
    const float Dt = FMath::Min(DeltaSeconds, .1f);
    auto Press = [&](FKey K) { return PC->WasInputKeyJustPressed(K); };
    auto Hold = [&](FKey K) { return PC->IsInputKeyDown(K); };
    const bool Accept = Press(EKeys::Enter) || Press(EKeys::Gamepad_FaceButton_Bottom);
    const bool Fire = Hold(EKeys::LeftMouseButton) || Hold(EKeys::Gamepad_RightTrigger);
    const bool Escape = Press(EKeys::Escape) || Press(EKeys::Gamepad_Special_Right);
    if (InMenu)
    {
        const int Change = int(Press(EKeys::Right) || Press(EKeys::Gamepad_DPad_Right)) -
                           int(Press(EKeys::Left) || Press(EKeys::Gamepad_DPad_Left));
        if (UpdateGraphics(Change, Accept, Escape || Press(EKeys::Gamepad_FaceButton_Right)))
            return;
    }
    if (Escape)
    {
        InMenu = !InMenu;
        Selected = Run.arena ? 7 : Run.level;
        return;
    }
    if (InMenu)
    {
        const bool Toggle = Press(EKeys::Y) || Press(EKeys::Gamepad_FaceButton_Top);
        const int Step = int(Press(EKeys::Equals) || Press(EKeys::Add) || Press(EKeys::MouseScrollUp)) -
                         int(Press(EKeys::Hyphen) || Press(EKeys::Subtract) || Press(EKeys::MouseScrollDown));
        const int Previous = Look.mousePercent;
        Look.setSensitivity(Previous + 5 * Step);
        if (Toggle || Previous != Look.mousePercent)
        {
            if (Toggle)
                Look.invertY = !Look.invertY;
            GConfig->SetInt(TEXT("Sigkill"), TEXT("MouseSensitivityPercent"), Look.mousePercent, GGameUserSettingsIni);
            GConfig->SetBool(TEXT("Sigkill"), TEXT("InvertY"), Look.invertY, GGameUserSettingsIni);
            GConfig->Flush(false, GGameUserSettingsIni);
        }
        if (Press(EKeys::Up) || Press(EKeys::Gamepad_DPad_Up))
            Selected = (Selected + 7) % 8;
        if (Press(EKeys::Down) || Press(EKeys::Gamepad_DPad_Down))
            Selected = (Selected + 1) % 8;
        if (Accept && (Selected <= Unlocked || Selected == 7))
            StartRun(Selected == 7 ? 0 : Selected, Selected == 7);
        if (Press(EKeys::O))
        {
            StartRun(0);
            Run.events.insert("opener:replay");
            Intro = .01f;
            DrawScene(true);
        }
        if (Press(EKeys::Q))
            UKismetSystemLibrary::QuitGame(this, PC, EQuitPreference::Quit, false);
        return;
    }
    if (Roll >= 0)
    {
        Roll += Dt;
        if (Roll >= 8 && (Accept || Fire))
        {
            StartRun(0);
            InMenu = true;
        }
        return;
    }
    if (Intro > 0)
    {
        Skip = Hold(EKeys::SpaceBar) || Hold(EKeys::Gamepad_FaceButton_Bottom) ? Skip + Dt : 0;
        Intro += Dt;
        if (!HasShot && sk::Opening::fire(Intro, Fire))
        {
            Intro = float(sk::Opening::FireBy);
            HasShot = true;
            PlayCue(GridAudio::Rail);
            const sk::V Heart{-19.4, 0, 1.65};
            Run.addFx({-22.77, .245, 1.52}, Heart, "rail", .48);
            Run.addFx(Heart, Heart, "derezz", 1.25);
        }
        if (Skip >= 1 || Intro >= sk::Opening::End)
        {
            const bool Replay = Run.events.count("opener:replay") > 0;
            GConfig->SetBool(TEXT("Sigkill"), TEXT("SawOpener"), true, GGameUserSettingsIni);
            GConfig->Flush(false, GGameUserSettingsIni);
            UE_LOG(LogTemp, Display, TEXT("SIGKILL opener finished: %s"), Replay ? TEXT("menu") : TEXT("arena"));
            StartRun(0, !Replay);
            InMenu = Replay;
            return;
        }
        Run.age = Intro;
        for (auto& Fx : Run.effects)
            Fx.left -= Dt;
        std::erase_if(Run.effects, [](auto& Fx) { return Fx.left <= 0; });
        const auto Frame = sk::Opening::camera(Intro);
        Eye->SetWorldLocationAndRotation(FVector(Frame.eye.x, Frame.eye.y, Frame.eye.z) * 100.,
                                         FRotator(Frame.pitch * 360 / sk::tau, Frame.yaw * 360 / sk::tau, 0));
        DrawScene(false);
        return;
    }
    if (Press(EKeys::R) || (Run.dead && Accept))
    {
        StartRun(Run.level, Run.arena);
        return;
    }
    if (Run.canExit() && Accept)
    {
        if (Run.level == 6)
            Roll = 0;
        else
            StartRun(Run.level + 1);
        return;
    }
    sk::Input I;
    I.forward = double(Hold(EKeys::W) || Hold(EKeys::Up)) - double(Hold(EKeys::S) || Hold(EKeys::Down)) +
                PC->GetInputAnalogKeyState(EKeys::Gamepad_LeftY);
    I.right = double(Hold(EKeys::D) || Hold(EKeys::Right)) - double(Hold(EKeys::A) || Hold(EKeys::Left)) +
              PC->GetInputAnalogKeyState(EKeys::Gamepad_LeftX);
    double DX, DY;
    PC->GetInputMouseDelta(DX, DY);
    Look.apply(I, DX, DY, PC->GetInputAnalogKeyState(EKeys::Gamepad_RightX),
               PC->GetInputAnalogKeyState(EKeys::Gamepad_RightY), Dt);
    I.jump = Press(EKeys::SpaceBar) || Press(EKeys::Gamepad_FaceButton_Bottom);
    I.crouch = Hold(EKeys::X);
    I.slide = Press(EKeys::C) || Press(EKeys::Gamepad_FaceButton_Right);
    I.aim = Hold(EKeys::RightMouseButton) || Hold(EKeys::Gamepad_LeftTrigger);
    I.fire = Fire;
    I.reload = Press(EKeys::E) || Press(EKeys::Gamepad_FaceButton_Left);
    I.stop = Press(EKeys::F);
    I.root = Press(EKeys::Z);
    I.vision = Hold(EKeys::V);
    I.audit = Press(EKeys::I);
    I.breaker = Press(EKeys::U);
    I.cycle = Press(EKeys::Y);
    const FKey Keys[] = {EKeys::One, EKeys::Two,   EKeys::Three, EKeys::Four, EKeys::Five,
                         EKeys::Six, EKeys::Seven, EKeys::Eight, EKeys::Nine};
    for (int i = 0; i < 9; i++)
        if (Press(Keys[i]))
            I.slot = i + (Hold(EKeys::LeftShift) || Hold(EKeys::RightShift) ? 9 : 0);
    int Scroll = int(Press(EKeys::MouseScrollUp) || Press(EKeys::Gamepad_RightShoulder)) -
                 int(Press(EKeys::MouseScrollDown) || Press(EKeys::Gamepad_LeftShoulder));
    if (Scroll)
    {
        int W = Run.weapon;
        do
        {
            W = (W + 13 + Scroll) % 13;
        } while (!Run.guns[W].owned);
        I.slot = W;
    }
    if (Press(EKeys::Q))
        I.slot = Run.previous;
    if (Press(EKeys::G) && Run.guns[3].owned)
    {
        I.slot = 3;
        I.fire = true;
    }
    const bool WasWon = Run.won;
    const int LastKills = Run.kills;
    const double LastHurt = Run.hurt;
    const auto LastGuns = Run.guns;
    const auto OldStyle = Run.style;
    int Steps = FMath::Max(1, FMath::CeilToInt(Dt * 90));
    I.dx /= Steps;
    I.dy /= Steps;
    for (int i = 0; i < Steps; i++)
    {
        Run.tick(Dt / Steps, I);
        I.jump = I.slide = I.stop = I.root = I.breaker = I.cycle = I.audit = false;
    }
    if (Run.guns[Run.weapon].next > LastGuns[Run.weapon].next)
        PlayCue(Run.weapon == 2 ? GridAudio::Rail : Run.weapon >= 8 ? GridAudio::Pulse : GridAudio::Cannon);
    if (Run.kills > LastKills)
        PlayCue(GridAudio::Derezz);
    if (Run.hurt > LastHurt)
        PlayCue(GridAudio::Impact);
    if (Run.won && !WasWon)
    {
        Unlocked = FMath::Max(Unlocked, FMath::Min(6, Run.level + 1));
        GConfig->SetInt(TEXT("Sigkill"), TEXT("Unlocked"), Unlocked, GGameUserSettingsIni);
        GConfig->Flush(false, GGameUserSettingsIni);
    }
    UpdateView(OldStyle != Run.style);
}

void AGridRunner::UpdateView(bool Rebuild)
{
    const auto P = Run.eye();
    const double Speed = Run.velocity.flat().len();
    Eye->SetWorldLocationAndRotation(FVector(P.x, P.y, P.z + .003 * Speed * sin(Run.age * 11)) * 100.,
                                     FRotator(Run.pitch * 360 / sk::tau, Run.yaw * 360 / sk::tau, 0));
    Eye->SetFieldOfView(
        float((94 + FMath::Min(9., Speed * .55 + (Run.slide > 0 ? 4. : 0.))) * (1 - .3 * Run.ads)));
    DrawScene(Rebuild);
}
