function file = exportFlightLog(source,options)
%EXPORTFLIGHTLOG Save a mapped Flight Log Analyzer MAT file, not a submission.
% file=exportFlightLog(runOrFile,Confirm="export") uses Results/FlightLogs.
% File optionally selects a new MAT filename within Results. Relative paths
% are project-relative. Existing files and original recordings are never replaced.
% Reload using openFlightLogAnalyzer(file), then Import > From Workspace.
% The MAT file is custom log data, NOT an app-native Open Session file.
arguments
    source = []
    options.File (1,1) string = ""
    options.Confirm (1,1) string {mustBeMember(options.Confirm,["ask","export","cancel"])} = "ask"
end
file="";
if options.Confirm=="cancel", return; end
root=submissionProjectRoot;
[saeFlightLog,saeFlightMapping]=prepareFlightLog(source);
parent=postFlightSourceFile(fullfile(root,'Results'));
assert(startsWith(lower(parent),lower(postFlightSourceFile(root)+filesep)), ...
    'FlightLog:OutsideResults','The Results folder must remain inside this project.');
suggested=fullfile(parent,'FlightLogs',"FlightLog_"+flightCandidateFilename(saeFlightLog.RunID));
target=options.File;
if options.Confirm=="ask"
    assert(WorkflowSupportInternal.LocalRuntime.hasDesktop,'FlightLog:ConfirmationRequired', ...
        'Specify Confirm="export" when no MATLAB desktop is available.');
    if target=="", target=suggested; end
    [name,folder]=uiputfile('*.mat','Export Flight Log Analyzer data (not a submission)',target);
    if isequal(name,0), return; end
    target=fullfile(string(folder),string(name));
elseif target==""
    target=suggested;
end
target=postFlightSourceFile(target);
[folder,~,extension]=fileparts(target);
assert(strcmpi(extension,'.mat'),'FlightLog:FileExtension','Choose a .mat filename.');
assert(startsWith(lower(target),lower(parent+filesep)), ...
    'FlightLog:OutsideResults','Save analyzer exports inside this project''s Results folder.');
assert(~isfile(target) && ~isfolder(target),'FlightLog:FileExists', ...
    'File already exists: %s. Open it or choose a different export filename.',target);
if ~isfolder(folder), mkdir(folder); end
flightLogExport=struct('ExportSchemaVersion',1, ...
    'CreatedUTC',string(datetime('now','TimeZone','UTC')), ...
    'MATLABRelease',string(version('-release')), ...
    'Purpose',"Flight Log Analyzer custom data; not a submission or app session.");
temporary=string(tempname(folder))+".mat";
cleanup=onCleanup(@()removeTemporary(temporary));
save(temporary,'saeFlightLog','saeFlightMapping','flightLogExport','-v7.3');
% Round-trip the actual saved mapping before publishing the file.
[loaded,~]=loadFlightLog(temporary);
assert(loaded.RunID==saeFlightLog.RunID && ...
    isequaln(loaded.Signals,saeFlightLog.Signals), ...
    'FlightLog:ExportVerification','Saved signals did not round-trip unchanged.');
WorkflowSupportInternal.LocalRuntime.moveNew(temporary,target);
file=target;
fprintf('Analyzer MAT file: %s\nOriginal run and submission files unchanged.\n',file);
end

function removeTemporary(file)
if isfile(file), delete(file); end
end
