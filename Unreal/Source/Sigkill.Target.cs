using UnrealBuildTool;

public class SigkillTarget : TargetRules
{
    public SigkillTarget(TargetInfo target) : base(target)
    {
        Type = TargetType.Game;
        DefaultBuildSettings = BuildSettingsVersion.Latest;
        IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
        ExtraModuleNames.Add("Sigkill");
    }
}
