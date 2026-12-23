function flightAnalysisActions
submissionProjectRoot;
% Recover captured stopped runs before building the session-run selection.
% Normal completed runs are untouched; no candidate files are saved.
finalizePendingFlightRuns;
choice=questdlg(['Review/export an original full flight recording, or reopen saved analyzer data. ' ...
    'To regenerate an older incomplete export, choose Review / export run and the original recording.'], ...
    'Flight Analysis Report','Review / export run','Open exported log','Cancel','Review / export run');
if strcmp(choice,'Review / export run')
    reviewSelectedFlights(Export=false,ShowPlots=false,FlightLog="ask");
elseif strcmp(choice,'Open exported log')
    openFlightLogAnalyzer(SelectFile=true);
end
end
