function showSetupLoading(teamInfo)
%showSetupLoading - Display the setup reference and selected class
%   showSetupLoading(teamInfo) displays the existing setup receipt's mass,
%   CG and inertia, followed by the competition and class selection.
%
%   See also aircraftSetupSession, requireCompetitionSetup

receipt=aircraftSetupSession('get');
if ~isfield(teamInfo,'Competition'), teamInfo.Competition="SAE AERO DESIGN"; end
disp("Setup reference loading (CG in m; inertia in kg*m^2):")
disp(receipt.BaseAircraft.initial.Mass)
disp(receipt.BaseAircraft.geometry.CGBody)
disp(receipt.BaseAircraft.initial.Inertia)
disp(table(string(teamInfo.Competition),string(teamInfo.Class), ...
    'VariableNames',{'Competition','Class'}))
end
