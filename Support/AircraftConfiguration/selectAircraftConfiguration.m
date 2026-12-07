function configuration = selectAircraftConfiguration(file)
%SELECTAIRCRAFTCONFIGURATION Select saved metadata without overwriting setup/model.
arguments
    file {mustBeTextScalar}
end
configuration=loadAircraftConfiguration(file);
status=aircraftConfigurationStatus(configuration);
aircraftConfigurationSession('set',configuration);
fprintf('Configuration selected: %s — %s / %s\n',configuration.ConfigurationID,status.Status,status.DesignStatus);
end
