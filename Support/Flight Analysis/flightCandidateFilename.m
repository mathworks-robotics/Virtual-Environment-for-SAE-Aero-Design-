function filename = flightCandidateFilename(runID,candidateName)
%FLIGHTCANDIDATEFILENAME Portable MAT filename; never changes embedded RunID.
arguments
    runID (1,1) string
    candidateName (1,1) string = ""
end
if isempty(regexp(runID,'^[A-Za-z0-9_-]{1,128}$','once')) || ...
        ~isempty(regexpi(runID,'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$','once'))
    error('FlightRecord:InvalidRunID','The selected run has an invalid file identifier.');
end
if candidateName=="", filename=runID+".mat"; return; end
name=candidateName;
if endsWith(lower(name),'.mat'), name=extractBefore(name,strlength(name)-3); end
if isempty(regexp(name,'^[A-Za-z0-9][A-Za-z0-9_-]{0,95}$','once')) || ...
        ~isempty(regexpi(name,'^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$','once'))
    error('FlightRecord:InvalidCandidateName', ...
        ['Use 1-96 letters, numbers, underscores or hyphens, starting with a letter or number. ' ...
        'An optional .mat extension is allowed. Do not use paths, spaces or reserved names such as CON.']);
end
filename=name+".mat";
end
