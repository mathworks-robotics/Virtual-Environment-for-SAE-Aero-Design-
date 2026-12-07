function preview = inspectSubmissionMission(info,mission,file)
%INSPECTSUBMISSIONMISSION Preview an explicit candidate; writes nothing.
arguments
    info (1,1) struct
    mission (1,1) double {mustBeMember(mission,[1,2])}
    file (1,1) string
end
info=WorkflowSupportInternal.normalizeSubmissionInfo(info);
[source,hash]=WorkflowSupportInternal.submissionSourceFile(file);
record=readSubmissionCandidate(source);
submissionMissionEnvironment(mission,info.Competition.Event,record);
if strlength(info.Configuration.File)==0
    error('Submission:SetupRequired','Select the validated aircraft setup before choosing a mission.');
end
configuration=loadAircraftConfiguration(info.Configuration.File);
match=compareFlightConfiguration(configuration,record);
if match.Status~="Match", error('Submission:FlightConfigurationMismatch','%s',strjoin(match.Reasons,' ')); end
modelHash=submissionFileHash("Simulation/FlightSimualtion.slx");
if ~isfield(record.Configuration,'Model') || ~isfield(record.Configuration.Model,'FileSHA256') || ...
        string(record.Configuration.Model.FileSHA256)~=modelHash
    error('Submission:ModelChanged','Saved simulation model differs from the model recorded in this flight.');
end
paths=submissionAssetPaths;
otherFile=paths.MissionFiles(3-mission);
other=info.Flights(string({info.Flights.File})==otherFile);
if ~isempty(other) && any(string({other.RunID})==string(record.RunID))
    error('Submission:DuplicateMission','Select two different recorded runs for the two missions.');
end
destination=fullfile(WorkflowSupportInternal.packageProjectRoot,paths.MissionFiles(mission));
destinationHash="";
if isfile(destination), destinationHash=submissionFileHash(paths.MissionFiles(mission)); end
[~,name,extension]=fileparts(source);
preview=struct('Source',source,'SourceName',name+extension,'SHA256',hash, ...
    'File',paths.MissionFiles(mission),'DestinationSHA256',destinationHash, ...
    'RunID',string(record.RunID),'Summary',submissionFlightSummary(record,name+extension));
end
