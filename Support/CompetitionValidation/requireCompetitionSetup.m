function receipt = requireCompetitionSetup(name)
%REQUIRECOMPETITIONSETUP Prevent validation against another setup competition.
arguments
    name {mustBeTextScalar}
end
competitionValidationFile(name);
receipt = requireAircraftSetup;
end
