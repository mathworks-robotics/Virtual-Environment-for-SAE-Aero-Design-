function varargout=checkFlightHudRuntime(options)
%CHECKFLIGHTHUDRUNTIME Check/install the matching Unreal viewer from SharePoint.
% Startup downloads only an absent/empty runtime on interactive Windows MATLAB.
% Mode="check" never downloads. Mode="install" explicitly retries a failed setup.
% Existing nonempty installations are never overwritten. No workspace aliases.
% Mode="details" shows the last report without downloading or changing files.
arguments
    options.Mode (1,1) string {mustBeMember(options.Mode,["check","startup","install","details"])} = "check"
    options.VerifyHashes (1,1) logical = false
end
persistent attempted lastReport
if options.Mode=="details"
    if isempty(lastReport)
        fprintf('Virtual Environment: no runtime setup report yet. Run checkFlightHudRuntime.\n');
    else
        fprintf('%s\n',lastReport.Message);
    end
    if nargout>0, varargout{1}=lastReport; end
    return
end
if isempty(attempted), attempted=strings(0,1); end
report=struct('Ready',false,'Status',"NotChecked",'Message',"",'Runtime',struct, ...
    'Version',"",'ErrorID',"");
try
    identity=virtualEnvironmentProjectInfo;
    project=matlab.project.rootProject;
    assert(~isempty(project) && strcmpi(string(project.RootFolder),identity.RootFolder), ...
        'FlightHUD:ProjectRequired','Open Virtual_Environment.prj before checking its Unreal runtime.');
    if ~ispc
        report.Status="NotApplicable";
        report.Message="The Unreal runtime is Windows-only; use 3D Animation on this platform.";
    else
        [files,manifest]=flightHudRuntimeFiles;
        report.Version=string(manifest.RuntimeVersion);
        try
            report.Runtime=flightHudRuntimeInfo(VerifyHashes=options.VerifyHashes);
            report.Ready=true; report.Status="Available";
            report.Message="Unreal visualization runtime is available ("+string(manifest.RuntimeVersion)+").";
        catch exception
            if ~ismember(string(exception.identifier),["FlightHUD:MissingRuntime","FlightHUD:RuntimeChanged"])
                rethrow(exception);
            end
            report.Status="Missing";
            target=fullfile(identity.RootFolder,'Support','Visualization','UEVisualization');
            if isfolder(target)
                entries=dir(target);
                if isempty(entries(~ismember({entries.name},{'.','..'})))
                    report.Status="Empty";
                else
                    report.Status="NeedsRepair";
                end
            elseif isfile(target)
                report.Status="NeedsRepair";
            end
            report.Message=string(exception.message);
        end
        isBatch=batchStartupOptionUsed || ~WorkflowSupportInternal.LocalRuntime.hasDesktop;
        key=identity.RootFolder+"|"+string(manifest.RuntimeVersion);
        canDownload=WorkflowSupportInternal.FlightHudInstaller.shouldDownload(options.Mode,true,isBatch,report.Status);
        if options.Mode=="startup" && any(attempted==key), canDownload=false; end
        if canDownload
            attempted(end+1,1)=key;
            source=readstruct(fullfile(fileparts(mfilename('fullpath')),'flightHudRuntimeDownloadSource.json'));
            assert(string(source.RuntimeVersion)==string(manifest.RuntimeVersion), ...
                'FlightHUD:DownloadVersion', ...
                'The configured download is %s; this project requires %s. Update the download source to the matching hosted UEVisualization bundle.', ...
                string(source.RuntimeVersion),string(manifest.RuntimeVersion));
            client=WorkflowSupportInternal.SharePointRuntimeClient(source);
            disposeClient=onCleanup(@()delete(client));
            progressFigure=[];
            if ~isBatch
                progressFigure=waitbar(0,'Connecting to the public runtime download...', ...
                    'Name','Virtual Environment - Unreal runtime', ...
                    'CreateCancelBtn',@(button,event)setappdata(ancestor(button,'figure'),'CancelRequested',true));
                setappdata(progressFigure,'CancelRequested',false);
                set(progressFigure,'CloseRequestFcn',@(window,event)setappdata(window,'CancelRequested',true));
            end
            closeProgress=onCleanup(@()closeDownloadProgress(progressFigure));
            fprintf('Virtual Environment - Unreal runtime %s: downloading (%.0f MB)...\n', ...
                report.Version,sum([manifest.Files.Bytes])/1e6);
            WorkflowSupportInternal.FlightHudInstaller.install(identity.RootFolder,manifest, ...
                @(relative,file,bytes,progress)client.download(relative,file,bytes,progress), ...
                @(fraction,message)updateDownloadProgress(progressFigure,fraction,message));
            report.Runtime=flightHudRuntimeInfo(VerifyHashes=true);
            report.Ready=true; report.Status="Installed";
            report.Message="Unreal runtime downloaded, installed and hash-verified.";
            clear closeProgress disposeClient
        end
        if report.Ready && options.Mode~="check"
            for index=1:numel(files), addFile(project,char(files(index))); end
        elseif ~report.Ready
            report.Message=report.Message+newline+ ...
                "Project remains usable with 3D Animation. Retry with checkFlightHudRuntime(Mode=""install"").";
            if report.Status=="NeedsRepair"
                report.Message=report.Message+newline+ ...
                    "Existing runtime files were preserved. Back up the entire UEVisualization folder before retrying into an empty destination.";
            end
        end
    end
catch exception
    report.Ready=false;
    report.Status="Failed";
    report.ErrorID=string(exception.identifier);
    if strcmp(exception.identifier,'FlightHUD:DownloadCancelled'), report.Status="Cancelled"; end
    report.Message=string(exception.message)+newline+ ...
        "Unreal setup did not finish. No existing runtime was overwritten. The project can use 3D Animation; retry with checkFlightHudRuntime(Mode=""install"").";
end
fprintf('%s\n',WorkflowSupportInternal.FlightHudInstaller.summary(report));
lastReport=report;
if nargout>0, varargout{1}=report; end
end

function updateDownloadProgress(window,fraction,message)
persistent lastPrint lastPercent
if isempty(lastPrint) || fraction==0, lastPrint=tic; lastPercent=0; end
if ~isempty(window)
    assert(isgraphics(window) && ~getappdata(window,'CancelRequested'), ...
        'FlightHUD:DownloadCancelled','Runtime download cancelled.');
    waitbar(max(0,min(1,fraction)),window,char(message));
    drawnow limitrate;
elseif toc(lastPrint)>5 && floor(100*fraction)>=lastPercent+10
    lastPercent=floor(100*fraction);
    fprintf('  Unreal runtime: %d%% downloaded.\n',lastPercent);
    lastPrint=tic;
end
end
function closeDownloadProgress(window)
if ~isempty(window) && isgraphics(window), delete(window); end
end
