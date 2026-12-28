function configureFlightHudRuntime(model)
%CONFIGUREFLIGHTHUDRUNTIME Resolve the selected packaged scene at simulation init.
% Viewer-only: does not change pilot routing, states, solver, scoring or data.
arguments
    model {mustBeTextScalar}
end
if ~bdIsLoaded(model), return; end
% Locate the existing scene by its stable tag, not by a machine-specific path.
scene=find_system(model,'LookUnderMasks','all','FollowLinks','off', ...
    'MatchFilter',@Simulink.match.allVariants,'Tag','AircraftSceneConfiguration');
if isempty(scene), return; end
assert(isscalar(scene),'FlightHUD:SceneContract','Expected one shared aircraft scene.');
visual=get_param(scene{1},'Parent');
while ~strcmp(visual,bdroot(visual))
    mask=Simulink.Mask.get(visual);
    if ~isempty(mask) && ~isempty(mask.getParameter('visualization')), break; end
    visual=get_param(visual,'Parent');
end
assert(~strcmp(visual,bdroot(visual)), ...
    'FlightHUD:VisualizationContract','The scene must be below the Visualizations mask.');
% The dialog only shows options; its scene and plot choices take effect here.
aircraftVisualizationMask(visual,"simulation");
% Off and 3D Animation have no dependency on the optional Windows runtime.
if ~strcmp(get_param(visual,'visualization'),'Unreal Engine')
    return
end
assert(strcmp(get_param(scene{1},'ProjectFormat'),'Unreal Executable'), ...
    'FlightHUD:ExecutableOnly', ...
    ['Student Unreal visualization requires the packaged executable. Select ' ...
    'Unreal Executable in Scene Configuration, or choose 3D Animation/Off. ' ...
    'Editor/default-scene authoring modes are not part of this distribution.']);
assert(ispc,'FlightHUD:WindowsRequired', ...
    'The packaged HUD is Windows-only. Select 3D Animation on this platform.');
info=flightHudRuntimeInfo;
mask=Simulink.Mask.get(visual);
if ~isempty(mask.getParameter('UnrealRenderQuality'))
    profile=flightRenderProfile(get_param(visual,'UnrealRenderQuality'), ...
        get_param(visual,'UnrealRenderScale'), ...
        get_param(visual,'UnrealFrameRate'));
    assert(profile.FrameRate==0 || info.RenderSchedulingVersion==1, ...
        'FlightHUD:RenderRuntimeMismatch', ...
        ['Rendering frame-rate selection requires the matching render-scheduling ' ...
        'runtime. Install that complete bundle or select Every update.']);
end
% Do not silently run a new Environment-bus sender against an old HUD binary.
encoders=find_system(visual,'LookUnderMasks','all','FollowLinks','off', ...
    'MatchFilter',@Simulink.match.allVariants,'BlockType','MATLABSystem');
requiredEnvironmentVersion=0;
for encoderIndex=1:numel(encoders)
    encoder=encoders{encoderIndex};
    if strcmp(get_param(encoder,'System'),'FlightHudEnvironmentPacketEncoder')
        requiredEnvironmentVersion=max(requiredEnvironmentVersion,3);
        parameters=get_param(encoder,'DialogParameters');
        if isfield(parameters,'IncludeWindVector') && strcmp(get_param(encoder,'IncludeWindVector'),'on')
            requiredEnvironmentVersion=4;
        end
    end
end
if info.EnvironmentTelemetryVersion<requiredEnvironmentVersion
    error('FlightHUD:RuntimeProtocolMismatch', ...
        'This model requires the Environment HUD v%d runtime. Install the matching runtime bundle before using Unreal Engine.',requiredEnvironmentVersion);
end
setIfDifferent(scene{1},'ProjectName',char(info.Executable));
setIfDifferent(scene{1},'ScenePath',char(info.ScenePath));
end
function setIfDifferent(block,name,value)
if ~strcmp(get_param(block,name),value), set_param(block,name,value); end
end
