function info=flightHudRuntimeInfo(options)
%FLIGHTHUDRUNTIMEINFO Resolve and verify the bundled Windows flight HUD.
% No installer, network access, environment changes or workspace variables.
% Use VerifyHashes=true for release integrity verification. Every normal
% launch checks presence/size; changed or missing payloads never auto-download.
arguments
    options.Root (1,1) string = string(fileparts(fileparts(fileparts(mfilename('fullpath')))))
    options.VerifyHashes (1,1) logical = false
end
identity=virtualEnvironmentProjectInfo(options.Root);
[files,manifest]=flightHudRuntimeFiles;
for k=1:numel(files)
    file=fullfile(identity.RootFolder,files(k));
    if ~isfile(file)
        error('FlightHUD:MissingRuntime', ...
            ['Packaged HUD file is missing: %s. Extract the complete Windows release ' ...
            'into the project, retaining Support/Visualization/UEVisualization/AutoVrtlEnv.exe and its AutoVrtlEnv/Engine folders. ' ...
            'A source-only checkout does not include the executable. ' ...
            'You can use 3D Animation without this payload.'],files(k));
    end
    % Reuse the project's ordinary-file and junction protection.
    WorkflowSupportInternal.packageRelativeFile(identity.RootFolder,files(k));
    details=dir(file);
    changed=details.bytes~=manifest.Files(k).Bytes;
    if options.VerifyHashes
        entry=WorkflowSupportInternal.packageFileInfo(identity.RootFolder,files(k));
        changed=changed || entry.SHA256~=string(manifest.Files(k).SHA256);
    end
    if changed
        error('FlightHUD:RuntimeChanged', ...
            'Packaged HUD file does not match the release manifest: %s. Re-extract the matching release.',files(k));
    end
end
staticAirfieldIncluded=isfield(manifest,'StaticAirfield') && ...
    isequal(manifest.StaticAirfield.Included,true);
assert(staticAirfieldIncluded && isfield(manifest.StaticAirfield,'LayoutContractVersion') && ...
    isequal(manifest.StaticAirfield.LayoutContractVersion,2), ...
    'FlightHUD:SceneContractVersion', ...
    'Install the matching EXE-only core/runtime release; a baked airfield with layout contract 2 is required.');
if staticAirfieldIncluded
    % The baked world and MATLAB navigation must describe the same airfield.
    % The exact shared geometry definition is checked on every launch. The EXE
    % owns the baked meshes/textures; no authoring/fallback files are required.
    expected="Support/Visualization/Scene/challenge2027Layout.m";
    sources=manifest.StaticAirfield.SourceInputs;
    sourcePaths=string({sources.Path}).';
    assert(isequal(sort(sourcePaths),sort(expected)), ...
        'FlightHUD:SceneManifest','Baked scene source manifest is incomplete or invalid.');
    for k=1:numel(sources)
        if ~isfile(fullfile(identity.RootFolder,sourcePaths(k)))
            error('FlightHUD:SceneChanged', ...
                'Baked airfield source is missing: %s. Restore the matching release assets.',sourcePaths(k));
        end
        entry=WorkflowSupportInternal.packageFileInfo(identity.RootFolder,sourcePaths(k));
        if entry.SHA256~=string(sources(k).SHA256)
            error('FlightHUD:SceneChanged', ...
                ['Baked airfield does not match %s. Restore the matching release assets ' ...
                'or obtain a reviewed matching executable after layout changes.'],sourcePaths(k));
        end
    end
end
info=struct('Version',string(manifest.RuntimeVersion), ...
    'Executable',fullfile(identity.RootFolder,string(manifest.Executable)), ...
    'ScenePath',string(manifest.ScenePath),'Files',files, ...
    'Bytes',sum([manifest.Files.Bytes]),'HashesVerified',options.VerifyHashes, ...
    'StaticAirfieldIncluded',staticAirfieldIncluded, ...
    'DistributionLayoutVersion',manifest.DistributionLayoutVersion, ...
    'LayoutContractVersion',manifest.StaticAirfield.LayoutContractVersion);
info.EnvironmentTelemetryVersion=0;
if isfield(manifest,'EnvironmentTelemetryVersion')
    info.EnvironmentTelemetryVersion=manifest.EnvironmentTelemetryVersion;
end
end
