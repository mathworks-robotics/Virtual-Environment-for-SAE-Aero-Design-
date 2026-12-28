function record = readSubmissionCandidate(file)
%READSUBMISSIONCANDIDATE Read a trusted saved analysis or submission recording.
% Does not change its original RunID, purpose, directory, telemetry or snapshot.
arguments
    file (1,1) string
end
file=WorkflowSupportInternal.submissionSourceFile(file);
[~,~,extension]=fileparts(file);
if ~strcmpi(extension,'.mat'), error('Submission:InvalidFlightFile','Select a saved flight MAT file.'); end
loaded=load(file,'flightRecord');
valid=false;
try
    record=loaded.flightRecord;
    valid=isstruct(record) && isscalar(record) && isequal(record.SchemaVersion,1) && ...
        isscalar(string(record.RunID)) && ~isempty(regexp(string(record.RunID),'^[A-Za-z0-9_-]{1,128}$','once')) && ...
        ismember(string(record.SavePurpose),["analysis","submission"]) && ...
        isequal(record.SavedForSubmission,string(record.SavePurpose)=="submission") && ...
        string(record.DataStatus)=="Available" && istable(record.FlightData) && ~isempty(record.FlightData) && ...
        isscalar(string(record.Analysis.Status)) && isscalar(record.Configuration) && ...
        isscalar(string(record.Configuration.DesignValidation.OverallStatus));
catch
    % Incomplete/legacy recordings are not reconstructed from current workspace data.
end
if ~valid
    error('Submission:InvalidFlightRecord', ...
        'Select a complete saved flightRecord MAT file from Save Flight for Analysis or Submission.');
end
end
