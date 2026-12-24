using UnrealBuildTool;

public class SigkillEditorTarget : TargetRules
{
    public SigkillEditorTarget(TargetInfo target) : base(target)
    {
        Type = TargetType.Editor;
        DefaultBuildSettings = BuildSettingsVersion.Latest;
        IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
        ExtraModuleNames.Add("Sigkill");
    }
}
