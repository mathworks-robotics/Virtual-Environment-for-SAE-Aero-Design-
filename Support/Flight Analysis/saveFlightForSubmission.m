function file = saveFlightForSubmission(runID, options)
%SAVEFLIGHTFORSUBMISSION Save a reviewed submission candidate under Results/.
% Then use prepareSubmission to select it for Mission 01 or Mission 02.
% This does not populate Submission/Flight Data or certify rule compliance.
% EnvironmentFolder is retained for compatibility and cannot relabel a flight.
arguments
    runID {mustBeTextScalar} = ""
    options.Confirm {mustBeMember(options.Confirm,["ask","save","cancel"])} = "ask"
    options.EnvironmentFolder {mustBeTextScalar} = ""
    options.CandidateName (1,1) string = ""
end
file = saveFlightRun('submission',runID,Confirm=options.Confirm, ...
    EnvironmentFolder=options.EnvironmentFolder,CandidateName=options.CandidateName);
end
