function initializeFlightWorkflow(model)

%INITIALIZEFLIGHTWORKFLOW Callback boundary with no base-workspace temporaries.

arguments
    model {mustBeTextScalar}
end

flightRunSession('abandon',model);
Initialization;
setupChallenge2027;
configureFlightHudRuntime(model);

end
