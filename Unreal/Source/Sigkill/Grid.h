#pragma once
#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "GameFramework/HUD.h"
#include "GameFramework/Pawn.h"
#include "Session.h"
#if !UE_BUILD_SHIPPING
#include "Playthrough.h"
#endif
#include "Grid.generated.h"

class UInstancedStaticMeshComponent;
class UPointLightComponent;
class UExponentialHeightFogComponent;
class UCameraComponent;
class USoundBase;

namespace GridAudio
{
inline constexpr const TCHAR* Names[] = {TEXT("cannon"), TEXT("rail"), TEXT("derezz"), TEXT("impact"),
                                         TEXT("pulse")};
enum Cue
{
    Cannon,
    Rail,
    Derezz,
    Impact,
    Pulse
};
}

UCLASS()
class AGridMode : public AGameModeBase
{
    GENERATED_BODY()
  public:
    AGridMode();
    virtual AActor* ChoosePlayerStart_Implementation(AController* Player) override;
};

UCLASS()
class AGridRunner : public APawn
{
    GENERATED_BODY()
  public:
    AGridRunner();
    virtual void BeginPlay() override;
    virtual void EndPlay(const EEndPlayReason::Type EndPlayReason) override;
    virtual void Tick(float DeltaSeconds) override;
    sk::Session Run;
    sk::LookSettings Look;
    sk::QualityPreview Preview;
    bool UpdateGraphics(int Change, bool Accept, bool Cancel);
    void LogGraphics(const TCHAR* Reason);
    FIntPoint LastViewport = FIntPoint::ZeroValue;
    double NextGraphicsLog = 0;
    float Intro = 0, Skip = 0, Roll = -1;
    int32 Selected = 0, Unlocked = 0;
    int32 GalleryFrame = -1;
    double GalleryStart = 0;
    bool HideGalleryHud = false;
#if !UE_BUILD_SHIPPING
    sk::Playthrough CombatTest;
    sk::FrameTimes CombatTiming;
    double LastCombatTick = 0;
    int32 CombatSteps = 0, CombatFrames = 0, CombatCaptures = 0;
    bool CaptureCombat = false;
    void TickPlaythrough();
#endif
    bool InMenu = false, HasShot = false;
    UPROPERTY() TObjectPtr<UCameraComponent> Eye;
    UPROPERTY() TObjectPtr<UStaticMesh> Unit;
    UPROPERTY() TObjectPtr<UMaterialInterface> Surface;
    UPROPERTY() TObjectPtr<UExponentialHeightFogComponent> Mist;
    UPROPERTY() TArray<TObjectPtr<USoundBase>> Sounds;
    void PlayCue(GridAudio::Cue Cue);
    UPROPERTY() TArray<TObjectPtr<UPointLightComponent>> Lamps;
    UPROPERTY() TArray<TObjectPtr<UInstancedStaticMeshComponent>> Meshes;
    TArray<TArray<FTransform>> Batches;
    void StartRun(int32 Index, bool Arena = false);
    void UpdateView(bool Rebuild);
    void SetupScene();
    void DrawScene(bool Rebuild);
    void RefreshLights();
    void ApplyBatches(bool Moving);
};

UCLASS()
class AGridHUD : public AHUD
{
    GENERATED_BODY()
  public:
    virtual void DrawHUD() override;
};
