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
% A layout mismatch must surface before startup decides to download the viewer.
WorkflowSupportInternal.FlightHudInstaller.verifyLayout(identity.RootFolder,manifest);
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
info=struct('Version',string(manifest.RuntimeVersion), ...
    'Executable',fullfile(identity.RootFolder,string(manifest.Executable)), ...
    'ScenePath',string(manifest.ScenePath),'Files',files, ...
    'Bytes',sum([manifest.Files.Bytes]),'HashesVerified',options.VerifyHashes, ...
    'StaticAirfieldIncluded',manifest.StaticAirfield.Included, ...
    'DistributionLayoutVersion',manifest.DistributionLayoutVersion, ...
    'LayoutContractVersion',manifest.StaticAirfield.LayoutContractVersion);
info.EnvironmentTelemetryVersion=0;
info.RenderSchedulingVersion=0;
if isfield(manifest,'RenderSchedulingVersion')
    info.RenderSchedulingVersion=manifest.RenderSchedulingVersion;
end
if isfield(manifest,'EnvironmentTelemetryVersion')
    info.EnvironmentTelemetryVersion=manifest.EnvironmentTelemetryVersion;
end
end
