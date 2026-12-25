#include "Grid.h"
#include "District.h"
#include "Camera/CameraComponent.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Components/PointLightComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInstanceDynamic.h"

namespace
{
FVector WorldPoint(sk::V P)
{
    return FVector(P.x, P.y, P.z) * 100.;
}
const FLinearColor Pigments[sk::Count] = {{.029f, .042f, .059f}, {.24f, .29f, .33f},  {.066f, .19f, .24f},
                                          {.047f, .063f, .09f},  {.02f, 1.f, .67f},   {.05f, .95f, .22f},
                                          {1.f, .014f, .38f},    {1.f, .021f, .009f}, {1.f, .27f, .028f},
                                          {.035f, .39f, 1.f},    {.7f, .94f, 1.f},    {.006f, .008f, .01f}};
}
void AGridRunner::SetupScene()
{
    Unit = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Cube.Cube"));
    Surface = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/Generated/M_Circuit.M_Circuit"));
    if (!Unit || !Surface)
    {
        UE_LOG(LogTemp, Fatal,
               TEXT("SIGKILL: missing circuit material or basic shapes. Run the editor target before cooking."));
        return;
    }
    Mist->SetFogDensity(.011f);
    Mist->SetVolumetricFog(true);
    Mist->SetVolumetricFogDistance(9500);
    Mist->SetVolumetricFogScatteringDistribution(.64f);
    Mist->SetFogInscatteringColor(FLinearColor(.022f, .044f, .064f));
    Eye->PostProcessSettings.bOverride_BloomIntensity = true;
    Eye->PostProcessSettings.BloomIntensity = .26f;
    Eye->PostProcessSettings.bOverride_AutoExposureBias = true;
    Eye->PostProcessSettings.AutoExposureBias = -.75f;
    Eye->PostProcessSettings.bOverride_VignetteIntensity = true;
    Eye->PostProcessSettings.VignetteIntensity = .39f;
    Batches.SetNum(sk::Count * 2);
    for (int32 i = 0; i < sk::Count * 2; i++)
    {
        const int32 Id = i % sk::Count;
        bool Lit = Id >= sk::Mint && Id != sk::Night;
        auto* Batch = NewObject<UInstancedStaticMeshComponent>(this);
        Batch->SetupAttachment(RootComponent);
        Batch->SetMobility(EComponentMobility::Movable);
        Batch->SetCanEverAffectNavigation(false);
        Batch->SetCollisionEnabled(ECollisionEnabled::NoCollision);
        Batch->SetStaticMesh(Unit);
        Batch->SetCastShadow(!Lit);
        // The moving batches rebuild every frame, including the near-camera weapon.
        // Keep their direct shadows and screen traces, but bake only district
        // geometry into Lumen's software distance field.
        Batch->SetAffectDistanceFieldLighting(i < sk::Count);
        auto* Mat = UMaterialInstanceDynamic::Create(Surface, this);
        Mat->SetVectorParameterValue(TEXT("Alloy"), Pigments[Id]);
        Mat->SetScalarParameterValue(TEXT("Metal"), Lit ? .14f : .71f);
        Mat->SetScalarParameterValue(TEXT("Finish"), Id == sk::Glass ? .085f : Id == sk::Tile ? .18f : .33f);
        Mat->SetVectorParameterValue(TEXT("Current"), Pigments[Id] * (Lit ? (Id == sk::Arc ? 8.f : 3.2f) : .065f));
        Batch->SetMaterial(0, Mat);
        Batch->RegisterComponent();
        Meshes.Add(Batch);
    }
    for (int32 i = 0; i < 17; i++)
    {
        auto* L = NewObject<UPointLightComponent>(this);
        L->SetupAttachment(RootComponent);
        L->SetMobility(EComponentMobility::Movable);
        L->SetIntensityUnits(ELightUnits::Lumens);
        L->SetCastShadows(i == 1 || i == 4 || i == 7);
        L->SetVolumetricScatteringIntensity(.36f);
        L->SetAttenuationRadius(i < 15 ? 1750.f : 550.f);
        L->RegisterComponent();
        Lamps.Add(L);
    }
}

