function receipt = requireAircraftSetup(setupFile)
%requireAircraftSetup - Require a completed aircraft setup for this project
%   RECEIPT = requireAircraftSetup returns the completed setup receipt.
%   Pending or missing setup cannot reuse previously loaded aircraft data.
%   requireAircraftSetup(FILE) additionally requires that setup source.
arguments
    setupFile {mustBeTextScalar} = ""
end

receipt=aircraftSetupSession('get');
if isempty(fieldnames(receipt)) || (isfield(receipt,'Pending') && receipt.Pending)
    error('AircraftSetup:RunSetupFirst', ...
        'Save and run the complete Excel or DATCOM setup before validation.');
end
if strlength(string(setupFile))>0 && ...
        (~isfield(receipt,'File') || receipt.File~=submissionRelativePath(setupFile))
    error('AircraftSetup:SourceMismatch','Run the complete selected setup file before rerunning its final section.');
end
if isfield(receipt,'Competition') && strlength(receipt.Competition)>0 && ...
        ~strcmpi(receipt.Competition,"SAE AERO DESIGN")
    error('AircraftSetup:CompetitionMismatch', ...
        'This project validates SAE AERO DESIGN, but the completed setup selected %s. Save and rerun setup first.', ...
        receipt.Competition);
end
end
