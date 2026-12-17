using UnrealBuildTool;

public class Chorus : ModuleRules
{
	public Chorus(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
		PublicDependencyModuleNames.AddRange(new string[]
		{
			"Core", "CoreUObject", "Engine", "InputCore", "EnhancedInput",
			"AIModule", "StateTreeModule", "GameplayStateTreeModule", "UMG"
		});
	}
}