void AGridRunner::RefreshLights()
{
    const float Scale = 1.f - .9f * float(Run.blackout);
    const int Id = Run.style == "matrix"      ? sk::Jade
                   : Run.style == "cyberpunk" ? sk::Rose
                   : Run.level == 6           ? sk::Crimson
                   : Run.level == 3           ? sk::Ice
                                              : sk::Mint;
    for (int i = 0; i < 15; i++)
    {
        if (Intro > 0)
        {
            auto& Light = Lamps[i];
            const auto Camera = sk::Opening::camera(Intro);
            double A = i * sk::tau / 5.;
            Light->SetWorldLocation(
                WorldPoint(sk::V{-14, 0, Camera.eye.z + 13 * (i / 5 - 1) + 3.} + sk::dir(A) * 12));
            Light->SetLightColor(Pigments[i % 3 == 0                    ? sk::Ice
                                          : Intro >= 70 && Intro < 82.6 ? sk::Mint
                                                                        : sk::Crimson]);
            Light->SetIntensity(i % 3 == 0 ? 18300.f : 12600.f);
            continue;
        }
        const double X = (i / 3 - 2) * 12.;
        const double Y = (i % 3 - 1) * 13.;
        auto& L = Lamps[i];
        L->SetWorldLocation(WorldPoint({X, Y, Run.floor(X) + (Y == 0 ? 8. : 3.8)}));
        L->SetLightColor(Pigments[Y == 0 ? sk::Arc : i % 2 ? Id : Run.level == 6 ? sk::Gold : sk::Ice]);
        L->SetIntensity(Scale * (Y == 0 ? 17000.f : 12000.f) *
                        (1.f + .06f * FMath::Sin(float(Run.clock) * 3 + i)));
    }
    Lamps[15]->SetWorldLocation(Eye->GetComponentLocation() + Eye->GetForwardVector() * 110);
    Lamps[15]->SetLightColor(Pigments[sk::Mint]);
    Lamps[15]->SetIntensity(180.f + float(Run.kick) * 3900.f);
    Lamps[16]->SetLightColor(Pigments[sk::Crimson]);
    Lamps[16]->SetIntensity(Intro > 82.6 && !HasShot ? 1400.f : Run.enemies.empty() ? 0.f : 3100.f);
    if (Intro > 82.6)
        Lamps[16]->SetWorldLocation(WorldPoint({-10.8 - 9.4 * std::clamp((Intro - 82.6) / 11., 0., 1.), 0, 2.1}));
    if (!Run.enemies.empty())
        Lamps[16]->SetWorldLocation(WorldPoint(Run.enemies.front().pos + sk::V{0, 0, 1}));
}

void AGridRunner::ApplyBatches(bool Moving)
{
    for (int Id = 0; Id < sk::Count; Id++)
    {
        const int Index = Id + (Moving ? int(sk::Count) : 0);
        auto& Mesh = Meshes[Index];
        auto& Transforms = Batches[Index];
        if (Moving && Mesh->GetInstanceCount() == Transforms.Num())
        {
            if (!Transforms.IsEmpty())
                Mesh->BatchUpdateInstancesTransforms(0, Transforms, false, true, true);
        }
        else
        {
            Mesh->ClearInstances();
            if (!Transforms.IsEmpty())
                Mesh->AddInstances(Transforms, false, false, false);
        }
        Transforms.Reset();
    }
}
void AGridRunner::DrawScene(bool Rebuild)
{
    auto Submit = [&](const sk::Geometry& G, bool Moving)
    {
        for (auto& Part : G.parts)
        {
            if (Part.size.x <= .00001 || Part.size.y <= .00001 || Part.size.z <= .00001)
                continue;
            FRotator Rotation(Part.pitch * 360 / sk::tau, Part.yaw * 360 / sk::tau, Part.roll * 360 / sk::tau);
            Batches[int(Part.skin) + (Moving ? int(sk::Count) : 0)].Emplace(
                Rotation.Quaternion(), WorldPoint(Part.p), FVector(Part.size.x, Part.size.y, Part.size.z));
        }
        ApplyBatches(Moving);
    };
    if (Rebuild)
    {
        sk::Geometry City;
        if (Intro > 0)
            City.shaft();
        else
            City.district(Run);
        Submit(City, false);
    }
    sk::Geometry Dynamic;
    Dynamic.animate(Run, Intro, HasShot);
    Submit(Dynamic, true);
    RefreshLights();
}
