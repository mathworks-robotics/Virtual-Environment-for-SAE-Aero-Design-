function report = showAircraftValidation(configuration, aircraft)
%showAircraftValidation - Display an already validated aircraft configuration
%   REPORT = showAircraftValidation(CONFIGURATION,AIRCRAFT) displays the
%   result and loading comparison. It never validates, saves or selects data.
arguments
    configuration (1,1) struct
    aircraft (1,1) struct
end
aircraft=aircraftParameterSchema(aircraft,"legacy");
report = configuration.Validation.Report;
preparedAircraft = configuration.Aircraft;
report.DesignRuleStatus = report.OverallStatus;
if isfield(configuration,'BaseAircraft')
    previousCG = aircraft.geometry.CGBody;
    nextCG = preparedAircraft.geometry.CGBody;
    report.LoadingComparison = table(["Before";"Prepared"], ...
        [aircraft.initial.Mass.Payload;preparedAircraft.initial.Mass.Payload], ...
        [aircraft.initial.Mass.GrossTO;preparedAircraft.initial.Mass.GrossTO], ...
        [previousCG.X previousCG.Y previousCG.Z;nextCG.X nextCG.Y nextCG.Z], ...
        {aircraft.initial.Inertia;preparedAircraft.initial.Inertia}, ...
        'VariableNames',{'Loading','Payload_kg','FlightMass_kg','CG_m','Inertia_kgm2'});
    disp(report.LoadingComparison)
end
disp(table(report.OverallStatus,height(report.PassedChecks), ...
    height(report.FailedChecks),height(report.EvidenceRequired), ...
    'VariableNames',{'Status','Passed','Failed','MissingDesignInputs'}))
end
