function expected = submissionMissionEnvironment(mission,event,record)
%SUBMISSIONMISSIONENVIRONMENT Require the recorded preset, never a filename label.
arguments
    mission (1,1) double {mustBeMember(mission,[1,2])}
    event (1,1) string
    record (1,1) struct = struct
end
if mission==1
    expected="Sea Level Standard (1.0x)";
elseif event=="East"
    expected="Aero Design East FL - Lakeland (1.2x)";
elseif event=="West"
    expected="Aero Design West - Van Nuys CA (1.1x)";
else
    error('Submission:EventRequired','Select East or West before choosing Mission 02.');
end
if isempty(fieldnames(record)), return; end
actual="Unknown";
if isfield(record,'Configuration') && isfield(record.Configuration,'EnvironmentSelection')
    actual=string(record.Configuration.EnvironmentSelection);
end
if ~isscalar(actual) || ismissing(actual) || actual~=expected
    error('Submission:MissionEnvironment', ...
        'Mission %02d requires the recorded preset "%s". Selected flight: "%s". Choose the matching flight; do not rename its environment.', ...
        mission,expected,join(actual,", "));
end
% Cross-check the resolved snapshot as well as its preset selection.
selection=find(strcmp(expected,EnvironmentMask.presetOptions),1)-1;
requiredFolder=["SeaLevelStandard","SAE_West","SAE_East"];
if ~isfield(record.Configuration,'SubmissionEnvironment') || ...
        string(record.Configuration.SubmissionEnvironment)~=requiredFolder(selection)
    error('Submission:MissionEnvironment','Recorded environment metadata is inconsistent or missing.');
end
end
