function profile = flightRenderProfile(quality,renderScale,frameRate)
%FLIGHTRENDERPROFILE Resolve viewer settings; never changes simulation timing.
%   PROFILE = FLIGHTRENDERPROFILE(QUALITY,RENDERSCALE,FRAMERATE) accepts the
%   choices in the Visualizations mask. Window size is managed by the viewer.
%   Preset values are owned here only.
arguments
    quality {mustBeTextScalar} = 'Lightweight'
    renderScale {mustBeTextScalar} = 'Preset'
    frameRate {mustBeTextScalar} = 'Preset'
end
switch string(quality)
    case "Lightweight"
        engineQuality = "low"; scale = 75; fps = 30; texturePool = 400;
    case "Balanced"
        engineQuality = "medium"; scale = 100; fps = 50; texturePool = 700;
    case "High"
        engineQuality = "high"; scale = 100; fps = 50; texturePool = 1000;
    otherwise
        error('FlightRendering:Quality','Select Lightweight, Balanced or High.');
end
switch string(renderScale)
    case "Preset"
    case "50%"
        scale = 50;
    case "75%"
        scale = 75;
    case "100%"
        scale = 100;
    otherwise
        error('FlightRendering:RenderScale','Select Preset, 50%%, 75%% or 100%%.');
end
switch string(frameRate)
    case "Preset"
    case {"15 FPS","20 FPS","25 FPS","30 FPS","50 FPS"}
        fps = sscanf(char(frameRate),'%d',1);
    case "Every update"
        fps = 0;
    otherwise
        error('FlightRendering:FrameRate','Select Preset, a listed FPS target, or Every update.');
end
profile = struct('Quality',string(quality),'EngineQuality',engineQuality, ...
    'RenderScalePercent',scale,'FrameRate',fps, ...
    'TexturePoolMB',texturePool);
end
