function beginFlightRun(model)
%BEGINFLIGHTRUN StartFcn: capture the run configuration in memory only.
arguments
    model {mustBeTextScalar}
end
flightRunSession('abandon',model);
try
    snapshot = captureFlightConfiguration(model);
    flightRunSession('begin',model,snapshot);
catch exception
    warning('FlightRecord:CaptureUnavailable', ...
        'Flight recording unavailable for this attempt: %s',exception.message);
end
end
