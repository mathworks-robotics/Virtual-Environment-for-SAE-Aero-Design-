function [report, configuration, preparedAircraft, preparedCompetition] = reportCompetitionValidation(aircraft, competition)
%REPORTCOMPETITIONVALIDATION Compatibility validate/save/report entry point.
% New orchestration calls completeAircraftValidation and showAircraftValidation
% explicitly. The historical signature and automatic persistence are retained.
arguments
    aircraft (1,1) struct
    competition (1,1) struct
end
configuration = completeAircraftValidation(aircraft,competition);
report = showAircraftValidation(configuration,aircraft);
preparedAircraft = configuration.Aircraft;
preparedCompetition = configuration.Competition;
end
