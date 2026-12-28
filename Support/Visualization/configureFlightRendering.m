function profile = configureFlightRendering(world,block)
%CONFIGUREFLIGHTRENDERING Apply viewer-only options before Unreal is launched.
% Called by the existing aircraft actor setup script. No shared AppData INIs,
% physics, scene sample times or flight recording settings are changed.
arguments
    world (1,1) sim3d.World
    block {mustBeTextScalar}
end
visual = char(block);
while ~strcmp(visual,bdroot(visual))
    mask = Simulink.Mask.get(visual);
    if ~isempty(mask) && ~isempty(mask.getParameter('UnrealRenderQuality'))
        break
    end
    visual = get_param(visual,'Parent');
end
assert(~strcmp(visual,bdroot(visual)), 'FlightRendering:MaskContract', ...
    'Render settings must be owned by the enclosing Visualizations mask.');
profile = flightRenderProfile(get_param(visual,'UnrealRenderQuality'), ...
    get_param(visual,'UnrealRenderScale'), ...
    get_param(visual,'UnrealFrameRate'));
% These hidden, public-settable launch properties are version-specific to
% R2026b. Keep this small adapter isolated from preset data and the model.
assert(isprop(world,'AdditionalArgs') && isprop(world,'ExecCmds'), ...
    'FlightRendering:LaunchAPI','This viewer adapter requires MATLAB R2026b.');
% Each project/model owns its viewer preferences; different installations of
% AutoVrtlEnv must not silently change one another's graphics settings.
identity = virtualEnvironmentProjectInfo;
projectRoot = char(identity.RootFolder);
userDir = fullfile(projectRoot,'Work','Visualization',bdroot(visual));
assert(~contains(userDir,'"'), 'FlightRendering:Path','Viewer path contains a quote.');
if ~isfolder(userDir), mkdir(userDir); end
assert(~any(contains(lower(string(world.AdditionalArgs)), ...
    ["-userdir=","-resx=","-resy=","-forceres","-saerenderfps=","-fullscreen","-vsync"]),'all') && ...
    ~any(contains(lower(string(world.ExecCmds)), ...
    ["r.screenpercentage","t.maxfps","r.vsync","r.streaming.poolsize"]),'all'), ...
    'FlightRendering:LaunchConflict', ...
    'The scene already supplies launch overrides. Resolve them before applying a render preset.');
world.GraphicsQuality = profile.EngineQuality;
world.AdditionalArgs = string(world.AdditionalArgs) + " " + ...
    sprintf('-UserDir="%s" -windowed -NoVSync -SAERenderFPS=%d', ...
    userDir,profile.FrameRate);
% Do not force dimensions: resizing/maximizing the viewer sets its resolution.
% Console priority retains the user's render scale when scalability is applied.
% Screen percentage lowers 3D rendering cost while retaining full-size HUD text.
% Disable frame caps/VSync: synchronous 50 Hz exchange must not be throttled.
world.ExecCmds = [string(world.ExecCmds), ...
    sprintf('r.ScreenPercentage %d',profile.RenderScalePercent), ...
    sprintf('r.Streaming.PoolSize %d',profile.TexturePoolMB),"r.VSync 0","t.MaxFPS 0"];
end
