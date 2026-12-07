function file = saveFlightForAnalysis(runID, options)
%SAVEFLIGHTFORANALYSIS Explicitly save a reviewed flight under Results/.
% saveFlightForAnalysis saves the latest run after confirmation.
% saveFlightForAnalysis(runID,Confirm="save") explicitly confirms a selected run.
% CandidateName="SeaLevel_Attempt03" changes only the saved MAT filename.
arguments
    runID {mustBeTextScalar} = ""
    options.Confirm {mustBeMember(options.Confirm,["ask","save","cancel"])} = "ask"
    options.CandidateName (1,1) string = ""
end
file = saveFlightRun('analysis',runID,Confirm=options.Confirm,CandidateName=options.CandidateName);
end
