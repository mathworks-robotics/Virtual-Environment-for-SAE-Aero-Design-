function file = saveFlightRun(purpose, runID, options)
%SAVEFLIGHTRUN Save an explicitly selected in-memory flight. No automatic writes.
arguments
    purpose {mustBeMember(purpose,["analysis","submission"])}
    runID {mustBeTextScalar} = ""
    options.Confirm {mustBeMember(options.Confirm,["ask","save","cancel"])} = "ask"
    options.EnvironmentFolder {mustBeTextScalar} = ""
    options.CandidateName (1,1) string = ""
end
file = "";
project = matlab.project.rootProject;
expectedRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
if isempty(project) || ~strcmpi(project.RootFolder,expectedRoot)
    error('FlightRecord:ProjectNotOpen','Open Virtual_Environment.prj before saving flight data.');
end
record = flightRunSession('get',runID);
if options.Confirm == "cancel", return; end
filename=flightCandidateFilename(string(record.RunID),options.CandidateName);
if record.DataStatus ~= "Available"
    error('FlightRecord:NoTelemetry','This attempt has no usable flight telemetry to save.');
end
if purpose == "submission"
    folder = string(record.Configuration.SubmissionEnvironment);
    requested = string(options.EnvironmentFolder);
    if strlength(folder)>0 && strlength(requested)>0 && folder~=requested
        error('FlightRecord:EnvironmentMismatch', ...
            'This flight used %s; it cannot be relabeled as %s.',folder,requested);
    end
    if strlength(folder)==0, folder = requested; end
    if strlength(folder)==0
        error('FlightRecord:EnvironmentRequired', ...
            ['This environment has no automatic submission category. ' ...
            'Specify EnvironmentFolder="Custom" (or another descriptive folder).']);
    end
    if isempty(regexp(folder,'^[A-Za-z][A-Za-z0-9_-]{0,63}$','once'))
        error('FlightRecord:InvalidFolder', ...
            'Use a simple environment folder name, not a path.');
    end
    % Retain every candidate under Results. Only explicit mission import in
    % the submission app writes the two canonical Submission/Flight Data files.
    relativeFolder = "Results";
else
    relativeFolder = "Results";
end
selection = record.Configuration.Competition;
competitionText = "Not selected";
if isfield(selection,'Name'), competitionText = string(selection.Name); end
if isfield(selection,'Class'), competitionText = competitionText+" / "+string(selection.Class); end
preview = sprintf(['Run: %s\nEnvironment: %s\nCompetition/class: %s\nFlight status: %s\n' ...
    'Design validation: %s\nDestination: %s\n\n' ...
    'Saving preserves the recorded status; it does not certify rule compliance.'], ...
    record.RunID,record.Configuration.Environment.Name,competitionText,record.Analysis.Status, ...
    record.Configuration.DesignValidation.OverallStatus,relativeFolder+"/"+filename);
fprintf('\n%s\n',preview);
if options.Confirm == "ask"
    if ~WorkflowSupportInternal.LocalRuntime.hasDesktop
        error('FlightRecord:ConfirmationRequired', ...
            'Review the summary, then explicitly specify Confirm="save".');
    end
    answer = questdlg(preview,'Save Selected Flight','Save','Cancel','Cancel');
    if ~strcmp(answer,'Save'), return; end
end
destination = fullfile(project.RootFolder,relativeFolder);
% Reject path redirection outside this project before creating any files.
root = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(project.RootFolder)));
resolved = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(destination)));
if ~startsWith(lower(resolved),lower(root+filesep))
    error('FlightRecord:OutsideProject','Save destination must remain inside this project.');
end
if ~isfolder(destination), mkdir(destination); end
record.SavePurpose = string(purpose);
record.SavedForSubmission = purpose == "submission";
record.SavedUTC = string(datetime('now','TimeZone','UTC'));
record.SubmissionDirectory = string(relativeFolder);
file = fullfile(destination,filename);
if isfile(file)
    error('FlightRecord:AlreadySaved', ...
        'This run is already saved here. Existing data was not overwritten: %s',file);
end
flightRecord = record;
% Write to a unique staging file; only publish a complete MAT file.
temporary = string(tempname(destination))+".mat";
save(temporary,'flightRecord','-v7.3');
if isfile(file)
    error('FlightRecord:AlreadySaved', ...
        'Destination appeared during save. Staged data remains at %s.',temporary);
end
try
    WorkflowSupportInternal.LocalRuntime.moveNew(temporary,file);
catch exception
    error('FlightRecord:SaveFailed','Save not published: %s. Staged file: %s',exception.message,temporary);
end
fprintf('Flight saved: %s\n',file);
end
