using UnrealBuildTool;

public class Sigkill : ModuleRules
{
    public Sigkill(ReadOnlyTargetRules target) : base(target)
    {
        PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
        bUseUnity = false;
        PublicDependencyModuleNames.AddRange(new[] { "Core", "CoreUObject", "Engine", "InputCore" });
        if (target.bBuildEditor)
            PrivateDependencyModuleNames.AddRange(new[] { "UnrealEd", "MaterialEditor", "AssetRegistry", "AssetTools" });
    }
}
