function record = readSubmissionFlight(file)
%READSUBMISSIONFLIGHT Read a trusted, explicitly saved local flight MAT file.
% File selection never runs MATLAB scripts or imports arbitrary SDI data.
arguments
    file {mustBeTextScalar}
end
root = WorkflowSupportInternal.packageProjectRoot;
file = WorkflowSupportInternal.packageRelativeFile(root,file);
paths=submissionAssetPaths;
if ismember(file,paths.MissionFiles) || startsWith(file,"Results/")
    % These are byte-preserved copies. The receipt in the draft records the
    % explicit promotion; embedded source purpose/directory/RunID stay original.
    record=readSubmissionCandidate(fullfile(root,file));
    return
end
if isempty(regexp(file,'^Submission/[A-Za-z][A-Za-z0-9_-]{0,63}/[A-Za-z0-9_-]{1,128}\.mat$','once'))
    error('ProjectPackage:InvalidFlightPath','Select a saved MAT file in Submission/<environment>/.');
end
loaded = load(fullfile(root,file),'flightRecord');
valid = false;
try
    record = loaded.flightRecord;
    [folder,name] = fileparts(file);
    valid = isstruct(record) && isscalar(record) && record.SchemaVersion==1 && ...
        isequal(record.SavedForSubmission,true) && string(record.SavePurpose)=="submission" && ...
        string(record.RunID)==name && replace(string(record.SubmissionDirectory),'\','/')==folder && ...
        string(record.DataStatus)=="Available" && istable(record.FlightData) && ~isempty(record.FlightData) && ...
        isscalar(string(record.Analysis.Status)) && ...
        isscalar(string(record.Configuration.DesignValidation.OverallStatus));
catch
    % Incomplete/legacy recordings are not upgraded or relabeled implicitly.
end
if ~valid
    error('ProjectPackage:InvalidFlightRecord','Not a supported saved-for-submission flight: %s',file);
end
end
