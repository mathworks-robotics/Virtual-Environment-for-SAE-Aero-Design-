classdef FlightHudInstaller
    % Transactional runtime-only installation; no executable is ever launched.
    methods (Static)
        function lines=summary(report)
            label="Virtual Environment - Unreal runtime";
            if report.Version~="", label=label+" "+report.Version; end
            retry="Run checkFlightHudRuntime(Mode=""install"") in interactive Windows MATLAB.";
            switch string(report.Status)
                case "Available"
                    lines=label+": ready.";
                    return
                case "Installed"
                    lines=label+": installed and verified.";
                    return
                case "NotApplicable"
                    lines=label+": Windows only. Use 3D Animation.";
                    return
                case "NeedsRepair"
                    outcome="repair needed";
                    action="Back up and move Support/Visualization/UEVisualization out of the project, then retry.";
                case {"Missing","Empty"}
                    outcome="not installed";
                    action="Retry below to download the matching runtime.";
                case "Cancelled"
                    outcome="download cancelled";
                    action="Retry below when ready.";
                otherwise
                    outcome="setup incomplete";
                    switch string(report.ErrorID)
                        case "FlightHUD:ProjectRequired"
                            action="Open Virtual_Environment.prj, then retry.";
                        case "FlightHUD:SceneChanged"
                            action="Restore Support/Visualization/Scene/challenge2027Layout.m from the matching project release, then retry.";
                        case {"FlightHUD:DownloadVersion","FlightHUD:DownloadedFileChanged","FlightHUD:DownloadSize"}
                            action="Get the matching project/runtime release from the project maintainer.";
                        case {"FlightHUD:DownloadHTTP","FlightHUD:DownloadNotFile","FlightHUD:DownloadTimeout","FlightHUD:DownloadRedirect"}
                            action="Check your internet connection and shared-folder access, then retry.";
                        case "FlightHUD:InstallDiskSpace"
                            action="Free disk space for the runtime, then retry.";
                        case "FlightHUD:ExistingRuntime"
                            action="Back up and move Support/Visualization/UEVisualization out of the project, then retry.";
                        otherwise
                            action="Retry below; see details if setup still fails.";
                    end
            end
            lines=[label+": "+outcome+".";"  Action: "+action;"  Retry: "+retry];
            if report.Status=="Failed"
                lines(end+1)="  Details: checkFlightHudRuntime(Mode=""details"")";
            end
        end

        function yes=shouldDownload(mode,isWindows,isBatch,status)
            yes=isWindows && any(string(status)==["Missing","Empty"]) && ...
                (string(mode)=="install" || (string(mode)=="startup" && ~isBatch));
        end

        function verifyLayout(root,manifest)
            assert(isfield(manifest,'StaticAirfield') && ...
                isfield(manifest.StaticAirfield,'Included') && isequal(manifest.StaticAirfield.Included,true) && ...
                isfield(manifest.StaticAirfield,'LayoutContractVersion') && isequal(manifest.StaticAirfield.LayoutContractVersion,2), ...
                'FlightHUD:SceneContractVersion','A baked airfield with layout contract 2 is required.');
            layout="Support/Visualization/Scene/challenge2027Layout.m";
            source=manifest.StaticAirfield.SourceInputs;
            assert(isscalar(source) && string(source.Path)==layout, ...
                'FlightHUD:SceneManifest','Baked scene source manifest is incomplete or invalid.');
            assert(isfile(fullfile(root,layout)),'FlightHUD:SceneChanged','Baked airfield source is missing: %s.',layout);
            file=WorkflowSupportInternal.packageRelativeFile(root,layout);
            absolute=fullfile(root,file);
            details=dir(absolute);
            [fid,message]=fopen(absolute,'rb');
            assert(fid>=0,'FlightHUD:SceneRead','Cannot open %s: %s',layout,message);
            closer=onCleanup(@()fclose(fid));
            bytes=fread(fid,Inf,'*uint8');
            assert(numel(bytes)==details.bytes,'FlightHUD:SceneRead','Could not read all bytes of %s.',layout);

            % Git can expand every LF to CRLF on Windows. Reverse only that
            % exact transformation, retaining all other bytes (including a BOM).
            returns=find(bytes==13);
            if ~isempty(returns) && isequal(returns+1,find(bytes==10))
                bytes(returns)=[];
            end
            digest=WorkflowSupportInternal.Sha256;
            digest.update(bytes);
            hash=lower(string(reshape(dec2hex(digest.digest(),2).',1,[])));
            assert(hash==string(source.SHA256),'FlightHUD:SceneChanged', ...
                'Baked airfield does not match %s. Restore the layout from the matching project release.',layout);
        end

        function result=install(root,manifest,fetch,progress)
            arguments
                root (1,1) string
                manifest (1,1) struct
                fetch (1,1) function_handle
                progress (1,1) function_handle = @(fraction,message)[]
            end
            prefix="Support/Visualization/UEVisualization/";
            files=string({manifest.Files.Path}).';
            lengths=[manifest.Files.Bytes].';
            hashes=string({manifest.Files.SHA256}).';
            assert(~isempty(files) && numel(unique(lower(files)))==numel(files) && ...
                all(startsWith(files,prefix)) && ...
                ~any(contains(files,["..","\",":","?","*","//"])) && ...
                all(endsWith(files,"/")==false) && all(isfinite(lengths) & lengths>=0 & lengths==fix(lengths)) && ...
                all(~cellfun(@isempty,regexp(cellstr(hashes),'^[a-fA-F0-9]{64}$','once'))), ...
                'FlightHUD:InstallManifest','Invalid runtime installation manifest.');
            root=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(root)));
            assert(isfolder(root),'FlightHUD:InstallRoot','Installation root does not exist.');
            target=fullfile(root,'Support','Visualization','UEVisualization');
            WorkflowSupportInternal.LocalRuntime.canonicalPath(char(target));
            assert(~isfile(target) && (~isfolder(target) || folderEmpty(target)), ...
                'FlightHUD:ExistingRuntime','An existing runtime was preserved. Move it to a backup folder before explicitly retrying installation.');
            work=fullfile(root,'Work','RuntimeDownloads');
            WorkflowSupportInternal.LocalRuntime.canonicalPath(char(work));
            if ~isfolder(work), mkdir(work); end
            lock=fullfile(work,'UEVisualization.install.lock');
            assert(WorkflowSupportInternal.LocalRuntime.createLock(lock), ...
                'FlightHUD:InstallBusy','Another runtime installation may be active. Inspect Work/RuntimeDownloads before retrying.');
            unlock=onCleanup(@()deleteOwnedLock(lock));
            stage=fullfile(work,"Install_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-'));
            assert(WorkflowSupportInternal.LocalRuntime.mkdirNew(stage),'FlightHUD:InstallStage','Cannot create the download staging folder.');
            cleanup=onCleanup(@()removeOwnedStage(stage,work));
            payload=fullfile(stage,'UEVisualization');
            mkdir(payload);
            disk=System.IO.DriveInfo(char(System.IO.Path.GetPathRoot(char(root))));
            assert(double(disk.AvailableFreeSpace)>=sum(lengths)+64*1024*1024, ...
                'FlightHUD:InstallDiskSpace','Insufficient disk space for the runtime and staging reserve.');
            completed=0;
            for index=1:numel(files)
                relative=extractAfter(files(index),strlength(prefix));
                output=fullfile(payload,relative);
                WorkflowSupportInternal.LocalRuntime.canonicalPath(char(output));
                parent=fileparts(output);
                if ~isfolder(parent), mkdir(parent); end
                progress(completed/max(1,sum(lengths)),"Downloading "+relative);
                fetch(relative,output,lengths(index), ...
                    @(received)progress((completed+received)/max(1,sum(lengths)),"Downloading "+relative));
                WorkflowSupportInternal.LocalRuntime.canonicalPath(char(output));
                entry=dir(output);
                assert(isscalar(entry) && ~entry.isdir && entry.bytes==lengths(index) && ...
                    strcmpi(submissionFileHash(output),hashes(index)), ...
                    'FlightHUD:DownloadedFileChanged','Downloaded runtime file failed size/hash verification: %s.',relative);
                completed=completed+lengths(index);
            end
            progress(1,'Installing verified runtime files');
            WorkflowSupportInternal.LocalRuntime.canonicalPath(char(target));
            if isfolder(target)
                assert(folderEmpty(target),'FlightHUD:ExistingRuntime','The destination changed during download; it was not overwritten.');
                rmdir(target); % Empty placeholder only; no contents are removed.
            end
            if ~isfolder(fileparts(target)), mkdir(fileparts(target)); end
            System.IO.Directory.Move(char(payload),char(target)); % No overwrite; same-volume directory publication.
            result=struct('Ready',true,'Status',"Installed",'Version',string(manifest.RuntimeVersion), ...
                'Files',files,'Bytes',completed,'HashesVerified',true,'Folder',target);
        end
    end
end

function yes=folderEmpty(folder)
items=dir(folder);
yes=isempty(items(~ismember({items.name},{'.','..'})));
end
function deleteOwnedLock(file)
WorkflowSupportInternal.LocalRuntime.canonicalPath(char(file));
if isfile(file), delete(file); end
end
function removeOwnedStage(stage,parent)
% Only the fresh per-install staging directory, never the published runtime.
resolved=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(stage)));
assert(fileparts(resolved)==parent && startsWith(string(WorkflowSupportInternal.LocalRuntime.basename(resolved)),"Install_"), ...
    'FlightHUD:InstallCleanup','Refusing to remove an unexpected staging path.');
if isfolder(resolved)
    entries=dir(fullfile(resolved,'**','*'));
    for index=1:numel(entries)
        if ~ismember(entries(index).name,{'.','..'})
            WorkflowSupportInternal.LocalRuntime.canonicalPath(fullfile(entries(index).folder,entries(index).name));
        end
    end
    rmdir(resolved,'s');
end
end
