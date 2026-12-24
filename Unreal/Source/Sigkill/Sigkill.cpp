#include "Grid.h"
#include "Misc/CoreDelegates.h"
#include "Modules/ModuleManager.h"
#include "Materials/Material.h"
#if WITH_EDITOR
#include "AssetRegistry/AssetRegistryModule.h"
#include "AssetImportTask.h"
#include "AssetToolsModule.h"
#include "Misc/Paths.h"
#include "MaterialEditingLibrary.h"
#include "Materials/MaterialExpressionCustom.h"
#include "Materials/MaterialExpressionTextureCoordinate.h"
#include "Materials/MaterialExpressionScalarParameter.h"
#include "Materials/MaterialExpressionVectorParameter.h"
#include "Misc/PackageName.h"
#include "UObject/SavePackage.h"
#endif

// Generate the parameterised PBR master once in the editor. It is cooked as a normal
// asset. Game builds never compile a graph or import editor modules.
#if WITH_EDITOR
static void ImportGridAudio()
{
    if (IsRunningCookCommandlet() || !GIsEditor)
        return;
    TArray<UAssetImportTask*> Tasks;
    for (auto* Name : GridAudio::Names)
    {
        const FString Package = FString(TEXT("/Game/Generated/")) + Name;
        if (FPackageName::DoesPackageExist(Package))
            continue;
        const FString File = FPaths::ConvertRelativePathToFull(FPaths::ProjectDir() / TEXT("Audio") /
                                                               (FString(Name) + TEXT(".wav")));
        if (!FPaths::FileExists(File))
            continue;
        auto* Task = NewObject<UAssetImportTask>();
        Task->Filename = File;
        Task->DestinationPath = TEXT("/Game/Generated");
        Task->DestinationName = Name;
        Task->bAutomated = true;
        Task->bSave = true;
        Tasks.Add(Task);
    }
    if (!Tasks.IsEmpty())
        FAssetToolsModule::GetModule().Get().ImportAssetTasks(Tasks);
}

static void CreateGridSurface()
{
    const FString Path = TEXT("/Game/Generated/M_Circuit");
    if (FPackageName::DoesPackageExist(Path) || IsRunningCookCommandlet())
        return;
    UPackage* Package = CreatePackage(*Path);
    auto* M = NewObject<UMaterial>(Package, TEXT("M_Circuit"), RF_Public | RF_Standalone);
    M->SetMaterialUsage(MATUSAGE_InstancedStaticMeshes);
    auto* UV = UMaterialEditingLibrary::CreateMaterialExpression(
        M, UMaterialExpressionTextureCoordinate::StaticClass(), -1050, 480);
    // Face-local bevels and anisotropic scratches travel with the moving armour.
    auto Detail = [&](int Y, ECustomMaterialOutputType Type, const TCHAR* Code)
    {
        auto* Node = CastChecked<UMaterialExpressionCustom>(UMaterialEditingLibrary::CreateMaterialExpression(
            M, UMaterialExpressionCustom::StaticClass(), -370, Y));
        Node->Inputs.SetNum(1);
        Node->Inputs[0].InputName = TEXT("FaceUV");
        Node->Inputs[0].Input.Connect(0, UV);
        Node->OutputType = Type;
        Node->Code = Code;
        Node->RebuildOutputs();
        return Node;
    };
    auto* Bevel = Detail(970, CMOT_Float3, TEXT(R"(
        float2 pos = frac(FaceUV);
        float2 rim = smoothstep(0.471,0.5,abs(pos-0.5)) * sign(pos-0.5);
        float fade = 1.0-smoothstep(0.01,0.09,length(fwidth(FaceUV)));
        return normalize(float3(rim*0.72*fade,1.0));
    )"));
    UMaterialEditingLibrary::ConnectMaterialProperty(Bevel, TEXT(""), MP_Normal);
    auto Vector = [&](FName Name, EMaterialProperty Property, int32 Y)
    {
        auto* Param =
            CastChecked<UMaterialExpressionVectorParameter>(UMaterialEditingLibrary::CreateMaterialExpression(
                M, UMaterialExpressionVectorParameter::StaticClass(), -400, Y));
        Param->ParameterName = Name;
        Param->DefaultValue = FLinearColor::Black;
        return UMaterialEditingLibrary::ConnectMaterialProperty(Param, TEXT(""), Property);
    };
    auto Scalar = [&](FName Name, EMaterialProperty Property, int32 Y)
    {
        auto* Param =
            CastChecked<UMaterialExpressionScalarParameter>(UMaterialEditingLibrary::CreateMaterialExpression(
                M, UMaterialExpressionScalarParameter::StaticClass(), -400, Y));
        Param->ParameterName = Name;
        Param->DefaultValue = .35f;
        if (Property == MP_Roughness)
        {
            Param->MaterialExpressionEditorX = -930;
            auto* Wear = Detail(515, CMOT_Float1, TEXT(R"(
                float2 p=frac(FaceUV);
                float2 grain=floor(p*float2(32,1024));
                float streak=frac(sin(dot(grain,float2(35.16,11.73)))*816.239);
                float scuff=sin(53*p.x+13*sin(p.y*17))*sin(41*p.y+6*sin(p.x*33));
                float mask=saturate(1-20*length(fwidth(FaceUV)));
                float edge=smoothstep(0.45,0.49,max(abs(p.x-.5),abs(p.y-.5)));
                return clamp(Polish+(streak*.10+scuff*.054-edge*.13)*mask,.055,.93);
            )"));
            Wear->Inputs.AddDefaulted();
            Wear->Inputs[1].InputName = TEXT("Polish");
            Wear->Inputs[1].Input.Connect(0, Param);
            return UMaterialEditingLibrary::ConnectMaterialProperty(Wear, TEXT(""), Property);
        }
        return UMaterialEditingLibrary::ConnectMaterialProperty(Param, TEXT(""), Property);
    };
    if (!Vector(TEXT("Alloy"), MP_BaseColor, 0) || !Vector(TEXT("Current"), MP_EmissiveColor, 260) ||
        !Scalar(TEXT("Finish"), MP_Roughness, 540) || !Scalar(TEXT("Metal"), MP_Metallic, 720))
    {
        UE_LOG(LogTemp, Fatal, TEXT("SIGKILL: could not connect M_Circuit inputs"));
    }
    UMaterialEditingLibrary::RecompileMaterial(M);
    FAssetRegistryModule::AssetCreated(M);
    Package->MarkPackageDirty();
    FSavePackageArgs Args;
    Args.TopLevelFlags = RF_Public | RF_Standalone;
    const FString File = FPackageName::LongPackageNameToFilename(Path, FPackageName::GetAssetPackageExtension());
    if (!UPackage::SavePackage(Package, M, *File, Args))
    {
        UE_LOG(LogTemp, Fatal, TEXT("SIGKILL: could not save %s"), *File);
    }
}
#endif

class FSigkillModule final : public FDefaultGameModuleImpl
{
  public:
    void StartupModule() override
    {
#if WITH_EDITOR
        FCoreDelegates::GetOnPostEngineInit().AddStatic(&CreateGridSurface);
        FCoreDelegates::GetOnPostEngineInit().AddStatic(&ImportGridAudio);
#endif
    }
};
IMPLEMENT_PRIMARY_GAME_MODULE(FSigkillModule, Sigkill, "Sigkill");
